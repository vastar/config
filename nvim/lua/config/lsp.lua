-- LSP configuration

vim.diagnostic.config({ virtual_text = true }) -- Use virtual text for diagnostics

local lsps = {
  { "bashls" },
  { "clangd" },
  { "cmake" },
  { "cssls" },
  { "docker_language_server" },
  { "eslint" },
  { "fish_lsp" },
  { "gopls" },
  { "html" },
  { "httpls" },
  { "jsonls" },
  { "lemminx" },
  { "lua_ls" },
  { "marksman" },
  { "nushell" },
  { "postgres_lsp" },
  { "powershell_es" },
  { "pyright" },
  { "rust_analyzer" },
  { "systemd_lsp" },
  { "tombi" },
  { "yamlls" },
}

local function completion_convert(item)
  local parts = {}
  local kind = vim.lsp.protocol.CompletionItemKind[item.kind]
  local description = vim.tbl_get(item, "labelDetails", "description")
  if description and description ~= "" and description ~= kind then
    table.insert(parts, description)
  end
  if item.detail and item.detail ~= "" and item.detail ~= description and item.detail ~= kind then
    table.insert(parts, item.detail)
  end
  local converted = { menu = table.concat(parts, " ") }
  if kind and kind ~= "Color" then
    converted.kind_hlgroup = "LspKind" .. kind
  end
  return converted
end

local autocomplete = function(client, bufnr)
  -- Trigger completion on every identifier character, not only server-defined trigger characters
  local provider = client.server_capabilities.completionProvider
  if not provider then
    return
  end

  local triggers = provider.triggerCharacters or {}
  local seen = {}
  for _, char in ipairs(triggers) do
    seen[char] = true
  end
  for char in ("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"):gmatch(".") do
    if not seen[char] then
      table.insert(triggers, char)
      seen[char] = true
    end
  end
  provider.triggerCharacters = triggers

  vim.lsp.completion.enable(true, client.id, bufnr, {
    autotrigger = true,
    -- Accept completion only with explicit Tab (<C-y>), not with triggered characters
    commit_characters = false,
    convert = completion_convert,
  })
end

local completion_group = vim.api.nvim_create_augroup("lsp_completion", { clear = true })

-- Enable completion for every attached LSP client, including ones started by plugins
vim.api.nvim_create_autocmd("LspAttach", {
  group = completion_group,
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client then
      autocomplete(client, args.buf)
    end
  end,
})

-- Refresh completion after deleting text with Backspace in Insert mode
vim.api.nvim_create_autocmd("InsertEnter", {
  group = completion_group,
  callback = function(args)
    vim.b[args.buf]._lsp_completion_line = vim.api.nvim_get_current_line()
  end,
})

vim.api.nvim_create_autocmd("TextChangedI", {
  group = completion_group,
  callback = function(args)
    local bufnr = args.buf
    local line = vim.api.nvim_get_current_line()
    local prev = vim.b[bufnr]._lsp_completion_line
    vim.b[bufnr]._lsp_completion_line = line

    if not prev or #line >= #prev then
      return
    end

    local col = vim.api.nvim_win_get_cursor(0)[2]
    if not line:sub(1, col):match("[%a_]$") then
      return
    end

    for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
      if client.server_capabilities.completionProvider then
        vim.lsp.completion.get()
        break
      end
    end
  end,
})

vim.api.nvim_create_autocmd("InsertLeave", {
  group = completion_group,
  callback = function(args)
    vim.b[args.buf]._lsp_completion_line = nil
  end,
})

local function show_signature_help()
  local bufnr = vim.api.nvim_get_current_buf()
  local supported = false
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = bufnr })) do
    if client.server_capabilities.signatureHelpProvider then
      supported = true
      break
    end
  end
  if not supported then
    return
  end

  vim.lsp.buf.signature_help({
    silent = true,
    border = "single",
    max_width = 80,
    max_height = 20,
  })
end

local signature_group = vim.api.nvim_create_augroup("lsp_signature_help", { clear = true })

-- Show method signatures on call arguments and generic parameters
vim.api.nvim_create_autocmd("InsertCharPre", {
  group = signature_group,
  callback = function()
    local char = vim.v.char
    if char == "(" or char == "," or char == "<" then
      vim.schedule(show_signature_help)
    end
  end,
})

local function setup_lsps()
  local installer = require("config.lsp.installer")
  for _, lsp in ipairs(lsps) do
    local name, config = lsp[1], lsp[2]
    if config then
      vim.lsp.config(name, config)
    end
    installer.enable(name)
  end
end

require("config.dotnet.dotnet_decompile")

-- Ignore transient Roslyn errors when its workspace reloads during a solution build
local original_diagnostic_handler = vim.lsp.handlers["textDocument/diagnostic"]
if original_diagnostic_handler then
  vim.lsp.handlers["textDocument/diagnostic"] = function(err, result, ctx, config)
    if err and (err.code == -30099 or (err.message or ""):find("Failed to get language", 1, true)) then
      return
    end
    return original_diagnostic_handler(err, result, ctx, config)
  end
end

return {
  signature_help = show_signature_help,
  setup_lsps = setup_lsps,
}
