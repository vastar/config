local function ensure_easy_dotnet()
  local ok, mod = pcall(require, "plugins.easy-dotnet")
  if ok and mod and mod.load then
    mod.load()
  end
end

local function explorer_notify(msg)
  require("snacks").notify.warn(msg)
end

local function explorer_item_path(picker)
  local item = picker:current()
  return item and not item.dir and item.file or nil
end

local function is_project_file(path)
  return path ~= nil and (path:match("%.csproj$") ~= nil or path:match("%.fsproj$") ~= nil)
end

local function is_solution_file(path)
  return path ~= nil and path:match("%.slnx?$") ~= nil
end

local function find_project_source(project_path)
  local dir = vim.fs.dirname(project_path)
  return vim
    .fs.find(function(name)
      return name:match("%.cs$") ~= nil or name:match("%.fs$") ~= nil
    end, { path = dir, type = "file", limit = 1 })[1]
end

local function explorer_create_dotnet_item(picker)
  local item = picker:current()
  local dir = picker:dir()
  if item and item.file then
    dir = item.dir and item.file or vim.fs.dirname(item.file)
  end
  ensure_easy_dotnet()
  require("easy-dotnet").create_item(dir)
end

local function explorer_add_package(picker)
  local path = explorer_item_path(picker)
  if not is_project_file(path) then
    explorer_notify("Select a .csproj or .fsproj file to add a NuGet package")
    return
  end
  ensure_easy_dotnet()
  require("easy-dotnet.nuget").add_package(path, false)
end

local function explorer_add_reference(picker)
  local path = explorer_item_path(picker)
  if not is_project_file(path) then
    explorer_notify("Select a .csproj or .fsproj file to add a project reference")
    return
  end
  ensure_easy_dotnet()
  require("easy-dotnet.csproj-mappings").add_project_reference(path)
end

local function explorer_dotnet_command(picker, action)
  local path = explorer_item_path(picker)
  if not (is_project_file(path) or is_solution_file(path)) then
    explorer_notify("Select a .csproj, .fsproj, .sln or .slnx file")
    return
  end

  ensure_easy_dotnet()
  local solution = is_solution_file(path)

  if solution then
    require("easy-dotnet.current_solution").set_solution(path)
  end

  if action == "build" then
    if solution then
      vim.cmd("Dotnet build solution")
    else
      vim.cmd("Dotnet build " .. vim.fn.fnamemodify(path, ":."))
    end
  elseif action == "test" then
    if solution then
      vim.cmd("Dotnet test solution")
    else
      vim.cmd("Dotnet test " .. vim.fn.fnamemodify(path, ":."))
    end
  elseif action == "debug" or action == "run" then
    if solution then
      vim.cmd(action == "debug" and "Dotnet debug profile" or "Dotnet run profile")
      return
    end

    local source = find_project_source(path)
    if not source then
      explorer_notify("No .cs or .fs source file found in the project")
      return
    end

    local client = require("easy-dotnet.rpc.rpc").global_rpc_client
    client:initialize(function()
      local opts = {
        use_default = false,
        use_launch_profile = true,
        file_path = source,
      }
      if action == "debug" then
        client.workspace:debug(opts)
      else
        client.workspace:run(opts)
      end
    end)
  end
end

local search_exclude = require("config.search_exclude")

require("snacks").setup({
  bigfile = {
    enabled = true,
    size = 512 * 1024,
    line_length = 250,
  },
  lazygit = {},
  explorer = {
    enabled = true,
    replace_netrw = true,
  },
  scroll = {
    enabled = true,
  },
  picker = {
    enabled = true,
    focus = "list",
    actions = {
      list_scroll_left = function(picker)
        if picker.list.win:valid() then
          picker.list.win:hscroll(true)
        end
      end,
      list_scroll_right = function(picker)
        if picker.list.win:valid() then
          picker.list.win:hscroll()
        end
      end,
    },
    win = {
      input = {
        keys = {
          ["<C-Left>"] = { "list_scroll_left", mode = { "i", "n" } },
          ["<C-Right>"] = { "list_scroll_right", mode = { "i", "n" } },
        },
      },
      list = {
        keys = {
          ["<C-Left>"] = { "list_scroll_left", mode = { "n", "x" } },
          ["<C-Right>"] = { "list_scroll_right", mode = { "n", "x" } },
        },
      },
    },
    sources = {
      grep = {
        exclude = search_exclude,
      },
      grep_word = {
        exclude = search_exclude,
      },
      files = {
        exclude = search_exclude,
      },
      explorer = {
        layout = {
          preview = {
            main = true,
          },
        },
        win = {
          list = {
            keys = {
              A = "explorer_add_dotnet",
              N = "explorer_add_package",
              R = "explorer_add_reference",
              b = "explorer_build_dotnet",
              t = "explorer_test_dotnet",
              D = "explorer_debug_dotnet",
              L = "explorer_run_dotnet",
            },
          },
        },
        actions = {
          explorer_add_dotnet = explorer_create_dotnet_item,
          explorer_add_package = explorer_add_package,
          explorer_add_reference = explorer_add_reference,
          explorer_build_dotnet = function(picker)
            explorer_dotnet_command(picker, "build")
          end,
          explorer_test_dotnet = function(picker)
            explorer_dotnet_command(picker, "test")
          end,
          explorer_debug_dotnet = function(picker)
            explorer_dotnet_command(picker, "debug")
          end,
          explorer_run_dotnet = function(picker)
            explorer_dotnet_command(picker, "run")
          end,
        },
      },
    },
  },
})

