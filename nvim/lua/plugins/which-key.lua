require("which-key").setup({
  delay = function(ctx)
    return ctx.plugin and 0 or 500
  end,
  win = {
    border = "single",
  },
})

vim.keymap.set("n", "<leader>?", ":WhichKey<CR>", { desc = "Buffer keymaps (which-key)" })
