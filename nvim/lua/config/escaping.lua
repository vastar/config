-- Escape/unescape helpers for XML, HTML, JSON and URL strings/templates.

local M = {}

local html_entities = {
  amp = 38,
  lt = 60,
  gt = 62,
  quot = 34,
  apos = 39,
  nbsp = 160,
  copy = 169,
  reg = 174,
  trade = 8482,
  hellip = 8230,
  mdash = 8212,
  ndash = 8211,
  laquo = 171,
  raquo = 187,
  lsquo = 8216,
  rsquo = 8217,
  ldquo = 8220,
  rdquo = 8221,
  bull = 8226,
  middot = 183,
  times = 215,
  divide = 247,
  euro = 8364,
  pound = 163,
  yen = 165,
  cent = 162,
  sect = 167,
  para = 182,
  deg = 176,
  plusmn = 177,
  frac12 = 189,
  frac14 = 188,
  frac34 = 190,
  larr = 8592,
  uarr = 8593,
  rarr = 8594,
  darr = 8595,
  harr = 8596,
}

local xml_entities = {
  amp = "&",
  lt = "<",
  gt = ">",
  quot = '"',
  apos = "'",
}

local function unescape_numeric(entity)
  local hex = entity:match("^#x([%da-fA-F]+)$") or entity:match("^#X([%da-fA-F]+)$")
  local dec = entity:match("^#(%d+)$")
  local code = hex and tonumber(hex, 16) or dec and tonumber(dec, 10)
  if not code or code < 0 or code > 0x10FFFF then
    return nil
  end
  local ok, char = pcall(vim.fn.nr2char, code)
  if ok then
    return char
  end
end

local function unescape_xml(text)
  return (text:gsub("&([^;]+);", function(entity)
    if xml_entities[entity] then
      return xml_entities[entity]
    end
    return unescape_numeric(entity) or ("&" .. entity .. ";")
  end))
end

local function escape_xml(text)
  return (text:gsub("[&<>\"']", {
    ["&"] = "&amp;",
    ["<"] = "&lt;",
    [">"] = "&gt;",
    ['"'] = "&quot;",
    ["'"] = "&apos;",
  }))
end

local function escape_html(text)
  return (text:gsub("[&<>\"']", {
    ["&"] = "&amp;",
    ["<"] = "&lt;",
    [">"] = "&gt;",
    ['"'] = "&quot;",
    ["'"] = "&#39;",
  }))
end

local function unescape_html(text)
  return (text:gsub("&([^;]+);", function(entity)
    local code = html_entities[entity:lower()]
    if code then
      return vim.fn.nr2char(code)
    end
    return unescape_numeric(entity) or ("&" .. entity .. ";")
  end))
end

local function escape_json(text)
  local encoded = vim.json.encode(text)
  return encoded:sub(2, -2)
end

local function unescape_json(text)
  local value = text
  if #value >= 2 and value:sub(1, 1) == '"' and value:sub(-1) == '"' then
    value = value:sub(2, -2)
  end
  local ok, decoded = pcall(vim.json.decode, '"' .. value .. '"')
  if not ok or type(decoded) ~= "string" then
    error("Invalid JSON string: " .. tostring(decoded))
  end
  return decoded
end

local function escape_url(text)
  return (vim.uri.encode(text, "rfc2396"):gsub("%%%x%x", string.upper))
end

local function unescape_url(text)
  return vim.uri.decode(text)
end

local function escape_base64(text)
  return vim.base64.encode(text)
end

local function unescape_base64(text)
  return vim.base64.decode(text)
end

local function apply_visual(transform)
  local mode = vim.fn.mode()
  local visual_type = mode:sub(1, 1)
  local start_pos = vim.fn.getpos("v")
  local end_pos = vim.fn.getpos(".")

  local ok, result = pcall(function()
    local region = vim.fn.getregion(start_pos, end_pos, { type = mode })
    return transform(table.concat(region, "\n"))
  end)

  vim.cmd("normal! \27")
  if not ok then
    vim.notify(tostring(result), vim.log.levels.ERROR)
    return
  end

  local buf = vim.api.nvim_get_current_buf()
  if visual_type == "V" then
    local srow = vim.fn.line("'<")
    local erow = vim.fn.line("'>")
    vim.api.nvim_buf_set_lines(buf, srow - 1, erow, false, vim.split(result, "\n", { plain = true }))
    return
  end

  local sp = vim.fn.getpos("'<")
  local ep = vim.fn.getpos("'>")
  local srow, scol = sp[2], sp[3]
  local erow, ecol = ep[2], ep[3]
  local end_line = vim.api.nvim_buf_get_lines(buf, erow - 1, erow, false)[1] or ""
  local end_byte = math.min(ecol - 1, #end_line)
  local char = end_line:sub(end_byte + 1):match("^.[\128-\191]*") or ""
  local end_col = math.min(end_byte + math.max(#char, 1), #end_line)
  vim.api.nvim_buf_set_text(
    buf,
    srow - 1,
    scol - 1,
    erow - 1,
    end_col,
    vim.split(result, "\n", { plain = true })
  )
end

local function visual_map(lhs, transform, desc)
  vim.keymap.set("x", lhs, function()
    apply_visual(transform)
  end, { desc = desc })
end

function M.setup()
  visual_map("<leader>cx", escape_xml, "Escape XML content")
  visual_map("<leader>cX", unescape_xml, "Unescape XML content")
  visual_map("<leader>ch", escape_html, "Escape HTML content")
  visual_map("<leader>cH", unescape_html, "Unescape HTML content")
  visual_map("<leader>cj", escape_json, "Escape JSON string content")
  visual_map("<leader>cJ", unescape_json, "Unescape JSON string content")
  visual_map("<leader>cu", escape_url, "Escape URL content")
  visual_map("<leader>cU", unescape_url, "Unescape URL content")
  visual_map("<leader>cb", escape_base64, "Base64 encode content")
  visual_map("<leader>cB", unescape_base64, "Base64 decode content")
end

M.escape_xml = escape_xml
M.unescape_xml = unescape_xml
M.escape_html = escape_html
M.unescape_html = unescape_html
M.escape_json = escape_json
M.unescape_json = unescape_json
M.escape_url = escape_url
M.unescape_url = unescape_url
M.escape_base64 = escape_base64
M.unescape_base64 = unescape_base64

M.setup()

return M
