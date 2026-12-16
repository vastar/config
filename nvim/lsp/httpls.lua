local bin_name = "http-language-server"
local cmd = { bin_name, "--stdio" }

if vim.fn.has("win32") == 1 then
  cmd = { "cmd.exe", "/C", bin_name, "--stdio" }
end

return {
  cmd = cmd,
  filetypes = { "http" },
  root_dir = function(bufnr, on_dir)
    local filename = vim.api.nvim_buf_get_name(bufnr)
    local dir = filename ~= "" and vim.fs.dirname(filename) or vim.fn.getcwd()
    local root = vim.fs.find({ ".git", ".env" }, { path = dir, upward = true })[1]
    on_dir(root and vim.fs.dirname(root) or dir)
  end,
}
