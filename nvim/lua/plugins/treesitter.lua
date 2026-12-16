require("nvim-treesitter").install({
  "bash",
  "c",
  "c_sharp",
  "cmake",
  "cpp",
  "css",
  "dockerfile",
  "dtd",
  "ecma",
  "fsharp",
  "git_config",
  "go",
  "html",
  "http",
  "java",
  "javascript",
  "json",
  "lua",
  "markdown",
  "nu",
  "powershell",
  "python",
  "regex",
  "rust",
  "scss",
  "sql",
  "toml",
  "typescript",
  "xml",
  "yaml",
  "zsh",
})

-- Enable Treesitter highlighting (and injections) for buffers whose parser is installed
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("treesitter_highlight", { clear = true }),
  callback = function(args)
    if vim.bo[args.buf].filetype == "" then
      return
    end
    pcall(vim.treesitter.start, args.buf)
  end,
})
