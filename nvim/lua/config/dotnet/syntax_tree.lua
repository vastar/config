-- Display the Roslyn syntax tree for the current C# buffer, with source sync and syntax highlighting.

local M = {}

local helper_path = vim.fn.stdpath("config") .. "/tools/roslyn-syntax-tree.cs"
local ns = vim.api.nvim_create_namespace("roslyn_syntax_tree")
local source_hl_ns = vim.api.nvim_create_namespace("roslyn_syntax_tree_source")
local states = {} -- tree buffer -> state

local function find_buffer(name)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_get_name(buf) == name then
      return buf
    end
  end
  return nil
end

local function parse_line(line)
  local indent, kind, sl, sc, el, ec, rest =
    line:match("^([ ]*)([%w_]+) %[(%d+):(%d+) %- (%d+):(%d+)%] ?(.*)$")
  if not kind then
    return nil
  end
  return {
    kind = kind,
    kind_start = #indent,
    kind_end = #indent + #kind,
    range_start = line:find("[", 1, true) - 1,
    range_end = line:find("]", 1, true) or #line,
    value = rest ~= "" and rest or nil,
    value_start = rest ~= "" and (line:find("] ", 1, true) and (line:find("] ", 1, true) + 1) or nil) or nil,
    sl = tonumber(sl),
    sc = tonumber(sc),
    el = tonumber(el),
    ec = tonumber(ec),
  }
end

local function highlight_tree(buf, lines)
  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  for row, line in ipairs(lines) do
    local parsed = parse_line(line)
    if parsed then
      local group = "@type"
      if parsed.kind:match("Keyword$") then
        group = "@keyword"
      elseif parsed.kind:match("Token$") then
        group = "@property"
      end
      vim.api.nvim_buf_set_extmark(buf, ns, row - 1, parsed.kind_start, {
        end_col = parsed.kind_end,
        hl_group = group,
      })
      vim.api.nvim_buf_set_extmark(buf, ns, row - 1, parsed.range_start, {
        end_col = parsed.range_end,
        hl_group = "Comment",
      })
      if parsed.value and parsed.value_start then
        vim.api.nvim_buf_set_extmark(buf, ns, row - 1, parsed.value_start, {
          end_col = #line,
          hl_group = "@string",
        })
      end
    elseif line:sub(1, 1) == "#" then
      vim.api.nvim_buf_set_extmark(buf, ns, row - 1, 0, {
        end_col = #line,
        hl_group = "Comment",
      })
    end
  end
end

local function get_source_win(state)
  if state.source_win and vim.api.nvim_win_is_valid(state.source_win) then
    if vim.api.nvim_win_get_buf(state.source_win) == state.source_buf then
      return state.source_win
    end
  end
  local wins = vim.fn.win_findbuf(state.source_buf)
  for _, win in ipairs(wins) do
    if vim.api.nvim_win_is_valid(win) then
      state.source_win = win
      return win
    end
  end
  return nil
end

local function line_offsets(buf)
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local offsets = {}
  local offset = 0
  for i, line in ipairs(lines) do
    offsets[i] = offset
    offset = offset + #line + 1
  end
  return offsets
end

local function range_contains(range, row, col, offsets)
  local start = (offsets[range.sl] or 0) + range.sc - 1
  local finish = (offsets[range.el] or 0) + range.ec - 1
  local pos = (offsets[row] or 0) + col - 1
  return pos >= start and pos < finish
end

