local M = {}

local ignored_process_patterns = {
  "msbuild",
  "vbcscompiler",
  "roslyn",
  "easydotnet",
  "dotnet%-counters",
}

local function is_ignored_process(process)
  local haystack = (process.name .. " " .. process.command):lower()
  for _, pattern in ipairs(ignored_process_patterns) do
    if haystack:find(pattern) then
      return true
    end
  end
  return false
end

local function list_processes()
  local result = vim.system({ "dotnet-counters", "ps" }, { text = true }):wait(5000)
  if result.code ~= 0 then
    local message = vim.trim(result.stderr or result.stdout or "failed to list .NET processes")
    vim.notify("[dotnet-counters] " .. message, vim.log.levels.ERROR)
    return nil
  end

  local processes = {}
  for line in (result.stdout or ""):gmatch("[^\r\n]+") do
    local pid, name, command = line:match("^%s*(%d+)%s+(%S+)%s*(.*)$")
    if pid then
      table.insert(processes, {
        pid = tonumber(pid),
        name = name,
        command = command or "",
      })
    end
  end
  return processes
end

local function start_monitor(pid, counters)
  local cmd = {
    "dotnet-counters",
    "monitor",
    "--process-id",
    tostring(pid),
    "--refresh-interval",
    "1",
  }
  if counters and counters ~= "" then
    vim.list_extend(cmd, { "--counters", counters })
  end

  require("snacks").terminal.toggle(cmd, {
    win = {
      position = "float",
      width = 0.9,
      height = 0.85,
      border = "single",
      title = " dotnet-counters · PID " .. pid .. " ",
    },
  })
end

function M.open(counters)
  if vim.fn.executable("dotnet-counters") == 0 then
    vim.notify("[dotnet-counters] dotnet-counters is not installed or not in PATH", vim.log.levels.ERROR)
    return
  end

  local processes = list_processes()
  if not processes then
    return
  end
  if #processes == 0 then
    vim.notify("[dotnet-counters] No running .NET processes found", vim.log.levels.WARN)
    return
  end

  local candidates = vim.tbl_filter(function(process)
    return not is_ignored_process(process)
  end, processes)
  if #candidates == 0 then
    candidates = processes
  end

  if #candidates == 1 then
    start_monitor(candidates[1].pid, counters)
    return
  end

  table.sort(candidates, function(a, b)
    if a.name == b.name then
      return a.pid < b.pid
    end
    return a.name < b.name
  end)

  local items = {}
  for _, process in ipairs(candidates) do
    table.insert(items, {
      text = string.format("%-8d %-24s %s", process.pid, process.name, process.command),
      pid = process.pid,
    })
  end

  require("snacks").picker.pick({
    title = "dotnet-counters: select .NET process",
    items = items,
    format = "text",
    layout = "select",
    confirm = function(picker, item)
      picker:close()
      if item and item.pid then
        start_monitor(item.pid, counters)
      end
    end,
  })
end

vim.api.nvim_create_user_command("DotnetCounters", function(opts)
  M.open(opts.args ~= "" and opts.args or nil)
end, { nargs = "*", desc = "Monitor .NET counters with dotnet-counters" })

return M
