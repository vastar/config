-- Highlight C# type and method signatures shown in the completion documentation popup.
-- Roslyn's detail text is display syntax (for example `class Namespace.Type<T>` or
-- `object Namespace.Type.Method(string arg)`), which is not parsed reliably by treesitter,
-- so apply highlights manually inside C# code fences.

local M = {}

local ns = vim.api.nvim_create_namespace("completion_type_highlight")

local hl = {
  keyword = "@keyword.type",
  constraint_keyword = "@keyword",
  modifier_keyword = "@keyword",
  builtin_type = "@type.builtin",
  type = "@type",
  type_param = "@type.parameter",
  method = "@function.method",
  parameter = "@variable.parameter",
  property = "@property",
  bracket = "@punctuation.bracket",
  delimiter = "@punctuation.delimiter",
  operator = "@operator",
  literal = "@constant.builtin",
}

local type_keywords = {
  enum = true,
  class = true,
  interface = true,
  struct = true,
  record = true,
  union = true,
}

local builtin_types = {
  bool = true,
  byte = true,
  sbyte = true,
  char = true,
  decimal = true,
  double = true,
  float = true,
  int = true,
  uint = true,
  long = true,
  ulong = true,
  object = true,
  short = true,
  ushort = true,
  string = true,
  void = true,
  nint = true,
  nuint = true,
}

local constraint_keywords = {
  class = true,
  struct = true,
  new = true,
  notnull = true,
  unmanaged = true,
  default = true,
  allows = true,
  ref = true,
}

local modifier_keywords = {
  public = true,
  private = true,
  protected = true,
  internal = true,
  static = true,
  virtual = true,
  abstract = true,
  sealed = true,
  override = true,
  async = true,
  extern = true,
  unsafe = true,
  partial = true,
  new = true,
  readonly = true,
  const = true,
  volatile = true,
  required = true,
  out = true,
  ref = true,
  ["in"] = true,
  params = true,
  scoped = true,
  this = true,
  event = true,
  delegate = true,
}

local fence_languages = {
  cs = true,
  csharp = true,
  c_sharp = true,
  ["c#"] = true,
}

local function add_mark(buf, row, start_col, end_col, group, priority)
  if end_col > start_col then
    vim.api.nvim_buf_set_extmark(buf, ns, row, start_col, {
      end_col = end_col,
      hl_group = group,
      priority = priority or 200,
    })
  end
end

local function clear_line(buf, row, length)
  if length > 0 then
    add_mark(buf, row, 0, length, "Normal", 150)
  end
end

local function tokenize(text)
  local tokens = {}
  local i = 1
  while i <= #text do
    local c = text:sub(i, i)
    if c:match("%s") then
      i = i + 1
    elseif c:match("[%a_]") then
      local j = i + 1
      while j <= #text and text:sub(j, j):match("[%w_]") do
        j = j + 1
      end
      table.insert(tokens, {
        kind = "ident",
        text = text:sub(i, j - 1),
        start_col = i - 1,
        end_col = j - 1,
      })
      i = j
    else
      table.insert(tokens, {
        kind = "symbol",
        text = c,
        start_col = i - 1,
        end_col = i,
      })
      i = i + 1
    end
  end
  return tokens
end

local function mark_token(buf, row, token, group, priority)
  add_mark(buf, row, token.start_col, token.end_col, group, priority)
end

local function next_is_dot(tokens, index)
  local next_token = tokens[index + 1]
  return next_token and next_token.kind == "symbol" and next_token.text == "."
end

local function mark_type_tokens(buf, row, tokens, start_index, end_index)
  local depth = 0
  for i = start_index, end_index do
    local token = tokens[i]
    if token.kind == "ident" then
      if i < end_index and next_is_dot(tokens, i) then
        -- Namespace segment: leave unstyled.
      elseif builtin_types[token.text] then
        mark_token(buf, row, token, hl.builtin_type)
      elseif depth > 0 then
        mark_token(buf, row, token, hl.type_param)
      else
        mark_token(buf, row, token, hl.type)
      end
    elseif token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == "[" or token.text == "]" or token.text == "?" or token.text == "*" then
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == "," then
        mark_token(buf, row, token, hl.delimiter)
      end
    end
  end
end

local function find_top_level_where(tokens, start_index)
  local depth = 0
  for i = start_index, #tokens do
    local token = tokens[i]
    if token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
      end
    elseif token.kind == "ident" and token.text == "where" and depth == 0 then
      return i
    end
  end
end

