-- Keep exception stops only when the frame has existing source or can be
-- decompiled with ilspycmd; otherwise resume automatically.

local M = {}
local uv = vim.uv
local decompile = require("config.dotnet.dotnet_decompile")

local installed = false
local pending = setmetatable({}, { __mode = "k" })
local modules_cache = setmetatable({}, { __mode = "k" })

local function source_exists(frame)
  local source = frame.source
  if not source then
    return false
  end
  if source.sourceReference and source.sourceReference ~= 0 then
    return true
  end
  local path = source.path
  if type(path) ~= "string" or path == "" then
    return false
  end
  if path:match("^%a[%w+.-]*://") then
    return true
  end
  local stat = uv.fs_stat(path)
  return stat ~= nil and stat.type == "file"
end

local function normalize_path(path)
  if type(path) ~= "string" or path == "" then
    return nil
  end
  path = path:gsub("^file://", "")
  return vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
end

local function is_under(path, dir)
  if not path or not dir then
    return false
  end
  dir = dir:gsub("/+$", "")
  return path == dir or path:sub(1, #dir + 1) == dir .. "/"
end

local csproj_cache = {}

local function has_project_ancestor(path)
  local dir = vim.fs.dirname(path)
  if not dir then
    return false
  end
  if csproj_cache[dir] ~= nil then
    return csproj_cache[dir]
  end
  local found = vim
    .fs.find(function(name)
      return name:match("%.[cf]sproj$") ~= nil
    end, { path = dir, upward = true, type = "file", limit = 1 })[1]
  csproj_cache[dir] = found ~= nil
  return csproj_cache[dir]
end

-- User code lives in the current workspace, under a project with .csproj/.fsproj,
-- and is not a downloaded/decompiled artifact.
local function is_user_source(path)
  local abs = normalize_path(path)
  if not abs then
    return false
  end
  local cache_dir = vim.fs.normalize(vim.fn.stdpath("cache"))
  if is_under(abs, cache_dir) then
    return false
  end
  local cwd = vim.fs.normalize(vim.fn.getcwd())
  if is_under(abs, cwd) then
    return true
  end
  return has_project_ancestor(abs)
end

local function is_internal_assembly(path)
  local abs = normalize_path(path)
  if not abs then
    return false
  end
  local cache_dir = vim.fs.normalize(vim.fn.stdpath("cache"))
  if is_under(abs, cache_dir) then
    return false
  end
  local cwd = vim.fs.normalize(vim.fn.getcwd())
  if is_under(abs, cwd) then
    return true
  end
  return has_project_ancestor(abs)
end

local function has_explicit_breakpoint(frame)
  local source = frame.source
  if not source or (source.sourceReference and source.sourceReference ~= 0) then
    return false
  end
  local path = normalize_path(source.path)
  if not path then
    return false
  end
  local ok, breakpoints = pcall(require, "dap.breakpoints")
  if not ok then
    return false
  end
  for bufnr, bps in pairs(breakpoints.get()) do
    local bufnr_path = normalize_path(vim.api.nvim_buf_get_name(bufnr))
    if bufnr_path == path then
      for _, bp in ipairs(bps) do
        if bp.line == frame.line then
          return true
        end
      end
    end
  end
  return false
end

local function get_modules(session, cb)
  if modules_cache[session] ~= nil then
    cb(modules_cache[session])
    return
  end
  session:request("modules", { startFrame = 0, filter = "", pageSize = 0 }, function(err, response)
    local map = {}
    if not err and response and response.modules then
      for _, mod in ipairs(response.modules) do
        if mod.id ~= nil and mod.path and mod.path ~= "" then
          map[mod.id] = mod
        end
      end
    end
    modules_cache[session] = next(map) and map or false
    cb(modules_cache[session])
  end)
end

local function handle_frames(session, thread_id, frames)
  local function select_frame(frame)
    if not session.current_frame or session.current_frame.id ~= frame.id then
      session:_frame_set(frame)
    end
  end

  -- Never skip an explicit user breakpoint, even in external code.
  for _, frame in ipairs(frames) do
    if source_exists(frame) and has_explicit_breakpoint(frame) then
      select_frame(frame)
      return
    end
  end

  -- Stop only in user code with real source; skip external libraries.
  for _, frame in ipairs(frames) do
    if source_exists(frame) and is_user_source(frame.source.path) then
      select_frame(frame)
      return
    end
  end

  -- No user source: try to decompile only internal (workspace) assemblies,
  -- never external libraries/runtime.
  local index = 0
  local max_attempts = math.min(#frames, 8)

  local function try_next()
    index = index + 1
    local frame = frames[index]
    if not frame or index > max_attempts then
      if session.stopped_thread_id == thread_id then
        session:_step("continue")
      end
      return
    end

    get_modules(session, function(modmap)
      local source_path = frame.source and frame.source.path
      local mod = modmap and frame.moduleId and modmap[frame.moduleId]
      local assembly = mod and mod.path or nil
      if (not assembly or assembly == "") and type(source_path) == "string" then
        local candidate = source_path:gsub("^file://", "")
        if candidate:match("%.dll$") then
          assembly = candidate
        end
      end

      if not assembly or assembly == "" or not is_internal_assembly(assembly) then
        try_next()
        return
      end

      decompile.decompile_frame(frame, assembly, function(ok, path, line)
        if ok and path then
          frame.source = {
            name = frame.source and frame.source.name or vim.fn.fnamemodify(path, ":t"),
            path = path,
          }
          frame.line = line or 1
          frame.column = 1
          select_frame(frame)
        else
          try_next()
        end
      end)
    end)
  end

  try_next()
end

function M.install(dap)
  if installed then
    return
  end
  installed = true

  -- Hide the transient "Source missing" message for exception stops that we
  -- are about to filter (either jump to another frame, decompile, or resume).
  local dap_utils = require("dap.utils")
  local orig_notify = dap_utils.notify
  dap_utils.notify = function(msg, log_level)
    if next(pending) ~= nil and type(msg) == "string" and msg:find("^Source missing, cannot jump to frame") then
      return
    end
    return orig_notify(msg, log_level)
  end

  dap.listeners.after.event_stopped["plugins.dap.exception_filter"] = function(session, body)
    if body and body.reason == "exception" and body.threadId then
      pending[session] = { thread_id = body.threadId }
    end
  end

  dap.listeners.before.event_continued["plugins.dap.exception_filter"] = function(session)
    pending[session] = nil
  end
  dap.listeners.before.event_terminated["plugins.dap.exception_filter"] = function(session)
    pending[session] = nil
    modules_cache[session] = nil
  end
  dap.listeners.before.event_exited["plugins.dap.exception_filter"] = function(session)
    pending[session] = nil
    modules_cache[session] = nil
  end
  dap.listeners.after.disconnect["plugins.dap.exception_filter"] = function(session)
    pending[session] = nil
    modules_cache[session] = nil
  end

  dap.listeners.after.stackTrace["plugins.dap.exception_filter"] =
    function(session, err, response, request)
      if not request or not request.threadId then
        return
      end
      local state = pending[session]
      if not state or state.thread_id ~= request.threadId then
        return
      end
      pending[session] = nil
      if err or not response or not response.stackFrames then
        return
      end
      handle_frames(session, request.threadId, response.stackFrames)
    end
end

return M
