-- Avoid loading easy-dotnet until its lazy autocmd triggers
local function dotnet_lualine(name)
  return function()
    local dotnet = package.loaded["easy-dotnet"]
    if not dotnet then
      return ""
    end
    return dotnet.lualine[name]()
  end
end

require("lualine").setup({
  options = {
    theme = "vscode",
  },
  sections = {
    lualine_a = { "mode", dotnet_lualine("jobs") },
    lualine_x = { dotnet_lualine("active_project"), "rest", "lsp_status", "filetype", "fileformat", "encoding" },
  },
})
