local M = {}

local function notify(message, level)
  vim.notify("[dotnet-symbol] " .. message, level or vim.log.levels.INFO)
end

local function find_project_root()
  local bufname = vim.api.nvim_buf_get_name(0)
  local start = bufname ~= "" and vim.fs.dirname(bufname) or vim.fn.getcwd()

  local project = vim.fs.find(function(name)
    return name:match("%.csproj$") or name:match("%.fsproj$") or name:match("%.vbproj$")
  end, { path = start, upward = true, type = "file", limit = 1 })[1]
  if project then
    return vim.fs.dirname(project), "project"
  end

  local solution = vim.fs.find(function(name)
    return name:match("%.sln$") or name:match("%.slnx$") or name:match("%.slnf$")
  end, { path = start, upward = true, type = "file", limit = 1 })[1]
  if solution then
    return vim.fs.dirname(solution), "solution"
  end

  return nil
end

local function collect_missing_pdb_dlls(dir)
  local dlls = {}
  for _, path in ipairs(vim.fn.glob(dir .. "/*.dll", true, true)) do
    local name = vim.fs.basename(path)
    if not name:lower():match("%.resources%.dll$") then
      local pdb = path:gsub("%.[Dd][Ll][Ll]$", ".pdb")
      if vim.fn.filereadable(pdb) == 0 then
        table.insert(dlls, path)
      end
    end
  end
  table.sort(dlls)
  return dlls
end

local function find_output_dirs(root, kind)
  local project_dirs = {}
  if kind == "project" then
    project_dirs = { root }
  else
    local projects = vim.fs.find(function(name)
      return name:match("%.csproj$") or name:match("%.fsproj$") or name:match("%.vbproj$")
    end, { path = root, type = "file" })
    for _, project in ipairs(projects) do
      table.insert(project_dirs, vim.fs.dirname(project))
    end
  end

  local dirs = {}
  local seen = {}
  local function add(dir)
    if not seen[dir] and vim.fn.isdirectory(dir) == 1 then
      if #vim.fn.glob(dir .. "/*.dll", true, true) > 0 then
        seen[dir] = true
        table.insert(dirs, dir)
      end
    end
  end

  for _, project_dir in ipairs(project_dirs) do
    for _, pattern in ipairs({ "/bin/Debug/*", "/bin/*/Debug/*" }) do
      for _, path in ipairs(vim.fn.glob(project_dir .. pattern, true, true)) do
        if vim.fn.isdirectory(path) == 1 then
          add(path)
          for _, sub in ipairs(vim.fn.glob(path .. "/*", true, true)) do
            if vim.fn.isdirectory(sub) == 1 then
              add(sub)
            end
          end
        end
      end
    end
  end

  table.sort(dirs)
  return dirs
end

function M.download()
  if vim.fn.executable("dotnet-symbol") == 0 then
    notify("dotnet-symbol is not installed or not in PATH", vim.log.levels.ERROR)
    return
  end

  local root, kind = find_project_root()
  if not root then
    notify("No .csproj, .fsproj, .vbproj or .sln file found", vim.log.levels.WARN)
    return
  end

  local jobs = {}
  for _, dir in ipairs(find_output_dirs(root, kind)) do
    local dlls = collect_missing_pdb_dlls(dir)
    if #dlls > 0 then
      table.insert(jobs, { dir = dir, dlls = dlls })
    end
  end

  if #jobs == 0 then
    notify("No DLLs without PDB symbols found in Debug output")
    return
  end

  local cache_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "dotnet-symbol")
  local remaining = #jobs
  local downloaded = 0
  local unavailable = 0
  local failed = {}

  notify(string.format("Downloading symbols for %d output director%s...", #jobs, #jobs == 1 and "y" or "ies"))

  for _, job in ipairs(jobs) do
    local cmd = {
      "dotnet-symbol",
      "--symbols",
      "--microsoft-symbol-server",
      "--server-path",
      "https://symbols.nuget.org/download/symbols",
      "--cache-directory",
      cache_dir,
      "--output",
      job.dir,
    }
    vim.list_extend(cmd, job.dlls)

    vim.system(cmd, { text = true }, vim.schedule_wrap(function(result)
      local output = (result.stdout or "") .. "\n" .. (result.stderr or "")
      local job_downloaded = 0
      local job_unavailable = 0
      for _, line in ipairs(vim.split(output, "\n", { plain = true })) do
        if line:match("^Writing:") then
          job_downloaded = job_downloaded + 1
        elseif line:match("^ERROR:") then
          job_unavailable = job_unavailable + 1
        end
      end
      downloaded = downloaded + job_downloaded
      unavailable = unavailable + job_unavailable

      if result.code ~= 0 and job_downloaded == 0 then
        table.insert(failed, job.dir)
      end

      remaining = remaining - 1
      if remaining == 0 then
        local parts = {}
        if downloaded > 0 then
          table.insert(parts, string.format("downloaded %d PDB", downloaded))
        end
        if unavailable > 0 then
          table.insert(parts, string.format("%d not found on symbol servers", unavailable))
        end
        if #failed > 0 then
          table.insert(parts, string.format("%d run(s) failed", #failed))
        end
        if #parts == 0 then
          table.insert(parts, "no new symbols downloaded")
        end

        local level = vim.log.levels.INFO
        if #failed > 0 or downloaded == 0 then
          level = vim.log.levels.WARN
        end
        notify(table.concat(parts, ", "), level)
      end
    end))
  end
end

vim.api.nvim_create_user_command("DotnetSymbols", function()
  M.download()
end, { desc = "Download .NET debug symbols for current project" })

return M
