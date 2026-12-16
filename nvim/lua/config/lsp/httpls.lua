-- Install mateusabelli/http-language-server from GitHub into a Python virtualenv.

local M = {}

local uv = vim.uv or vim.loop
local is_windows = vim.fn.has("win32") == 1

local function can_run(name)
  if vim.fn.executable(name) == 1 then
    return true
  end
  if is_windows then
    for _, ext in ipairs({ ".exe", ".cmd", ".bat", ".ps1" }) do
      if vim.fn.executable(name .. ext) == 1 then
        return true
      end
    end
  end
  return false
end

local function find_python()
  local candidates = is_windows and { "python", "python3", "py" } or { "python3", "python" }
  for _, cmd in ipairs(candidates) do
    if can_run(cmd) then
      return cmd
    end
  end
  return nil
end

local function venv_python_path(venv_dir)
  if is_windows then
    return vim.fs.joinpath(venv_dir, "Scripts", "python.exe")
  end
  return vim.fs.joinpath(venv_dir, "bin", "python")
end

local function shell_quote(value)
  return "'" .. value:gsub("'", "'\\''") .. "'"
end

local function write_wrapper(install_dir, venv_python)
  local bin_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "bin")
  vim.fn.mkdir(bin_dir, "p")

  if is_windows then
    local function win_escape(value)
      return value:gsub("%%", "%%%%")
    end
    local path = vim.fs.joinpath(bin_dir, "http-language-server.cmd")
    vim.fn.writefile({
      "@echo off",
      ('set "PYTHONPATH=%s;%%PYTHONPATH%%"'):format(win_escape(install_dir)),
      ('"%s" -m server --silent %%*'):format(win_escape(venv_python)),
    }, path)
    return path
  end

  local path = vim.fs.joinpath(bin_dir, "http-language-server")
  vim.fn.writefile({
    "#!/bin/sh",
    ("export PYTHONPATH=%s${PYTHONPATH:+:$PYTHONPATH}"):format(shell_quote(install_dir)),
    ("exec %s -m server --silent \"$@\""):format(shell_quote(venv_python)),
  }, path)
  uv.fs_chmod(path, 493)
  return path
end

function M.install(callback)
  callback = callback or function() end

  local python = find_python()
  if not python then
    callback(false, "Python is not installed")
    return
  end

  local install_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "lsp", "http-language-server")
  local tmp_dir = install_dir .. "-tmp"
  local venv_dir = vim.fs.joinpath(install_dir, "venv")
  local download_url = "https://github.com/mateusabelli/http-language-server/archive/refs/heads/main.zip"
  local download_script = [[
import io, os, shutil, sys, urllib.request, zipfile
url, dest, tmp = sys.argv[1], sys.argv[2], sys.argv[3]
for path in (tmp, dest):
    if os.path.exists(path):
        shutil.rmtree(path)
os.makedirs(tmp, exist_ok=True)
with urllib.request.urlopen(url, timeout=120) as response:
    data = response.read()
with zipfile.ZipFile(io.BytesIO(data)) as archive:
    archive.extractall(tmp)
entries = [os.path.join(tmp, name) for name in os.listdir(tmp)]
src = entries[0] if len(entries) == 1 and os.path.isdir(entries[0]) else tmp
if not os.path.isfile(os.path.join(src, "server", "requirements.txt")):
    raise SystemExit("server/requirements.txt not found in archive")
if src != tmp:
    os.replace(src, dest)
    shutil.rmtree(tmp, ignore_errors=True)
else:
    os.replace(tmp, dest)
]]

  local function fail(step, result)
    local output = vim.trim((result and result.stderr or "") .. "\n" .. (result and result.stdout or ""))
    callback(false, ("%s failed:\n%s"):format(step, output))
  end

  local function done(ok, err)
    vim.schedule(function()
      callback(ok, err)
    end)
  end

  vim.notify("Downloading http-language-server from GitHub...", vim.log.levels.INFO)
  vim.system({ python, "-c", download_script, download_url, install_dir, tmp_dir }, { text = true, timeout = 120000 }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        fail("Downloading/extracting http-language-server", result)
        return
      end
      vim.notify("Creating Python virtual environment for http-language-server...", vim.log.levels.INFO)
      vim.system({ python, "-m", "venv", venv_dir }, { cwd = install_dir, text = true, timeout = 120000 }, function(venv_result)
        vim.schedule(function()
          if venv_result.code ~= 0 then
            fail("Creating Python virtual environment", venv_result)
            return
          end
          local venv_python = venv_python_path(venv_dir)
          vim.notify("Installing http-language-server dependencies...", vim.log.levels.INFO)
          vim.system({
            venv_python,
            "-m",
            "pip",
            "install",
            "--disable-pip-version-check",
            "--no-input",
            "pygls>=1.3.1,<2",
          }, { cwd = install_dir, text = true, timeout = 180000 }, function(pip_result)
            vim.schedule(function()
              if pip_result.code ~= 0 then
                fail("Installing http-language-server dependencies", pip_result)
                return
              end
              local ok, err = pcall(write_wrapper, install_dir, venv_python)
              if not ok then
                done(false, "Failed to create http-language-server launcher: " .. tostring(err))
                return
              end
              done(true)
            end)
          end)
        end)
      end)
    end)
  end)
end

return M
