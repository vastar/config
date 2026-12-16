local dap = require("plugins.dap")

local M = {}

function M.load()
  if package.loaded["dapui"] then
    return
  end

  dap.load()
  vim.cmd.packadd("nvim-dap-ui")
  require("dapui").setup()
end

vim.keymap.set("n", "<leader>du", function()
  M.load()
  require("dapui").toggle()
end, { desc = "Toggle debug user interface" })

return M
