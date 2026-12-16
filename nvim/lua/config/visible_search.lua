-- Search forward only within the currently visible lines of a window.

local M = {}

local states = {} -- window id -> { pattern, forward, bufnr, match_id, w0, w1 }
local preview_matches = {} -- window id -> match id
local last_pattern
local prompt_active = false
local prompt_win
local saved_incsearch

local function clear_highlight(win)
  local state = states[win]
  if state and state.match_id then
    pcall(vim.fn.matchdelete, state.match_id, win)
    state.match_id = nil
  end
end

local function clear_window(win)
  clear_highlight(win)
  states[win] = nil
end

local function clear_preview(win)
  local id = preview_matches[win]
  if id then
    pcall(vim.fn.matchdelete, id, win)
    preview_matches[win] = nil
  end
end

local function is_visible_search_match(match)
  return match.group == "Search" and match.pattern:sub(1, 3) == "\\%>"
end

local function clear_all()
  for win in pairs(states) do
    if vim.api.nvim_win_is_valid(win) then
      clear_window(win)
    else
      states[win] = nil
    end
  end
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if vim.api.nvim_win_is_valid(win) then
      clear_preview(win)
      for _, match in ipairs(vim.fn.getmatches(win)) do
        if is_visible_search_match(match) then
          pcall(vim.fn.matchdelete, match.id, win)
        end
      end
    end
  end
end

local function case_prefix(pattern)
  if pattern:find("\\c", 1, true) or pattern:find("\\C", 1, true) then
    return ""
  end
  if not vim.o.ignorecase then
    return ""
  end
  if vim.o.smartcase then
    local stripped = pattern:gsub("\\.", "")
    if stripped:find("%u") then
      return "\\C"
    end
  end
  return "\\c"
end

local function visible_pattern(pattern, win)
  local first = vim.fn.line("w0", win)
  local last = vim.fn.line("w$", win)
  return string.format([[\%%>%dl\%%<%dl%s\%%(%s\)]], first - 1, last + 1, case_prefix(pattern), pattern)
end

local function redraw_window(_, _)
  pcall(vim.cmd, "redraw")
end

local function update_highlight(win, state, force)
  if not vim.api.nvim_win_is_valid(win) then
    states[win] = nil
    return
  end
  if vim.api.nvim_win_get_buf(win) ~= state.bufnr then
    clear_window(win)
    return
  end
  local first = vim.fn.line("w0", win)
  local last = vim.fn.line("w$", win)
  if not force and state.match_id and state.w0 == first and state.w1 == last then
    return
  end
  clear_highlight(win)
  local ok, match_id = pcall(vim.fn.matchadd, "Search", visible_pattern(state.pattern, win), 10, -1, {
    window = win,
  })
  if ok then
    state.match_id = match_id
    state.w0 = first
    state.w1 = last
  end
  redraw_window(win, state.bufnr)
end

local function search_pattern(win, pattern, forward, set_direction)
  local bounded = visible_pattern(pattern, win)
  local flags = forward and "" or "b"
  local ok, found = pcall(vim.fn.search, bounded, flags)
  if not ok then
    vim.notify(tostring(found), vim.log.levels.ERROR)
    return false
  end

  last_pattern = pattern
  vim.fn.histadd("/", pattern)

  local bufnr = vim.api.nvim_win_get_buf(win)
  local state = states[win]
  if not state or state.bufnr ~= bufnr then
    if state then
      clear_highlight(win)
    end
    state = { pattern = pattern, forward = forward, bufnr = bufnr }
    states[win] = state
  elseif set_direction then
    state.pattern = pattern
    state.forward = forward
  else
    state.pattern = pattern
  end

  update_highlight(win, state, true)

  if found == 0 then
    vim.notify("Pattern not found on visible screen: " .. pattern, vim.log.levels.WARN)
  end
  return true
end

local function update_preview(pattern)
  if not prompt_active or not prompt_win or not vim.api.nvim_win_is_valid(prompt_win) then
    return
  end
  clear_preview(prompt_win)
  if pattern == "" then
    return
  end
  local bounded = visible_pattern(pattern, prompt_win)
  local ok, match_id = pcall(vim.fn.matchadd, "Search", bounded, 20, -1, {
    window = prompt_win,
  })
  if ok then
    preview_matches[prompt_win] = match_id
  end
  redraw_window(prompt_win, vim.api.nvim_win_get_buf(prompt_win))
