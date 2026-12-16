require("nvim-autopairs").setup({
  -- Handle <CR> ourselves so Enter never accepts an LSP completion item
  map_cr = false,
})

vim.keymap.set("i", "<CR>", function()
  local cr = require("nvim-autopairs").autopairs_cr()
  if vim.fn.pumvisible() == 1 then
    -- Cancel completion (restore typed prefix) and insert a regular newline
    return vim.api.nvim_replace_termcodes("<C-e>", true, false, true) .. cr
  end
  return cr
end, { expr = true, desc = "Insert newline without accepting completion" })