local function utf16_col_to_byte(line, col)
  local ok, idx = pcall(vim.str_byteindex, line, "utf-16", col)
  if ok then
    return math.min(math.max(idx, 0), #line)
  end
  return math.min(math.max(col, 0), #line)
end

local function highlight_source_node(state, row)
  local range = state.ranges[row]
  if not range or not vim.api.nvim_buf_is_valid(state.source_buf) then
    return
  end
  vim.api.nvim_buf_clear_namespace(state.source_buf, source_hl_ns, 0, -1)
  local buffer_lines = vim.api.nvim_buf_get_lines(state.source_buf, 0, -1, false)
  local start_row = range.sl - 1
  local end_row = range.el - 1
  if start_row >= 0 and start_row < #buffer_lines and end_row >= 0 and end_row < #buffer_lines then
    local start_line = buffer_lines[start_row + 1]
    local end_line = buffer_lines[end_row + 1]
    local start_col = utf16_col_to_byte(start_line, range.sc - 1)
    local end_col = utf16_col_to_byte(end_line, range.ec - 1)
    if end_row == start_row and end_col < start_col then
      end_col = start_col
    end
    if end_row > start_row or end_col > start_col then
      vim.api.nvim_buf_set_extmark(state.source_buf, source_hl_ns, start_row, start_col, {
        end_row = end_row,
        end_col = end_col,
        hl_group = "Visual",
        priority = 200,
      })
    end
  end

  local win = get_source_win(state)
  if not win then
    return
  end
  local topline = vim.fn.line("w0", win)
  local botline = vim.fn.line("w$", win)
  local target
  if range.el < topline and range.sl < topline then
    target = { range.el, 0 }
  elseif range.sl > botline and range.el > botline then
    target = { range.sl - 1, 0 }
  end
  if target then
    state.syncing = true
    pcall(vim.api.nvim_win_set_cursor, win, target)
    vim.schedule(function()
      if states[state.tree_buf] == state then
        state.syncing = false
      end
    end)
  end
end

local function sync_tree_to_source(state)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  highlight_source_node(state, row)
end

local function find_tree_row(state, row, col)
  local offsets = line_offsets(state.source_buf)
  local best_row, best_size
  for i, range in ipairs(state.ranges) do
    if range_contains(range, row, col, offsets) then
      local size = ((offsets[range.el] or 0) + range.ec - 1) - ((offsets[range.sl] or 0) + range.sc - 1)
      if not best_size or size < best_size then
        best_size = size
        best_row = i
      end
    end
  end
  return best_row
end

local function sync_source_to_tree(state)
  if state.syncing then
    state.syncing = false
    return
  end
  if not vim.api.nvim_buf_is_valid(state.tree_buf) or not vim.api.nvim_buf_is_loaded(state.tree_buf) then
    return
  end
  local tree_win = vim.fn.win_findbuf(state.tree_buf)[1]
  if not tree_win then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  local best_row = find_tree_row(state, cursor[1], cursor[2] + 1)
  if best_row and vim.api.nvim_win_get_cursor(tree_win)[1] ~= best_row then
    vim.api.nvim_win_set_cursor(tree_win, { best_row, 0 })
  end
end

local function close_tree(buf)
  if states[buf] then
    pcall(vim.api.nvim_del_augroup_by_id, states[buf].augroup)
    if vim.api.nvim_buf_is_valid(states[buf].source_buf) then
      vim.api.nvim_buf_clear_namespace(states[buf].source_buf, source_hl_ns, 0, -1)
    end
    states[buf] = nil
  end
end

local function attach_sync(buf, source_buf, source_win, lines)
  local old = states[buf]
  if old then
    pcall(vim.api.nvim_del_augroup_by_id, old.augroup)
  end

  local ranges = {}
  for _, line in ipairs(lines) do
    local parsed = parse_line(line)
    if parsed then
      table.insert(ranges, { sl = parsed.sl, sc = parsed.sc, el = parsed.el, ec = parsed.ec })
    end
  end

  local group = vim.api.nvim_create_augroup("roslyn_syntax_tree_" .. buf, { clear = true })
  local state = {
    tree_buf = buf,
    source_buf = source_buf,
    source_win = source_win,
    ranges = ranges,
    augroup = group,
    syncing = false,
  }
  states[buf] = state

  vim.api.nvim_create_autocmd("CursorMoved", {
    group = group,
    buffer = buf,
    callback = function()
      sync_tree_to_source(state)
    end,
  })
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = group,
    buffer = source_buf,
    callback = function()
      sync_source_to_tree(state)
    end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = buf,
    once = true,
    callback = function()
      close_tree(buf)
    end,
  })
end