-- Top Pickers & Explorer
vim.keymap.set("n", "<leader><space>", function() Snacks.picker.smart() end, { desc = "Smart Find Files" })
local function toggle_explorer()
  local picker = require("snacks.picker").get({ source = "explorer" })[1]
  if picker then
    picker:close()
    return
  end

  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local view = vim.api.nvim_win_call(win, vim.fn.winsaveview)
  local function restore_focus()
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    local target = vim.fn.win_findbuf(buf)[1]
    if not target or not vim.api.nvim_win_is_valid(target) then
      return
    end
    vim.api.nvim_set_current_win(target)
    if vim.api.nvim_win_get_buf(target) == buf then
      pcall(vim.fn.winrestview, view)
    end
  end

  Snacks.explorer({
    on_show = function()
      vim.schedule(restore_focus)
    end,
  })
  vim.schedule(restore_focus)
end

vim.keymap.set("n", "<leader>e", toggle_explorer, { desc = "File Explorer" })

-- Find
vim.keymap.set("n", "<leader>fb", function() Snacks.picker.buffers() end, { desc = "Buffers" })
vim.keymap.set("n", "<leader>fc", function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end, { desc = "Find Config File" })
vim.keymap.set("n", "<leader>ff", function() Snacks.picker.files() end, { desc = "Find Files" })
vim.keymap.set("n", "<leader>fg", function() Snacks.picker.git_files() end, { desc = "Find Git Files" })
vim.keymap.set("n", "<leader>fp", function() Snacks.picker.projects() end, { desc = "Projects" })
vim.keymap.set("n", "<leader>fr", function() Snacks.picker.recent() end, { desc = "Recent" })

-- Git
vim.keymap.set("n", "<leader>gb", function() Snacks.picker.git_branches() end, { desc = "Git Branches" })
vim.keymap.set("n", "<leader>gl", function() Snacks.picker.git_log() end, { desc = "Git Log" })
vim.keymap.set("n", "<leader>gL", function() Snacks.picker.git_log_line() end, { desc = "Git Log Line" })
vim.keymap.set("n", "<leader>gs", function() Snacks.picker.git_status() end, { desc = "Git Status" })
vim.keymap.set("n", "<leader>gS", function() Snacks.picker.git_stash() end, { desc = "Git Stash" })
vim.keymap.set("n", "<leader>gd", function() Snacks.picker.git_diff() end, { desc = "Git Diff (Hunks)" })
vim.keymap.set("n", "<leader>gf", function() Snacks.picker.git_log_file() end, { desc = "Git Log File" })

-- Grep
vim.keymap.set("n", "<leader>sb", function() Snacks.picker.lines() end, { desc = "Buffer Lines" })
vim.keymap.set("n", "<leader>sB", function() Snacks.picker.grep_buffers() end, { desc = "Grep Open Buffers" })
vim.keymap.set("n", "<leader>sg", function() Snacks.picker.grep() end, { desc = "Grep" })
vim.keymap.set({ "n", "x" }, "<leader>sw", function() Snacks.picker.grep_word() end, { desc = "Visual selection or word" })

-- Tests
local test_globs = {
  "test_*",
  "*_test.*",
  "*.test.*",
  "*_spec.*",
  "*.spec.*",
  "*Test.*",
  "*Tests.*",
  "*Spec.*",
  "*Specs.*",
}

