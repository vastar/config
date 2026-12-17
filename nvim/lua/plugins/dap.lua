local M = {}
local listeners_installed = false
local dotnet_symbols = require("config.dotnet.symbols")
local dotnet_counters = require("config.dotnet.counters")

local function install_debug_ui_listeners()
  if listeners_installed then
    return
  end
  listeners_installed = true

  local dap = require("dap")
  local ui_active = false
  local saved_focus = nil
  local explorer_was_open = false
  local explorer_cwd = nil

  local function close_explorer()
    if not package.loaded["snacks"] and not package.loaded["snacks.picker"] then
      return
    end

    local ok, pickers = pcall(function()
      return require("snacks.picker").get({ source = "explorer" })
    end)
    local picker = ok and pickers and pickers[1] or nil
    if picker then
      explorer_was_open = true
      explorer_cwd = picker:cwd()
      pcall(picker.close, picker)
    end
  end

  local function is_file_window(win)
    if not vim.api.nvim_win_is_valid(win) then
      return false
    end
    local buf = vim.api.nvim_win_get_buf(win)
    return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= ""
  end

  local function capture_focus()
    local win = vim.api.nvim_get_current_win()
    if not is_file_window(win) then
      for _, candidate in ipairs(vim.api.nvim_list_wins()) do
        if is_file_window(candidate) then
          win = candidate
          break
        end
      end
    end
    local buf = vim.api.nvim_win_get_buf(win)
    saved_focus = {
      win = win,
      buf = buf,
      view = vim.api.nvim_win_call(win, vim.fn.winsaveview),
    }
  end

  local function apply_focus(focus)
    if not focus or not focus.buf or not vim.api.nvim_buf_is_valid(focus.buf) then
      return
    end
    local win = vim.fn.win_findbuf(focus.buf)[1]
    if not win and focus.win and vim.api.nvim_win_is_valid(focus.win) then
      win = focus.win
    end
    if not win or not vim.api.nvim_win_is_valid(win) then
      return
    end
    vim.api.nvim_set_current_win(win)
    if vim.api.nvim_win_get_buf(win) == focus.buf then
      pcall(vim.fn.winrestview, focus.view)
    end
  end

  local function restore_focus(clear)
    local focus = saved_focus
    if clear then
      saved_focus = nil
    end
    apply_focus(focus)
  end

  local function open_dapui()
    local ok, ui = pcall(require, "plugins.dap-ui")
    if ok then
      ui.load()
    end
    local okui, dapui = pcall(require, "dapui")
    if okui then
      dapui.open()
    end
  end

  local function on_debug_start()
    if ui_active then
      return
    end
    ui_active = true
    explorer_was_open = false
    explorer_cwd = nil
    close_explorer()
    capture_focus()
    open_dapui()
    vim.schedule(function()
      restore_focus(false)
    end)
  end

  local function on_debug_end()
    if not ui_active then
      return
    end
    ui_active = false
    local reopen_explorer = explorer_was_open
    local cwd = explorer_cwd
    local focus = saved_focus
    saved_focus = nil
    explorer_was_open = false
    explorer_cwd = nil
    pcall(function()
      require("dapui").close()
    end)
    if reopen_explorer then
      pcall(function()
        require("snacks").explorer({
          cwd = cwd,
          on_show = function()
            vim.schedule(function()
              apply_focus(focus)
            end)
          end,
        })
      end)
    end
    vim.schedule(function()
      apply_focus(focus)
    end)
  end

  dap.listeners.after.event_initialized["plugins.dap"] = on_debug_start
  dap.listeners.before.event_terminated["plugins.dap"] = on_debug_end
  dap.listeners.before.event_exited["plugins.dap"] = on_debug_end

  require("config.dotnet.exception_filter").install(dap)
end

local function load_dap()
  if not package.loaded["dap"] then
    vim.cmd.packadd("nvim-dap")
    require("dap")
  end
  install_debug_ui_listeners()
end

M.load = load_dap