local function open_tree(lines, source_path, source_buf, source_win)
  local name = "roslyn-syntax-tree://" .. ((source_path ~= "" and source_path) or "buffer")
  local buf = find_buffer(name)
  if not buf then
    vim.cmd("vsplit")
    buf = vim.api.nvim_create_buf(true, true)
    vim.api.nvim_buf_set_name(buf, name)
  else
    local wins = vim.fn.win_findbuf(buf)
    if #wins > 0 then
      vim.api.nvim_set_current_win(wins[1])
    else
      vim.cmd("vsplit")
      vim.api.nvim_win_set_buf(0, buf)
    end
  end

  vim.bo[buf].modifiable = true
  vim.bo[buf].readonly = false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "text"
  vim.bo[buf].modifiable = false
  vim.bo[buf].readonly = true

  highlight_tree(buf, lines)
  attach_sync(buf, source_buf, source_win, lines)

  vim.keymap.set("n", "<CR>", function()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local range = states[buf] and states[buf].ranges[row]
    if not range then
      return
    end
    local win = get_source_win(states[buf])
    if win then
      vim.api.nvim_set_current_win(win)
      vim.api.nvim_win_set_cursor(win, { range.sl - 1, math.max(range.sc - 1, 0) })
    end
  end, { buffer = buf, nowait = true, desc = "Jump to node in source" })
  vim.keymap.set("n", "q", "<Cmd>close<CR>", { buffer = buf, nowait = true, desc = "Close syntax tree" })

  vim.api.nvim_set_current_buf(buf)
  vim.wo.winbar = "󰘧 Roslyn Syntax Tree" .. (source_path ~= "" and (" · " .. vim.fn.fnamemodify(source_path, ":t")) or "")
  local initial_row = 1
  if source_win and vim.api.nvim_win_is_valid(source_win) then
    local cursor = vim.api.nvim_win_get_cursor(source_win)
    initial_row = find_tree_row(states[buf], cursor[1], cursor[2] + 1) or 1
  end
  vim.api.nvim_win_set_cursor(0, { initial_row, 0 })
  highlight_source_node(states[buf], initial_row)
end

function M.show(path)
  local bufnr = vim.api.nvim_get_current_buf()
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local source_buf, source_win = bufnr, vim.api.nvim_get_current_win()
  local source_path = path and vim.fn.fnamemodify(path, ":p") or nil

  if not source_path and bufname ~= "" then
    source_path = bufname
  end

  if vim.bo[bufnr].filetype ~= "cs" and not source_path then
    vim.notify("Current buffer is not a C# file", vim.log.levels.WARN)
    return
  end

  local stdin
  local target
  if source_path and vim.api.nvim_buf_is_loaded(bufnr) and vim.api.nvim_buf_get_name(bufnr) == source_path then
    -- Use in-memory buffer so unsaved edits are included.
    target = "--stdin"
    stdin = table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), "\n") .. "\n"
  elseif source_path then
    target = source_path
    source_buf = find_buffer(source_path) or bufnr
  else
    vim.notify("No C# file path for current buffer", vim.log.levels.WARN)
    return
  end

  vim.notify("Parsing C# syntax tree...", vim.log.levels.INFO)
  vim.system({ helper_path, target }, { cwd = vim.fs.dirname(helper_path), text = true, stdin = stdin, timeout = 60000 }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        local output = vim.trim((result.stderr or "") .. "\n" .. (result.stdout or ""))
        vim.notify("Failed to parse Roslyn syntax tree:\n" .. output, vim.log.levels.ERROR)
        return
      end
      local lines = vim.split(result.stdout or "", "\n", { plain = true })
      if #lines > 0 and lines[#lines] == "" then
        table.remove(lines)
      end
      if #lines > 0 and source_path and lines[1] == "# " .. source_path then
        table.remove(lines, 1)
      end
      open_tree(lines, source_path or "", source_buf, source_win)
    end)
  end)
end

vim.api.nvim_create_user_command("RoslynSyntaxTree", function(opts)
  M.show(opts.args ~= "" and opts.args or nil)
end, { nargs = "?", complete = "file", desc = "Show Roslyn syntax tree for current C# file" })

vim.keymap.set("n", "<leader>lT", function()
  M.show()
end, { desc = "Show Roslyn syntax tree" })

return M
