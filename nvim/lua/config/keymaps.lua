-- Non-plugin keymaps

-- Delete previous word in Insert, Command-line and Search modes.
-- Terminals encode Ctrl+Backspace differently: foot sends <C-H>, others may send <C-BS>.
vim.keymap.set({ "i", "c" }, "<C-H>", "<C-W>", { desc = "Delete word before cursor" })
vim.keymap.set({ "i", "c" }, "<C-BS>", "<C-W>", { desc = "Delete word before cursor" })

-- Toggle the use of typing language characters
vim.keymap.set({ "i", "c" }, "<A-Space>", "<C-^>", { desc = "Toggle the use of typing language characters" })

-- Trigger completion or select next match
vim.keymap.set("i", "<C-Space>", function()
  return vim.fn.pumvisible() == 1 and "<C-n>" or vim.fn.pumvisible() == 0 and "<C-x><C-o>"
end, { expr = true, desc = "Trigger completion or select next match" })

-- Select previous completion item
vim.keymap.set("i", "<C-S-Space>", function()
  if vim.fn.pumvisible() == 1 then
    return "<C-p>"
  end
  return ""
end, { expr = true, desc = "Select previous completion item" })

-- On an empty line, start appending at the current indentation level
vim.keymap.set("n", "A", function()
  if vim.api.nvim_get_current_line() == "" then
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local indent = 0
    for i = row - 1, 1, -1 do
      local prev = vim.api.nvim_buf_get_lines(0, i - 1, i, false)[1]
      if prev and prev:match("%S") then
        indent = #(prev:match("^%s*") or "")
        if prev:match("[{[(]%s*$") then
          indent = indent + vim.bo.shiftwidth
        end
        break
      end
    end
    if indent > 0 then
      return "A" .. string.rep(" ", indent)
    end
  end
  return "A"
end, { expr = true, desc = "Append at current indent on empty line" })

-- Show LSP signature help in normal mode
vim.keymap.set("n", "<leader>ls", function()
  require("config.lsp").signature_help()
end, { desc = "Show signature help" })

-- Format current buffer
vim.keymap.set("n", "<leader>lf", function()
  vim.lsp.buf.format({ async = true })
end, { desc = "Format buffer" })

-- Format visual selection
vim.keymap.set("x", "<leader>lf", function()
  local mode = vim.fn.mode()
  local start_pos = vim.fn.getpos("v")
  local end_pos = vim.fn.getpos(".")
  local start = { start_pos[2], start_pos[3] - 1 }
  local end_ = { end_pos[2], end_pos[3] - 1 }
  if start[1] > end_[1] or (start[1] == end_[1] and start[2] > end_[2]) then
    start, end_ = end_, start
  end
  if mode == "V" then
    start[2] = 0
    local line = vim.api.nvim_buf_get_lines(0, end_[1] - 1, end_[1], false)[1] or ""
    end_[2] = #line
  end
  vim.cmd("normal! \27")
  vim.lsp.buf.format({
    async = true,
    range = { ["start"] = start, ["end"] = end_ },
  })
end, { desc = "Format selection" })

-- Expand a C# snippet trigger before the cursor
vim.keymap.set("i", "<C-l>", function()
  require("config.snippets").expand()
end, { desc = "Expand C# snippet" })

-- Jump/expand snippet, accept completion, or insert a tab
vim.keymap.set("i", "<Tab>", function()
  if vim.snippet.active({ direction = 1 }) then
    vim.snippet.jump(1)
    return
  end
  local snippets = require("config.snippets")
  if snippets.can_expand() then
    snippets.expand()
    return
  end
  if vim.fn.pumvisible() == 1 then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<C-y>", true, false, true), "n", false)
    return
  end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Tab>", true, false, true), "n", false)
end, { desc = "Jump/expand snippet, accept completion, or insert Tab" })

-- UUID and timestamp generators
require("config.generators")

-- Search only within the visible lines of the current window
require("config.visible_search")

-- Escape/unescape helpers for XML, HTML, JSON and URL content
require("config.escaping")