local function find_dotnet_tests()
  if not package.loaded["easy-dotnet"] then
    return nil
  end

  local ok, state = pcall(require, "easy-dotnet.test-runner.state")
  if not ok then
    return nil
  end

  if not state.root_id then
    local ok_sln, current_solution = pcall(require, "easy-dotnet.current_solution")
    local solution = ok_sln and current_solution.try_get_selected_solution()
    if solution then
      local ok_rpc, rpc = pcall(require, "easy-dotnet.rpc.rpc")
      if ok_rpc and rpc.global_rpc_client then
        rpc.global_rpc_client:initialize(function()
          rpc.global_rpc_client.testrunner:quick_discover(solution, nil)
        end)
      end
    end
    return nil
  end

  local items = {}
  state.traverse_all(function(node)
    local kind = node.type and node.type.type or ""
    if
      (kind == "TestMethod" or kind == "TheoryGroup" or kind == "Subcase" or kind == "ProbableTest")
      and node.filePath
      and node.signatureLine
    then
      local names = {}
      local current = node
      while current do
        table.insert(names, 1, current.displayName or "")
        current = current.parentId and state.nodes[current.parentId] or nil
      end
      items[#items + 1] = {
        text = table.concat(names, " › "),
        file = node.filePath,
        pos = { node.signatureLine + 1, 0 },
        line = node.displayName,
      }
    end
  end)

  return #items > 0 and items or nil
end

vim.keymap.set("n", "<leader>st", function()
  local dotnet_tests = find_dotnet_tests()
  if dotnet_tests then
    Snacks.picker.pick({
      title = "C# Tests",
      items = dotnet_tests,
      format = "file",
      preview = "file",
    })
    return
  end

  local args = {}
  for _, glob in ipairs(test_globs) do
    vim.list_extend(args, { "-g", glob })
  end
  for _, pattern in ipairs(search_exclude) do
    vim.list_extend(args, { "--glob=!" .. pattern })
  end
  Snacks.picker.files({
    title = "Test Files",
    cmd = "rg",
    args = args,
  })
end, { desc = "Find Tests" })

vim.keymap.set("n", "<leader>sT", function()
  Snacks.picker.grep({
    title = "Test Grep",
    glob = test_globs,
  })
end, { desc = "Grep Tests" })

-- Search
vim.keymap.set("n", '<leader>s"', function() Snacks.picker.registers() end, { desc = "Registers" })
vim.keymap.set("n", "<leader>s/", function() Snacks.picker.search_history() end, { desc = "Search History" })
vim.keymap.set("n", "<leader>sa", function() Snacks.picker.autocmds() end, { desc = "Autocmds" })
vim.keymap.set("n", "<leader>sc", function() Snacks.picker.command_history() end, { desc = "Command History" })
vim.keymap.set("n", "<leader>sC", function() Snacks.picker.commands() end, { desc = "Commands" })
vim.keymap.set("n", "<leader>sd", function() Snacks.picker.diagnostics() end, { desc = "Diagnostics" })
vim.keymap.set("n", "<leader>sD", function() Snacks.picker.diagnostics_buffer() end, { desc = "Buffer Diagnostics" })
vim.keymap.set("n", "<leader>sh", function() Snacks.picker.help() end, { desc = "Help Pages" })
vim.keymap.set("n", "<leader>sH", function() Snacks.picker.highlights() end, { desc = "Highlights" })
vim.keymap.set("n", "<leader>si", function() Snacks.picker.icons() end, { desc = "Icons" })
vim.keymap.set("n", "<leader>sj", function() Snacks.picker.jumps() end, { desc = "Jumps" })
vim.keymap.set("n", "<leader>sk", function() Snacks.picker.keymaps() end, { desc = "Keymaps" })
vim.keymap.set("n", "<leader>sl", function() Snacks.picker.loclist() end, { desc = "Location List" })
vim.keymap.set("n", "<leader>sm", function() Snacks.picker.marks() end, { desc = "Marks" })
vim.keymap.set("n", "<leader>sM", function() Snacks.picker.man() end, { desc = "Man Pages" })
vim.keymap.set("n", "<leader>sq", function() Snacks.picker.qflist() end, { desc = "Quickfix List" })
vim.keymap.set("n", "<leader>sR", function() Snacks.picker.resume() end, { desc = "Resume" })
vim.keymap.set("n", "<leader>su", function() Snacks.picker.undo() end, { desc = "Undo History" })
vim.keymap.set("n", "<leader>uC", function() Snacks.picker.colorschemes() end, { desc = "Colorschemes" })

-- LSP
local function has_lsp_method(method)
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
    if client:supports_method(method) then
      return true
    end
  end
  return false
