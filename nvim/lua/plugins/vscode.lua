require("vscode").setup({
  transparent = true,
  disable_nvimtree_bg = true,
  terminal_colors = true,
  color_overrides = {
    vscCursorDarkDark = "#333333",
  },
})

vim.cmd.colorscheme("vscode")

-- Subtle slightly lighter backgrounds for cursorline and colorcolumn
vim.api.nvim_set_hl(0, "CursorLine", { bg = "#2a2a2a" })
vim.api.nvim_set_hl(0, "ColorColumn", { bg = "#2a2a2a" })

-- Explicit opaque backgrounds for floating windows and popups.
-- The vscode colorscheme is configured with transparent = true (Normal bg = NONE),
-- so without these the popups blend against the terminal background and become
-- fully see-through in translucent terminals (e.g. Windows Terminal with acrylic).
vim.api.nvim_set_hl(0, "NormalFloat", { fg = "#D4D4D4", bg = "#202020" })
vim.api.nvim_set_hl(0, "LspFloatWinNormal", { fg = "#D4D4D4", bg = "#202020" })
vim.api.nvim_set_hl(0, "FloatBorder", { fg = "#808080", bg = "#202020" })
vim.api.nvim_set_hl(0, "FloatTitle", { fg = "#D4D4D4", bg = "#202020", bold = true })
vim.api.nvim_set_hl(0, "FloatFooter", { fg = "#D4D4D4", bg = "#202020" })
vim.api.nvim_set_hl(0, "Pmenu", { fg = "#D4D4D4", bg = "#202020" })
vim.api.nvim_set_hl(0, "PmenuBorder", { fg = "#808080", bg = "#202020" })
vim.api.nvim_set_hl(0, "SnacksPicker", { fg = "#D4D4D4", bg = "#202020" })
vim.api.nvim_set_hl(0, "SnacksPickerBorder", { fg = "#808080", bg = "#202020" })

-- Completion menu highlighting
local completion_kind_colors = {
  Text = "#D4D4D4",
  Method = "#DCDCAA",
  Function = "#DCDCAA",
  Constructor = "#DCDCAA",
  Field = "#9CDCFE",
  Variable = "#9CDCFE",
  Class = "#4EC9B0",
  Interface = "#4EC9B0",
  Module = "#4EC9B0",
  Property = "#9CDCFE",
  Unit = "#D4D4D4",
  Value = "#4FC1FF",
  Enum = "#4EC9B0",
  Keyword = "#569CD6",
  Snippet = "#C586C0",
  File = "#D4D4D4",
  Reference = "#D4D4D4",
  Folder = "#D4D4D4",
  EnumMember = "#4FC1FF",
  Constant = "#4FC1FF",
  Struct = "#4EC9B0",
  Event = "#4EC9B0",
  Operator = "#D4D4D4",
  TypeParameter = "#4EC9B0",
}

for kind, color in pairs(completion_kind_colors) do
  vim.api.nvim_set_hl(0, "LspKind" .. kind, { fg = color })
end

vim.api.nvim_set_hl(0, "PmenuKind", { fg = "#808080" })
vim.api.nvim_set_hl(0, "PmenuKindSel", { fg = "#D4D4D4" })
vim.api.nvim_set_hl(0, "PmenuExtra", { fg = "#808080" })
vim.api.nvim_set_hl(0, "PmenuExtraSel", { fg = "#AEAFAD" })
vim.api.nvim_set_hl(0, "PmenuMatch", { fg = "#4FC1FF", bold = true })
vim.api.nvim_set_hl(0, "PmenuMatchSel", { fg = "#FFFFFF", bold = true })

-- XML attribute quotes should use string color
vim.api.nvim_set_hl(0, "@punctuation.delimiter.xml", { link = "@string" })
