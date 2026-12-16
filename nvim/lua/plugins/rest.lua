-- Treat .rest files as http filetype
vim.filetype.add({
  extension = {
    rest = "http",
    http = "http",
  },
})

-- Rest client keymaps
vim.keymap.set("n", "<Leader>re", ":Rest env select<CR>", { desc = "Select REST environment" })
vim.keymap.set("n", "<Leader>rr", ":Rest run<CR>", { desc = "Run request under the cursor" })