end

local function has_lsp_results(results)
  if type(results) ~= "table" then
    return false
  end
  for _, response in pairs(results) do
    local result = response.result
    if not response.err and result ~= nil and result ~= vim.NIL then
      if type(result) == "table" then
        if result.uri or result.targetUri or #result > 0 then
          return true
        end
      end
    end
  end
  return false
end

local function goto_declaration()
  if has_lsp_method("textDocument/declaration") then
    Snacks.picker.lsp_declarations()
  else
    Snacks.picker.lsp_definitions()
  end
end

local function goto_implementation()
  local params = vim.lsp.util.make_position_params(0, "utf-16")
  vim.lsp.buf_request_all(0, "textDocument/implementation", params, function(results)
    if has_lsp_results(results) then
      Snacks.picker.lsp_implementations()
    else
      Snacks.picker.lsp_definitions()
    end
  end)
end

vim.keymap.set("n", "gd", function() Snacks.picker.lsp_definitions() end, { desc = "Goto Definition" })
vim.keymap.set("n", "gD", goto_declaration, { desc = "Goto Declaration" })
vim.keymap.set("n", "grr", function() Snacks.picker.lsp_references() end, { desc = "References", nowait = true })
vim.keymap.set("n", "gri", goto_implementation, { desc = "Goto Implementation" })
vim.keymap.set("n", "gI", function() require("config.dotnet.dotnet_decompile").open_il() end, { desc = "View IL code" })
vim.keymap.set("n", "grI", function() require("config.dotnet.dotnet_decompile").open_minimal_csharp() end, { desc = "View minimal C# code" })
vim.keymap.set("n", "grA", function() require("config.dotnet.dotnet_decompile").open_assembly() end, { desc = "View assembly code" })
vim.keymap.set("n", "gy", function() Snacks.picker.lsp_type_definitions() end, { desc = "Goto T[y]pe Definition" })
vim.keymap.set("n", "gai", function() Snacks.picker.lsp_incoming_calls() end, { desc = "C[a]lls Incoming" })
vim.keymap.set("n", "gao", function() Snacks.picker.lsp_outgoing_calls() end, { desc = "C[a]lls Outgoing" })
vim.keymap.set("n", "<leader>ss", function() Snacks.picker.lsp_symbols() end, { desc = "LSP Symbols" })
vim.keymap.set("n", "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, { desc = "LSP Workspace Symbols" })

-- Other
vim.keymap.set("n", "<leader>z", function() Snacks.zen() end, { desc = "Toggle Zen Mode" })
vim.keymap.set("n", "<leader>Z", function() Snacks.zen.zoom() end, { desc = "Toggle Zoom" })
vim.keymap.set("n", "<leader>.", function() Snacks.scratch() end, { desc = "Toggle Scratch Buffer" })
vim.keymap.set("n", "<leader>S", function() Snacks.scratch.select() end, { desc = "Select Scratch Buffer" })
vim.keymap.set("n", "<leader>n", function() Snacks.notifier.show_history() end, { desc = "Notification History" })
vim.keymap.set("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete Buffer" })
vim.keymap.set("n", "<leader>cR", function() Snacks.rename.rename_file() end, { desc = "Rename File" })
vim.keymap.set({ "n", "v" }, "<leader>gB", function() Snacks.gitbrowse() end, { desc = "Git Browse" })
local function float_tool_window(win)
  vim.wo[win.win].winblend = 1
end

vim.keymap.set("n", "<leader>gg", function()
  Snacks.lazygit({ win = { on_win = float_tool_window } })
end, { desc = "Lazygit" })

local function open_float_tool(binary, args)
  local snacks = require("snacks")
  if vim.fn.executable(binary) ~= 1 then
    snacks.notify.warn(binary .. " is not installed")
    return
  end
  pcall(require, "snacks.lazygit")
  local cmd = { binary }
  if args and args ~= "" then
    vim.list_extend(cmd, vim.split(args, "%s+", { trimempty = true }))
  end
  snacks.terminal(cmd, {
    win = {
      style = "lazygit",
      on_win = float_tool_window,
    },
  })
end

vim.keymap.set("n", "<leader>gD", function()
  open_float_tool("lazydocker")
end, { desc = "Lazydocker" })

vim.keymap.set("n", "<leader>gN", function()
  open_float_tool("lazydotnet")
end, { desc = "Lazydotnet" })

vim.api.nvim_create_user_command("Lazydocker", function(opts)
  open_float_tool("lazydocker", opts.args)
end, { nargs = "*", desc = "Open Lazydocker in a float" })

