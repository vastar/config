require("mason").setup({
  ui = {
    border = "single",
  },
})

require("config.lsp.installer").setup()
require("config.lsp").setup_lsps()