end

local function prompt_search()
  prompt_active = true
  prompt_win = vim.api.nvim_get_current_win()
  saved_incsearch = vim.o.incsearch
  vim.o.incsearch = false
  clear_all()
  vim.api.nvim_feedkeys("/", "n", false)
end

local function repeat_search(reverse, count)
  local win = vim.api.nvim_get_current_win()
  local state = states[win]
  if not state or state.bufnr ~= vim.api.nvim_win_get_buf(win) then
    return false
  end
  local forward = state.forward
  if reverse then
    forward = not forward
  end
  count = count and count > 0 and count or 1
  for _ = 1, count do
    search_pattern(win, state.pattern, forward, false)
  end
  return true
end

function M.find(pattern, forward)
  return search_pattern(vim.api.nvim_get_current_win(), pattern, forward, true)
end

function M.repeat_search(reverse, count)
  return repeat_search(reverse, count)
end

function M.setup()
  vim.keymap.set("n", "<A-/>", prompt_search, { desc = "Search visible screen" })

  vim.keymap.set("n", "n", function()
    if not repeat_search(false, vim.v.count) then
      vim.cmd("normal! " .. (vim.v.count > 0 and tostring(vim.v.count) or "") .. "n")
    end
  end, { desc = "Next search match" })

  vim.keymap.set("n", "N", function()
    if not repeat_search(true, vim.v.count) then
      vim.cmd("normal! " .. (vim.v.count > 0 and tostring(vim.v.count) or "") .. "N")
    end
  end, { desc = "Previous search match" })

  vim.keymap.set("n", "<C-l>", function()
    clear_all()
    vim.cmd("nohlsearch")
    vim.cmd("diffupdate")
    vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace("nvim.multicursor"), 0, -1)
    vim.cmd("redraw!")
  end, { desc = "Clear search highlights and redraw" })

  local group = vim.api.nvim_create_augroup("visible_search", { clear = true })

  local function refresh_visible_highlights()
    for win, state in pairs(states) do
      if not vim.api.nvim_win_is_valid(win) then
        states[win] = nil
      elseif vim.api.nvim_win_get_buf(win) ~= state.bufnr then
        clear_window(win)
      else
        update_highlight(win, state, false)
      end
    end
  end

  vim.api.nvim_create_autocmd({ "WinScrolled", "CursorMoved", "VimResized" }, {
    group = group,
    callback = refresh_visible_highlights,
  })

  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(args)
      local win = tonumber(args.match)
      if win then
        clear_window(win)
        clear_preview(win)
      end
    end,
  })

  vim.api.nvim_create_autocmd("CmdlineEnter", {
    group = group,
    callback = function()
      local cmdtype = vim.fn.getcmdtype()
      if cmdtype == "/" or cmdtype == "?" then
        clear_all()
      end
    end,
  })

  vim.api.nvim_create_autocmd("CmdlineChanged", {
    group = group,
    callback = function()
      if not prompt_active or vim.fn.getcmdtype() ~= "/" then
        return
      end
      update_preview(vim.fn.getcmdline())
    end,
  })

  vim.api.nvim_create_autocmd("CmdlineLeave", {
    group = group,
    callback = function()
      if not prompt_active then
        return
      end
      local cmdtype = vim.fn.getcmdtype()
      if cmdtype ~= "/" then
        return
      end
      local win = prompt_win
      local pattern = vim.fn.getcmdline()
      local exit_char = vim.v.char
      prompt_active = false
      prompt_win = nil
      if saved_incsearch ~= nil then
        vim.o.incsearch = saved_incsearch
        saved_incsearch = nil
      end
      if win then
        clear_preview(win)
      end
      if exit_char == "\r" or exit_char == "\n" then
        if pattern == "" then
          pattern = last_pattern or ""
        end
        vim.v.event.abort = true
        if pattern ~= "" and win and vim.api.nvim_win_is_valid(win) then
          vim.schedule(function()
            if vim.api.nvim_win_is_valid(win) then
              search_pattern(win, pattern, true, true)
            end
          end)
        end
      end
    end,
  })
end

M.setup()

return M
