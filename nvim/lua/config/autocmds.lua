-- Highlight selection on yank
vim.api.nvim_create_autocmd("TextYankPost", {
  group = vim.api.nvim_create_augroup("highlight_yank", {}),
  desc = "Hightlight selection on yank",
  pattern = "*",
  callback = function()
    local hl_op = vim.hl.hl_op or vim.hl.on_yank
    if hl_op then
      hl_op({ higroup = "IncSearch", timeout = 250 })
    end
  end,
})

local completion_highlight = require("config.completion_highlight")

-- Add borders and C# signature/type highlighting to LSP floating previews
-- Issue: https://github.com/neovim/neovim/issues/38248
local orig_open_floating_preview = vim.lsp.util.open_floating_preview
---@diagnostic disable-next-line: duplicate-set-field
vim.lsp.util.open_floating_preview = function(contents, syntax, opts, ...)
  opts = opts or {}
  opts.border = opts.border or "single"
  local bufnr, winid = orig_open_floating_preview(contents, syntax, opts, ...)
  if syntax == "markdown" and bufnr then
    completion_highlight.highlight_preview(bufnr)
  end
  return bufnr, winid
end

local function set_popup_border(winid)
  if winid and winid >= 0 and vim.api.nvim_win_is_valid(winid) then
    pcall(vim.api.nvim_win_set_config, winid, { border = "single" })
  end
end

vim.api.nvim_create_autocmd("CompleteChanged", {
  group = vim.api.nvim_create_augroup("CompletionPopupBorder", { clear = true }),
  callback = function()
    vim.schedule(function()
      local info = vim.fn.complete_info({ "selected" })
      set_popup_border(info.preview_winid)
      completion_highlight.highlight_preview(info.preview_bufnr)
    end)
  end,
})

if vim.api.nvim__complete_set then
  local orig = vim.api.nvim__complete_set
  ---@diagnostic disable-next-line: duplicate-set-field
  vim.api.nvim__complete_set = function(index, opts)
    local windata = orig(index, opts)
    set_popup_border(windata and windata.winid)
    vim.schedule(function()
      local info = vim.fn.complete_info({ "selected" })
      completion_highlight.highlight_preview(info.preview_bufnr)
    end)
    return windata
  end
end
