vim.pack.add({
  -- deps
  "https://github.com/nvim-tree/nvim-web-devicons",
  "https://github.com/nvim-lua/plenary.nvim",
  "https://github.com/nvim-neotest/nvim-nio",
  "https://github.com/j-hui/fidget.nvim",
  -- themes
  "https://github.com/Mofiqul/vscode.nvim",
  -- tools
  "https://github.com/kylechui/nvim-surround",
  "https://github.com/windwp/nvim-autopairs",
  "https://github.com/NMAC427/guess-indent.nvim",
  "https://github.com/lukas-reineke/indent-blankline.nvim",
  "https://github.com/bennypowers/splitjoin.nvim",
  "https://github.com/sQVe/sort.nvim",
  "https://github.com/johmsalas/text-case.nvim",
  "https://github.com/folke/which-key.nvim",
  "https://github.com/folke/snacks.nvim",
  "https://github.com/esmuellert/codediff.nvim",
  -- status
  "https://github.com/nvim-lualine/lualine.nvim",
  -- lsp
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/neovim/nvim-lspconfig",
  "https://github.com/mason-org/mason.nvim",
  -- file types
  "https://github.com/hat0uma/csvview.nvim",
  "https://github.com/rest-nvim/rest.nvim",
})

-- Load easy-dotnet.nvim lazily when a .NET file is opened
vim.pack.add({
  "https://github.com/GustavEikaas/easy-dotnet.nvim",
}, {
  load = function() end,
})

-- Load DAP plugins lazily on the first debug action
vim.pack.add({
  "https://github.com/mfussenegger/nvim-dap",
  "https://github.com/rcarriga/nvim-dap-ui",
}, {
  load = function() end,
})

-- Load grug-far lazily on the first search-replace action
vim.pack.add({
  "https://github.com/MagicDuck/grug-far.nvim",
}, {
  load = function() end,
})

-- Plugin configuration load order
require("plugins.vscode")
require("plugins.autopairs")
require("plugins.guess-indent")
require("plugins.indent-blankline")
require("plugins.splitjoin")
require("plugins.sort")
require("plugins.text-case")
require("plugins.which-key")
require("plugins.snacks")
require("plugins.grug-far")
require("plugins.mason")
require("plugins.treesitter")
require("plugins.csvview")
require("plugins.rest")
require("plugins.easy-dotnet")
require("plugins.lualine")
require("plugins.dap")
require("plugins.dap-ui")
