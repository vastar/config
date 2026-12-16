-- UUID and timestamp generators

local M = {}

local function can_run(name)
  if vim.fn.executable(name) == 1 then
    return true
  end
  if vim.fn.has("win32") == 1 then
    for _, ext in ipairs({ ".exe", ".cmd", ".bat", ".ps1" }) do
      if vim.fn.executable(name .. ext) == 1 then
        return true
      end
    end
  end
  return false
end

local function uuid_fallback()
  local seed = table.concat({
    tostring(vim.uv.hrtime()),
    tostring(vim.fn.getpid()),
    tostring(os.time()),
    tostring(math.random()),
  }, ":")
  local h = vim.fn.sha256(seed):sub(1, 32)
  local variant_index = tonumber(h:sub(17, 17), 16) % 4 + 1
  local variant = ("89ab"):sub(variant_index, variant_index)
  h = h:sub(1, 12) .. "4" .. h:sub(14, 16) .. variant .. h:sub(18, 32)
  return string.format("%s-%s-%s-%s-%s", h:sub(1, 8), h:sub(9, 12), h:sub(13, 16), h:sub(17, 20), h:sub(21, 32))
end

local function get_uuid()
  if can_run("uuidgen") then
    local ok, result = pcall(function()
      return vim.system({ "uuidgen" }, { text = true }):wait(2000)
    end)
    if ok and result and result.code == 0 then
      local value = vim.trim(result.stdout or ""):lower()
      if value:match("^%x+%-%x+%-%x+%-%x+%-%x+$") then
        return value
      end
    end
  end
  return uuid_fallback()
end

local function uuid_format(base, upper, no_dashes, braces)
  local value = no_dashes and base:gsub("-", "") or base
  if upper then
    value = value:upper()
  end
  if braces then
    value = "{" .. value .. "}"
  end
  return value
end

local function insert_text(text)
  local buf = vim.api.nvim_get_current_buf()
  local win = vim.api.nvim_get_current_win()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local lines = vim.split(text, "\n", { plain = true })
  vim.api.nvim_buf_set_text(buf, row - 1, col, row - 1, col, lines)
  local end_row = row + #lines - 1
  local end_col = #lines - 1 == 0 and (col + #lines[1] - 1) or #lines[#lines] - 1
  vim.api.nvim_win_set_cursor(win, { end_row, math.max(end_col, 0) })
end

local function pick(items, title, callback)
  require("snacks").picker.pick({
    title = title,
    items = items,
    format = "text",
    preview = "none",
    layout = { preset = "default", preview = false },
    on_show = function(picker)
      picker:focus("list")
    end,
    confirm = function(picker, item)
      picker:close()
      if item then
        callback(item.value)
      end
    end,
  })
end

local function uuid_default()
  insert_text(get_uuid())
end

local function uuid_picker()
  local base = get_uuid()
  local items = {}
  local formats = {
    { no_dashes = false, braces = false },
    { no_dashes = true, braces = false },
    { no_dashes = false, braces = true },
  }
  for _, format in ipairs(formats) do
    for _, upper in ipairs({ false, true }) do
      local value = uuid_format(base, upper, format.no_dashes, format.braces)
      table.insert(items, { text = value, value = value })
    end
  end
  pick(items, "UUID format", insert_text)
end

local function tz_offset(now)
  local local_time = os.date("*t", now)
  local utc_time = os.date("!*t", now)
  local offset = os.difftime(os.time(local_time), os.time(utc_time))
  local sign = offset >= 0 and "+" or "-"
  offset = math.abs(offset)
  local hours = math.floor(offset / 3600)
  local minutes = math.floor((offset % 3600) / 60)
  return string.format("%s%02d:%02d", sign, hours, minutes)
end

local function timestamp_default()
  local now = os.time()
  insert_text(os.date("%Y-%m-%d %H:%M:%S", now) .. tz_offset(now))
end

local function timestamp_picker()
  local now = os.time()
  local offset = tz_offset(now)
  local values = {
    os.date("%Y-%m-%d %H:%M:%S", now) .. offset,
    os.date("%Y-%m-%dT%H:%M:%S", now) .. offset,
    os.date("%Y-%m-%d %H:%M:%S", now),
    os.date("%Y-%m-%dT%H:%M:%S", now),
    os.date("!%Y-%m-%d %H:%M:%SZ", now),
    os.date("!%Y-%m-%dT%H:%M:%SZ", now),
    os.date("%Y-%m-%d", now),
    os.date("%x %X", now),
    os.date("%x", now),
  }
  local items = {}
  for _, value in ipairs(values) do
    table.insert(items, { text = value, value = value })
  end
  pick(items, "Timestamp format", insert_text)
end

local lorem_ipsum = table.concat({
  "Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.",
  "Ut enim ad minim veniam, quis nostrud exercitation ullamco laboris nisi ut aliquip ex ea commodo consequat.",
  "Duis aute irure dolor in reprehenderit in voluptate velit esse cillum dolore eu fugiat nulla pariatur.",
  "Excepteur sint occaecat cupidatat non proident, sunt in culpa qui officia deserunt mollit anim id est laborum.",
}, " ")

local function lorem_default()
  insert_text(lorem_ipsum)
end

M.uuid = get_uuid
M.uuid_variants = uuid_picker
M.lorem = lorem_default

function M.setup()
  vim.keymap.set("n", "<leader>iu", uuid_default, { desc = "Insert UUID" })
  vim.keymap.set("n", "<leader>iU", uuid_picker, { desc = "Insert UUID (choose format)" })
  vim.keymap.set("n", "<leader>it", timestamp_default, { desc = "Insert timestamp" })
  vim.keymap.set("n", "<leader>iT", timestamp_picker, { desc = "Insert timestamp (choose format)" })
  vim.keymap.set("n", "<leader>il", lorem_default, { desc = "Insert Lorem ipsum" })
end

M.setup()

return M
