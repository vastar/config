local group = vim.api.nvim_create_augroup("easy_dotnet_lazy", { clear = true })

-- Use the wrapper for both system and easy-dotnet's bundled netcoredbg so it
-- can preload libunwind for .NET 11 compatibility. The wrapper picks the system
-- binary when present and falls back to the bundled one from the dotnet tool store.
local function resolve_netcoredbg()
  local wrapper = vim.fn.stdpath("config") .. "/tools/netcoredbg"
  if vim.fn.executable(wrapper) == 1 then
    return wrapper
  end

  if vim.fn.executable("netcoredbg") == 1 then
    return vim.fn.exepath("netcoredbg")
  end

  -- Return nil to let easy-dotnet use its bundled netcoredbg engine directly.
  return nil
end

local function load_easy_dotnet()
  if package.loaded["easy-dotnet"] then
    vim.api.nvim_clear_autocmds({ group = group })
    return
  end

  vim.cmd.packadd("easy-dotnet.nvim")
  -- Load DAP before setup so auto_register_dap can register configurations
  require("plugins.dap").load()
  local dotnet = require("easy-dotnet")
  dotnet.setup({
    auto_bootstrap_namespace = {
      type = "file_scoped",
    },
    debugger = {
      -- System netcoredbg wins when present (through the libunwind wrapper on
      -- Arch); otherwise nil makes easy-dotnet use its bundled netcoredbg.
      bin_path = resolve_netcoredbg(),
      engine = "netcoredbg",
    },
    lsp = {
      config = {
        settings = {
          navigation = {
            -- Prefer SourceLink / embedded sources and fall back to decompiled source
            dotnet_navigate_to_source_link_and_embedded_sources = true,
            dotnet_navigate_to_decompiled_sources = true,
          },
        },
      },
    },
  })

  vim.api.nvim_clear_autocmds({ group = group })
end

vim.api.nvim_create_autocmd({ "BufReadPre", "BufNewFile" }, {
  group = group,
  pattern = { "*.cs", "*.csproj", "*.sln", "*.slnx", "*.props" },
  callback = load_easy_dotnet,
})

-- Toggle the easy-dotnet test runner
vim.keymap.set("n", "<leader>sx", function()
  if not package.loaded["easy-dotnet"] then
    load_easy_dotnet()
  end
  require("easy-dotnet.test-runner").open()
end, { desc = "Toggle test runner" })

-- Search and add a NuGet package using easy-dotnet's Snacks picker
vim.keymap.set("n", "<leader>sN", function()
  if not package.loaded["easy-dotnet"] then
    load_easy_dotnet()
  end
  require("easy-dotnet.nuget").add_package(nil, false)
end, { desc = "Add NuGet package" })

local function find_current_project()
  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname:match("%.[cf]sproj$") then
    return bufname
  end
  local start = bufname ~= "" and vim.fs.dirname(bufname) or vim.fn.getcwd()
  return vim
    .fs.find(function(name)
      return name:match("%.csproj$") ~= nil or name:match("%.fsproj$") ~= nil
    end, { path = start, upward = true, type = "file", limit = 1 })[1]
end

-- Browse source generated C# files through the Roslyn workspace API
local source_generated = require("config.dotnet.source_generated")
vim.keymap.set("n", "<leader>sG", function()
  source_generated.pick()
end, { desc = "Source Generated Files" })

-- Add a reference to another project in the solution using easy-dotnet's picker
vim.keymap.set("n", "<leader>sp", function()
  if not package.loaded["easy-dotnet"] then
    load_easy_dotnet()
  end
  local project = find_current_project()
  if not project then
    vim.notify("No .csproj or .fsproj found for the current buffer", vim.log.levels.WARN)
    return
  end
  require("easy-dotnet.csproj-mappings").add_project_reference(project)
end, { desc = "Add project reference" })

-- Show Roslyn syntax tree for the current C# buffer
require("config.dotnet.syntax_tree")

-- ProjX semantic tokens color XML tags as types; use treesitter XML highlighting instead
vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("easy_dotnet_projx_semantic_tokens", { clear = true }),
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client.name == "easy_dotnet_projx" then
      vim.lsp.semantic_tokens.enable(false, { client_id = client.id })
    end
  end,
})

return {
  load = load_easy_dotnet,
}