local function highlight_where_clause(buf, row, tokens, start_index)
  local depth = 0
  local expect_type_param = false
  for i = start_index, #tokens do
    local token = tokens[i]
    if token.kind == "ident" then
      if token.text == "where" and depth == 0 then
        mark_token(buf, row, token, hl.constraint_keyword)
        expect_type_param = true
      elseif constraint_keywords[token.text] and depth == 0 then
        mark_token(buf, row, token, hl.constraint_keyword)
        expect_type_param = false
      elseif expect_type_param then
        mark_token(buf, row, token, hl.type_param)
        expect_type_param = false
      elseif next_is_dot(tokens, i) then
        -- Namespace segment: leave unstyled.
      elseif builtin_types[token.text] then
        mark_token(buf, row, token, hl.builtin_type)
      elseif depth > 0 then
        mark_token(buf, row, token, hl.type_param)
      else
        mark_token(buf, row, token, hl.type)
      end
    elseif token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == "(" or token.text == ")" or token.text == "[" or token.text == "]" or token.text == "?" then
        mark_token(buf, row, token, hl.bracket)
      elseif token.text == ":" or token.text == "," then
        mark_token(buf, row, token, hl.delimiter)
      end
    end
  end
end

local function highlight_type_line(buf, row, line, tokens)
  local keyword_token = tokens[1]
  if keyword_token and keyword_token.kind == "ident" and type_keywords[keyword_token.text] then
    clear_line(buf, row, #line)
    mark_token(buf, row, keyword_token, hl.keyword)
    local where_index = find_top_level_where(tokens, 2)
    local decl_end = where_index and (where_index - 1) or #tokens
    mark_type_tokens(buf, row, tokens, 2, decl_end)
    if where_index then
      highlight_where_clause(buf, row, tokens, where_index)
    end
    return true
  end

  if keyword_token and keyword_token.kind == "ident" and keyword_token.text == "where" then
    clear_line(buf, row, #line)
    highlight_where_clause(buf, row, tokens, 1)
    return true
  end

  return false
end

local function find_matching_paren(tokens, open_index)
  local depth = 0
  for i = open_index, #tokens do
    local token = tokens[i]
    if token.kind == "symbol" then
      if token.text == "(" then
        depth = depth + 1
      elseif token.text == ")" then
        depth = depth - 1
        if depth == 0 then
          return i
        end
      end
    end
  end
end

local function find_matching_square(tokens, open_index, end_index)
  local depth = 0
  for i = open_index, end_index do
    local token = tokens[i]
    if token.kind == "symbol" then
      if token.text == "[" then
        depth = depth + 1
      elseif token.text == "]" then
        depth = depth - 1
        if depth == 0 then
          return i
        end
      end
    end
  end
end

local function strip_overload_suffix(line)
  local stripped = line:gsub("%s*%(%s*%+%s*%d+%s+overloads?%s*%)%s*$", "")
  return stripped
end

local function split_type_and_name(lines_tokens, line, start_index, end_index)
  if start_index > end_index then
    return nil
  end
  local depth = 0
  local last_boundary
  for i = start_index, end_index do
    local token = lines_tokens[i]
    local prev = lines_tokens[i - 1]
    if i > start_index then
      local gap = line:sub(prev.end_col + 1, token.start_col)
      if depth == 0 and gap:match("%s") then
        last_boundary = i
      end
    end
    if token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
      end
    end
  end
  return last_boundary
end

local function highlight_method_name(buf, row, tokens, start_index, end_index, line)
  -- Qualified name: [Namespace.Type.]Method[<T>](...)
  local depth = 0
  local last_dot
  for i = start_index, end_index do
    local token = tokens[i]
    if token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
      elseif token.text == "." and depth == 0 then
        last_dot = i
      end
    end
  end

  local method_start = start_index
  if last_dot then
    if last_dot > start_index then
      mark_type_tokens(buf, row, tokens, start_index, last_dot - 1)
    end
    method_start = last_dot + 1
  end

  if method_start <= end_index then
    local method_token = tokens[method_start]
    if method_token and method_token.kind == "ident" then
      mark_token(buf, row, method_token, hl.method)
      if method_start + 1 <= end_index then
        mark_type_tokens(buf, row, tokens, method_start + 1, end_index)
      end
    end
  end
  _ = line
end

local function highlight_parameters(buf, row, line, tokens, start_index, end_index)
  local param_start = start_index
  local depth = 0
  local angle_depth = 0
  for i = start_index, end_index + 1 do
    local token = tokens[i]
    local is_end = i > end_index
    local is_separator = false
    if not is_end and token.kind == "symbol" then
      if token.text == "(" or token.text == "[" or token.text == "{" then
        depth = depth + 1
      elseif token.text == ")" or token.text == "]" or token.text == "}" then
        depth = math.max(depth - 1, 0)
      elseif token.text == "<" then
        angle_depth = angle_depth + 1
      elseif token.text == ">" then
        angle_depth = math.max(angle_depth - 1, 0)
      elseif token.text == "," and depth == 0 and angle_depth == 0 then
        is_separator = true
      end
    end
    if is_end or is_separator then
      local param_end = i - 1
      if param_start <= param_end then
        local inner_start, inner_end = param_start, param_end
        local start_token = tokens[inner_start]
        if start_token and start_token.kind == "symbol" and start_token.text == "[" then
          local match = find_matching_square(tokens, inner_start, inner_end)
          if match == inner_end then
            inner_start = inner_start + 1
            inner_end = inner_end - 1
          end
        end

        local first = inner_start
        -- Skip leading parameter modifiers.
        while first <= inner_end do
          local token = tokens[first]
          if token.kind == "ident" and modifier_keywords[token.text] then
            mark_token(buf, row, token, hl.modifier_keyword)
            first = first + 1
          else
            break
          end
        end
        -- Stop at default value.
        local eq_index
        local pdepth, pangle = 0, 0
        for j = first, inner_end do
          local token = tokens[j]
          if token.kind == "symbol" then
            if token.text == "(" or token.text == "[" or token.text == "{" then
              pdepth = pdepth + 1
            elseif token.text == ")" or token.text == "]" or token.text == "}" then
              pdepth = math.max(pdepth - 1, 0)
            elseif token.text == "<" then
              pangle = pangle + 1
            elseif token.text == ">" then
              pangle = math.max(pangle - 1, 0)
            elseif token.text == "=" and pdepth == 0 and pangle == 0 then
              eq_index = j
              break
            end
          end
        end
        local type_end = eq_index and (eq_index - 1) or inner_end
        local boundary = split_type_and_name(tokens, line, first, type_end)
        if boundary then
          if boundary > first then
            mark_type_tokens(buf, row, tokens, first, boundary - 1)
          end
          local name_token = tokens[boundary]
          if name_token and name_token.kind == "ident" then
            mark_token(buf, row, name_token, hl.parameter)
          end
        elseif first <= type_end then
          mark_type_tokens(buf, row, tokens, first, type_end)
        end

        if eq_index then
          for j = eq_index, inner_end do
            local token = tokens[j]
            if token.kind == "ident" then
              if token.text == "null" or token.text == "true" or token.text == "false" then
                mark_token(buf, row, token, hl.literal)
              elseif token.text == "default" then
                mark_token(buf, row, token, hl.constraint_keyword)
              elseif next_is_dot(tokens, j) then
                -- Namespace segment: leave unstyled.
              elseif builtin_types[token.text] then
                mark_token(buf, row, token, hl.builtin_type)
              end
            elseif token.kind == "symbol" then
              if token.text == "=" then
                mark_token(buf, row, token, hl.operator)
              elseif token.text == "(" or token.text == ")" or token.text == "[" or token.text == "]" then
                mark_token(buf, row, token, hl.bracket)
              end
            end
          end
        end
      end
      param_start = i + 1
    end
  end
end

local function highlight_method_line(buf, row, line, tokens)
  local stripped = strip_overload_suffix(line)
  if #stripped ~= #line then
    tokens = tokenize(stripped)
  end
  local open_index
  for i, token in ipairs(tokens) do
    if token.kind == "symbol" and token.text == "(" then
      open_index = i
      break
    end
  end
  if not open_index then
    return false
  end
  local close_index = find_matching_paren(tokens, open_index)
  if not close_index then
    return false
  end

  -- Reject prose lines containing parentheses; signatures have a header before '('
  -- and nothing meaningful after ')'.
  if open_index < 2 or close_index ~= #tokens then
    return false
  end

  local header_end = open_index - 1
  local has_ident = false
  for i = 1, header_end do
    if tokens[i].kind == "ident" then
      has_ident = true
      break
    end
  end
  if not has_ident then
    return false
  end

  clear_line(buf, row, #line)

  local boundary = split_type_and_name(tokens, stripped, 1, header_end)
  local prefix_end
  local name_start
  if boundary and boundary > 1 then
    prefix_end = boundary - 1
    name_start = boundary
  else
    prefix_end = 0
    name_start = 1
  end

  local first_prefix = 1
  while first_prefix <= prefix_end do
    local token = tokens[first_prefix]
    if token.kind == "ident" and modifier_keywords[token.text] then
      mark_token(buf, row, token, hl.modifier_keyword)
      first_prefix = first_prefix + 1
    else
      break
    end
  end
  if first_prefix <= prefix_end then
    mark_type_tokens(buf, row, tokens, first_prefix, prefix_end)
  end
  highlight_method_name(buf, row, tokens, name_start, header_end, stripped)

  mark_token(buf, row, tokens[open_index], hl.bracket)
  mark_token(buf, row, tokens[close_index], hl.bracket)
  highlight_parameters(buf, row, stripped, tokens, open_index + 1, close_index - 1)
  for i = open_index + 1, close_index - 1 do
    local token = tokens[i]
    if token.kind == "symbol" and token.text == "," then
      mark_token(buf, row, token, hl.delimiter)
    elseif token.kind == "symbol" and (token.text == "(" or token.text == ")" or token.text == "[" or token.text == "]") then
      mark_token(buf, row, token, hl.bracket)
    end
  end
  return true
end

local function highlight_property_name(buf, row, tokens, start_index, end_index)
  local depth = 0
  local last_dot
  for i = start_index, end_index do
    local token = tokens[i]
    if token.kind == "symbol" then
      if token.text == "<" then
        depth = depth + 1
      elseif token.text == ">" then
        depth = math.max(depth - 1, 0)
      elseif token.text == "." and depth == 0 then
        last_dot = i
      end
    end
  end

  local property_start = start_index
  if last_dot then
    if last_dot > start_index then
      mark_type_tokens(buf, row, tokens, start_index, last_dot - 1)
    end
    property_start = last_dot + 1
  end
  local property_token = tokens[property_start]
  if property_token and property_token.kind == "ident" then
    mark_token(buf, row, property_token, hl.property)
  end
end

local property_accessor_keywords = {
  get = true,
  set = true,
  init = true,
  add = true,
  remove = true,
}

local function highlight_property_line(buf, row, line, tokens)
  local open_index
  for i, token in ipairs(tokens) do
    if token.kind == "symbol" and token.text == "{" then
      open_index = i
      break
    end
  end
  if not open_index or open_index < 2 then
    return false
  end

  local depth = 0
  local close_index
  local has_accessor = false
  for i = open_index, #tokens do
    local token = tokens[i]
    if token.kind == "symbol" and token.text == "{" then
      depth = depth + 1
    elseif token.kind == "symbol" and token.text == "}" then
      depth = depth - 1
      if depth == 0 then
        close_index = i
        break
      end
    elseif token.kind == "ident" and property_accessor_keywords[token.text] then
      has_accessor = true
    end
  end
  if not close_index or not has_accessor then
    return false
  end

  clear_line(buf, row, #line)

  local first = 1
  while first < open_index do
    local token = tokens[first]
    if token.kind == "ident" and modifier_keywords[token.text] then
      mark_token(buf, row, token, hl.modifier_keyword)
      first = first + 1
    else
      break
    end
  end

  local boundary = split_type_and_name(tokens, line, first, open_index - 1)
  if boundary and boundary > first then
    mark_type_tokens(buf, row, tokens, first, boundary - 1)
    highlight_property_name(buf, row, tokens, boundary, open_index - 1)
  else
    highlight_property_name(buf, row, tokens, first, open_index - 1)
  end

  mark_token(buf, row, tokens[open_index], hl.bracket)
  mark_token(buf, row, tokens[close_index], hl.bracket)
  for i = open_index + 1, close_index - 1 do
    local token = tokens[i]
    if token.kind == "ident" and (property_accessor_keywords[token.text] or modifier_keywords[token.text]) then
      mark_token(buf, row, token, hl.keyword)
    elseif token.kind == "symbol" and token.text == ";" then
      mark_token(buf, row, token, hl.delimiter)
    end
  end

  for j = close_index + 1, #tokens do
    local token = tokens[j]
    if token.kind == "symbol" and token.text == "=" then
      mark_token(buf, row, token, hl.operator)
    elseif token.kind == "ident" then
      if token.text == "null" or token.text == "true" or token.text == "false" then
        mark_token(buf, row, token, hl.literal)
      elseif token.text == "default" then
        mark_token(buf, row, token, hl.constraint_keyword)
      elseif builtin_types[token.text] then
        mark_token(buf, row, token, hl.builtin_type)
      end
    end
  end

  return true
end

local function highlight_code_line(buf, row, line)
  local trimmed = vim.trim(line)
  if trimmed == "" then
    return
  end
  local tokens = tokenize(line)
  if #tokens == 0 then
    return
  end
  if highlight_type_line(buf, row, line, tokens) then
    return
  end
  if highlight_method_line(buf, row, line, tokens) then
    return
  end
  highlight_property_line(buf, row, line, tokens)
end

function M.highlight_preview(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local in_fence = false
  local fence_lang = nil
  for row, line in ipairs(lines) do
    local fence = line:match("^%s*```%s*([%w_#+-]*)%s*$")
    if fence ~= nil then
      if in_fence then
        in_fence = false
        fence_lang = nil
      else
        in_fence = true
        fence_lang = fence:lower()
      end
    elseif in_fence and (fence_lang == "" or fence_languages[fence_lang]) then
      highlight_code_line(buf, row - 1, line)
    end
  end
end

return M