vim.api.nvim_create_user_command("Lazydotnet", function(opts)
  open_float_tool("lazydotnet", opts.args)
end, { nargs = "*", desc = "Open Lazydotnet in a float" })
vim.keymap.set("n", "<leader>un", function() Snacks.notifier.hide() end, { desc = "Dismiss All Notifications" })
vim.keymap.set("n", "<c-/>", function() Snacks.terminal() end, { desc = "Toggle Terminal" })
vim.keymap.set("n", "<c-_>", function() Snacks.terminal() end, { desc = "which_key_ignore" })
vim.keymap.set({ "n", "t" }, "]]", function() Snacks.words.jump(vim.v.count1) end, { desc = "Next Reference" })
vim.keymap.set({ "n", "t" }, "[[", function() Snacks.words.jump(-vim.v.count1) end, { desc = "Prev Reference" })

-- Restore the explorer after :restart
local explorer_state_path = vim.fs.joinpath(vim.fn.stdpath("state"), "snacks_explorer_restart.json")

local function get_explorer_picker()
  local ok, pickers = pcall(function()
    return require("snacks.picker").get({ source = "explorer" })
  end)
  return ok and pickers and pickers[1] or nil
end

local function save_explorer_state()
  local picker = get_explorer_picker()
  if not picker then
    pcall(vim.fs.rm, explorer_state_path, { force = true })
    return
  end

  local data = { cwd = picker:cwd() }
  local root = picker.layout and picker.layout.root
  local win = root and root.win
  if win and vim.api.nvim_win_is_valid(win) then
    local info = vim.fn.getwininfo(win)[1]
    if info then
      data.wincol = info.wincol
      data.winrow = info.winrow
      data.width = info.width
      data.height = info.height
    end
  end

  vim.fn.mkdir(vim.fs.dirname(explorer_state_path), "p")
  vim.fn.writefile({ vim.json.encode(data) }, explorer_state_path)
end

local function read_explorer_state()
  local ok, lines = pcall(vim.fn.readfile, explorer_state_path)
  if not ok or not lines or not lines[1] then
    return nil
  end
  local decoded, data = pcall(vim.json.decode, lines[1])
  if not decoded or type(data) ~= "table" then
    return nil
  end
  return data
end

local function is_explorer_placeholder(win, data, strict)
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= "" or vim.bo[buf].modified then
    return false
  end
  if vim.api.nvim_buf_get_name(buf) ~= "" then
    return false
  end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  if #lines ~= 1 or lines[1] ~= "" then
    return false
  end
  if not strict then
    return true
  end

  local info = vim.fn.getwininfo(win)[1]
  if not info then
    return false
  end
  if data.wincol and info.wincol ~= data.wincol then
    return false
  end
  if data.winrow and info.winrow ~= data.winrow then
    return false
  end
  if data.width and info.width ~= data.width then
    return false
  end
  if data.height and info.height ~= data.height then
    return false
  end
  return true
end

local function restore_explorer()
  if vim.v.startreason ~= "restart" then
    return
  end

  local data = read_explorer_state()
  if not data then
    return
  end
  pcall(vim.fs.rm, explorer_state_path, { force = true })

  local placeholder
  local fallback
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if is_explorer_placeholder(win, data, true) then
      placeholder = win
      break
    end
    if not fallback and is_explorer_placeholder(win, data, false) then
      fallback = win
    end
  end
  placeholder = placeholder or fallback
  if placeholder and #vim.api.nvim_list_wins() > 1 then
    pcall(vim.api.nvim_win_close, placeholder, true)
  end

  require("snacks").explorer({ cwd = data.cwd })
end

vim.api.nvim_create_autocmd("ExitPre", {
  group = vim.api.nvim_create_augroup("snacks_explorer_restart", { clear = true }),
  callback = function()
    if vim.v.exitreason == "restart" then
      save_explorer_state()
    else
      pcall(vim.fs.rm, explorer_state_path, { force = true })
    end
  end,
})

vim.api.nvim_create_autocmd("SessionLoadPost", {
  group = "snacks_explorer_restart",
  callback = function()
    if vim.v.startreason ~= "restart" then
      return
    end
    if vim.v.vim_did_enter == 1 then
      vim.schedule(restore_explorer)
    else
      vim.api.nvim_create_autocmd("VimEnter", {
        once = true,
        group = "snacks_explorer_restart",
        callback = function()
          vim.schedule(restore_explorer)
        end,
      })
    end
  end,
})