local function open_debug_picker()
  load_dap()
  local dap = require("dap")
  local bufnr = vim.api.nvim_get_current_buf()
  local items = {}

  for _, provider in pairs(dap.providers.configs) do
    local ok, configs = pcall(provider, bufnr)
    if ok and type(configs) == "table" then
      for _, config in ipairs(configs) do
        local request = config.request and (" · " .. config.request) or ""
        local kind = config.type and (" [" .. config.type .. request .. "]") or ""
        items[#items + 1] = {
          text = (config.name or "Unnamed configuration") .. kind,
          config = config,
        }
      end
    end
  end

  if vim.fn.exists(":Dotnet") == 2 then
    vim.list_extend(items, {
      {
        text = "easy-dotnet: Debug with launch profile (choose project/profile)",
        action = function() vim.cmd("Dotnet debug profile") end,
      },
      {
        text = "easy-dotnet: Debug default project/profile",
        action = function() vim.cmd("Dotnet debug default profile") end,
      },
      {
        text = "easy-dotnet: Debug without launch profile",
        action = function() vim.cmd("Dotnet debug") end,
      },
      {
        text = "easy-dotnet: Attach to running process",
        action = function() vim.cmd("Dotnet debug attach") end,
      },
    })
  end

  table.sort(items, function(a, b) return a.text < b.text end)

  if #items == 0 then
    vim.notify("No debug configurations or launch targets available", vim.log.levels.INFO)
    return
  end

  require("snacks").picker.pick({
    title = "Debug Configurations",
    items = items,
    format = "text",
    layout = "select",
    confirm = function(picker, item)
      picker:close()
      if item.config then
        dap.run(item.config, { filetype = vim.bo.filetype })
      elseif item.action then
        vim.schedule(item.action)
      end
    end,
  })
end

M.open_picker = open_debug_picker

local function open_breakpoint_picker()
  load_dap()
  local breakpoints = require("dap.breakpoints")
  local items = {}

  for bufnr, bps in pairs(breakpoints.get()) do
    local file = vim.api.nvim_buf_get_name(bufnr)
    for _, bp in ipairs(bps) do
      local source = vim.api.nvim_buf_get_lines(bufnr, bp.line - 1, bp.line, false)[1] or ""
      items[#items + 1] = {
        file = file,
        pos = { bp.line, 0 },
        line = vim.trim(source),
      }
    end
  end

  if #items == 0 then
    vim.notify("No breakpoints set", vim.log.levels.INFO)
    return
  end

  table.sort(items, function(a, b)
    if a.file == b.file then
      return a.pos[1] < b.pos[1]
    end
    return a.file < b.file
  end)

  require("snacks").picker.pick({
    title = "Breakpoints",
    items = items,
    format = "file",
    preview = "file",
  })
end

M.open_breakpoint_picker = open_breakpoint_picker

local function map(lhs, rhs, desc)
  vim.keymap.set("n", lhs, function()
    load_dap()
    if type(rhs) == "function" then
      rhs()
    else
      vim.cmd(rhs)
    end
  end, { desc = desc })
end

-- Debug keymaps
map("<leader>dq", "DapTerminate", "Terminate")
vim.keymap.set("n", "<F5>", function()
  load_dap()
  local dap = require("dap")
  if dap.session() then
    dap.continue()
  else
    open_debug_picker()
  end
end, { desc = "Start/continue debugging" })
vim.keymap.set("n", "<leader>dC", open_debug_picker, { desc = "Debug configurations and targets" })
map("<F10>", "DapStepOver", "Step over")
map("<F11>", "DapStepInto", "Step into")
map("<F12>", "DapStepOut", "Step out")
map("<leader>db", "DapToggleBreakpoint", "Toggle breakpoint")
map("<leader>dB", function() require("dap").clear_breakpoints() end, "Delete all breakpoints")
vim.keymap.set("n", "<leader>ds", open_breakpoint_picker, { desc = "Search breakpoints" })
vim.keymap.set("n", "<leader>dS", dotnet_symbols.download, { desc = "Download .NET debug symbols" })
vim.keymap.set("n", "<leader>dm", dotnet_counters.open, { desc = "Monitor .NET counters" })
map("<leader>dc", function() require("dap").run_to_cursor() end, "Run to cursor")
map("<leader>dr", "DapToggleRepl", "Toggle DAP REPL")
map("<leader>dj", function() require("dap").down() end, "Go down stack frame")
map("<leader>dk", function() require("dap").up() end, "Go up stack frame")

return M
