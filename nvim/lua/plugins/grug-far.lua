local loaded = false

local function build_opts()
  local has_rg = vim.fn.executable("rg") == 1
  local exclude_args = {}
  for _, pattern in ipairs(require("config.search_exclude")) do
    exclude_args[#exclude_args + 1] = "--glob=!" .. pattern
  end

  return {
    -- Prefer ripgrep (default engine) when available
    engine = has_rg and "ripgrep" or "astgrep",
    enabledEngines = has_rg and { "ripgrep", "astgrep", "astgrep-rules" } or { "astgrep", "astgrep-rules" },
    engines = {
      ripgrep = {
        path = has_rg and vim.fn.exepath("rg") or "rg",
        extraArgs = table.concat(exclude_args, " "),
      },
    },
  }
end

local function load()
  if loaded then
    return
  end

  vim.cmd.packadd("grug-far.nvim")
  require("grug-far").setup(build_opts())
  loaded = true
end

vim.keymap.set("n", "<leader>sr", function()
  load()
  require("grug-far").open()
end, { desc = "Search and Replace" })
