-- Custom C# snippets for Neovim's built-in vim.snippet engine

local M = {}

local csharp_snippets = {
  class = [[public sealed class ${1:Name}
{
    ${0}
}]],
  struct = [[public struct ${1:Name}
{
    ${0}
}]],
  record = [[public record ${1:Name}(${2:Type} ${3:parameter});]],
  interface = [[public interface ${1:IName}
{
    ${0}
}]],
  ["if"] = [[if (${1:condition})
{
    ${0}
}]],
  ["for"] = [[for (int ${1:i} = 0; ${1:i} < ${2:count}; ${1:i}++)
{
    ${0}
}]],
  forr = [[for (int ${1:i} = ${2:count} - 1; ${1:i} >= 0; ${1:i}--)
{
    ${0}
}]],
  foreach = [[foreach (var ${1:item} in ${2:collection})
{
    ${0}
}]],
  ["while"] = [[while (${1:condition})
{
    ${0}
}]],
  switch = [[switch (${1:expression})
{
    case ${2:value}:
        ${0}
        break;
    default:
        break;
}]],
  switchx = [[${1:expression} switch
{
    ${2:pattern} => ${3:result},
    _ => ${0:defaultResult},
}]],
  nim = [[throw new NotImplementedException();]],
}

local function find_trigger()
  if vim.bo.filetype ~= "cs" then
    return
  end

  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local before = line:sub(1, col)
  local trigger = before:match("([%a_][%w_]*)$")
  local snippet = trigger and csharp_snippets[trigger]

  if not snippet then
    return
  end

  return trigger, snippet, row, col
end

function M.can_expand()
  return find_trigger() ~= nil
end

function M.expand()
  local trigger, snippet, row, col = find_trigger()
  if not snippet then
    return
  end

  local start_col = col - #trigger
  vim.api.nvim_buf_set_text(0, row - 1, start_col, row - 1, col, { "" })
  vim.api.nvim_win_set_cursor(0, { row, start_col })
  vim.snippet.expand(snippet)
end

return M
