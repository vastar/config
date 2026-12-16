-- Detect missing LSP servers, confirm with the user and install them through Mason.

local M = {}

local uv = vim.uv or vim.loop
local is_windows = vim.fn.has("win32") == 1

local prompt_choices = {
  "Install",
  "Skip",
  "Don't ask again",
}

local state_dir = vim.fn.stdpath("state")
local ignored_path = vim.fs.joinpath(state_dir, "lsp-ignored.json")

local prompted = {}
local ignored = {}
local pending = {}
local enabled = {}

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

local function powershell_installed()
  return can_run("pwsh") or (is_windows and can_run("powershell"))
end

local dependencies = {
  node = {
    label = "Node.js (node, npm)",
    check = function() return can_run("node") and can_run("npm") end,
  },
  python = {
    label = "Python (python3/python)",
    check = function()
      return can_run("python3") or can_run("python") or (is_windows and can_run("py"))
    end,
  },
  go = {
    label = "Go (go)",
    check = function() return can_run("go") end,
  },
  rust = {
    label = "Rust (rustc, cargo)",
    check = function() return can_run("rustc") and can_run("cargo") end,
  },
  java = {
    label = "Java (java)",
    check = function() return can_run("java") end,
  },
  dotnet = {
    label = ".NET SDK (dotnet)",
    check = function() return can_run("dotnet") end,
  },
  pwsh = {
    label = "PowerShell (pwsh)",
    check = function() return powershell_installed() end,
  },
}

M.dependencies = dependencies

local servers = {
  bashls = { cmd = "bash-language-server", package = "bash-language-server", requires = { "node" } },
  clangd = { cmd = "clangd", package = "clangd" },
  cmake = { cmd = "cmake-language-server", package = "cmake-language-server", requires = { "python" } },
  cssls = { cmd = "vscode-css-language-server", package = "css-lsp", requires = { "node" } },
  docker_language_server = { cmd = "docker-language-server", package = "docker-language-server" },
  eslint = { cmd = "vscode-eslint-language-server", package = "eslint-lsp", requires = { "node" } },
  fish_lsp = { cmd = "fish-lsp", package = "fish-lsp", requires = { "node" } },
  gopls = { cmd = "gopls", package = "gopls", requires = { "go" } },
  html = { cmd = "vscode-html-language-server", package = "html-lsp", requires = { "node" } },
  httpls = {
    cmd = "http-language-server",
    custom_install = "http_language_server",
    requires = { "python" },
    source = "https://github.com/mateusabelli/http-language-server",
  },
  jsonls = { cmd = "vscode-json-language-server", package = "json-lsp", requires = { "node" } },
  lemminx = { cmd = "lemminx", package = "lemminx" },
  lua_ls = { cmd = "lua-language-server", package = "lua-language-server" },
  marksman = { cmd = "marksman", package = "marksman" },
  nushell = { cmd = "nu" },
  postgres_lsp = { cmd = "postgres-language-server", package = "postgres-language-server" },
  powershell_es = {
    cmd = "pwsh",
    package = "powershell-editor-services",
    requires = { "pwsh" },
  },
  pyright = { cmd = "pyright-langserver", package = "pyright", requires = { "node" } },
  rust_analyzer = { cmd = "rust-analyzer", package = "rust-analyzer", requires = { "rust" } },
  systemd_lsp = { cmd = "systemd-lsp", package = "systemd-lsp" },
  tombi = { cmd = "tombi", package = "tombi" },
  yamlls = { cmd = "yaml-language-server", package = "yaml-language-server", requires = { "node" } },
}

M.servers = servers

local function mason_package_path(package_name)
  return vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", package_name)
end

local function mason_package_installed(package_name)
  local stat = uv.fs_stat(mason_package_path(package_name))
  return stat ~= nil and stat.type == "directory"
end

local function powershell_module_installed()
  if mason_package_installed("powershell-editor-services") then
    return true
  end
  local module_path = vim.env.PSModulePath
  if not module_path or module_path == "" then
    return false
  end
  local separator = is_windows and ";" or ":"
  for root in module_path:gmatch("[^" .. separator .. "]+") do
    local matches = vim.fn.globpath(root, "PowerShellEditorServices*/Start-EditorServices.ps1", false, true)
    if #matches == 0 then
      matches = vim.fn.globpath(root, "PowerShellEditorServices/*/Start-EditorServices.ps1", false, true)
    end
    if #matches > 0 then
      return true
    end
  end
  return false
end

local function is_installed(name)
  local server = servers[name]
  if not server then
    return false
  end
  if name == "powershell_es" then
    return powershell_installed() and powershell_module_installed()
  end
  return can_run(server.cmd)
end

local function load_ignored()
  local ok, lines = pcall(vim.fn.readfile, ignored_path)
  if not ok or type(lines) ~= "table" then
    return
  end
  local content = table.concat(lines, "\n")
  if content == "" then
    return
  end
  local decoded_ok, decoded = pcall(vim.json.decode, content)
  if decoded_ok and type(decoded) == "table" then
    for _, name in ipairs(decoded) do
      if type(name) == "string" then
        ignored[name] = true
      end
    end
  end
end

local function save_ignored()
  pcall(vim.fn.mkdir, state_dir, "p")
  local names = vim.tbl_keys(ignored)
  table.sort(names)
  pcall(vim.fn.writefile, { vim.json.encode(names) }, ignored_path)
end

local function configure_server(name)
  if name ~= "powershell_es" then
    return
  end
  local config = {}
  if not can_run("pwsh") and is_windows and can_run("powershell") then
    config.shell = "powershell"
  end
  local package_path = mason_package_path("powershell-editor-services")
  local scripts = vim.fn.globpath(package_path, "**/Start-EditorServices.ps1", false, true)
  if #scripts > 0 then
    config.bundle_path = vim.fs.dirname(vim.fs.dirname(scripts[1]))
  end
  if next(config) then
    vim.lsp.config("powershell_es", config)
  end
end

local function enable_server(name)
  if enabled[name] then
    return
  end
  pending[name] = nil
  configure_server(name)
  vim.lsp.enable(name)
  enabled[name] = true
  ignored[name] = nil
end

local function missing_dependencies(names)
  local missing = {}
  for _, name in ipairs(names) do
    local server = servers[name]
    for _, dep in ipairs(server and server.requires or {}) do
      local info = dependencies[dep]
      if info and not info.check() then
        missing[dep] = missing[dep] or { label = info.label, servers = {} }
        table.insert(missing[dep].servers, name)
      end
    end
  end
  return missing
end

local function report_missing_dependencies(missing)
  local keys = vim.tbl_keys(missing)
  table.sort(keys)
  local lines = {
    "Failed to install LSP: missing dependencies:",
  }
  for _, key in ipairs(keys) do
    local item = missing[key]
    table.insert(lines, ("  - %s (required for: %s)"):format(item.label, table.concat(item.servers, ", ")))
  end
  table.insert(lines, "Install them and try again.")
  vim.notify(table.concat(lines, "\n"), vim.log.levels.ERROR)
end

local function install_names(names, callback)
  callback = callback or function() end

  local installable = {}
  local custom = {}
  local manual = {}
  for _, name in ipairs(names) do
    local server = servers[name]
    if not server then
      -- Unknown server: leave it to native vim.lsp.enable.
      enable_server(name)
    elseif server.custom_install then
      table.insert(custom, name)
    elseif not server.package then
      table.insert(manual, name)
    else
      table.insert(installable, name)
    end
  end

  if #manual > 0 then
    vim.notify(
      "These LSP servers are not available in Mason; install them manually: " .. table.concat(manual, ", "),
      vim.log.levels.WARN
    )
  end

  if #installable == 0 and #custom == 0 then
    callback(true)
    return
  end

  local missing = missing_dependencies(vim.list_extend(vim.list_extend({}, installable), custom))
  if next(missing) then
    report_missing_dependencies(missing)
    callback(false)
    return
  end

  local remaining = #custom
  local package_names = {}
  local package_to_servers = {}
  for _, name in ipairs(installable) do
    local package = servers[name].package
    if not package_names[package] then
      package_names[package] = true
      package_to_servers[package] = {}
      remaining = remaining + 1
    end
    table.insert(package_to_servers[package], name)
  end
  local packages = vim.tbl_keys(package_names)
  table.sort(packages)
  local failed = {}
  local finished = false

  local function finish_job(job_name, server_names, success, err)
    if success then
      for _, name in ipairs(server_names) do
        enable_server(name)
        vim.notify("LSP installed and enabled: " .. name, vim.log.levels.INFO)
      end
    else
      failed[job_name] = err
    end
    remaining = remaining - 1
    if remaining > 0 or finished then
      return
    end
    finished = true
    if next(failed) then
      local messages = {}
      for name, fail_err in pairs(failed) do
        table.insert(messages, ("  - %s: %s"):format(name, type(fail_err) == "string" and fail_err or vim.inspect(fail_err)))
      end
      vim.notify("Failed to install LSP servers:\n" .. table.concat(messages, "\n"), vim.log.levels.ERROR)
      callback(false)
    else
      save_ignored()
      callback(true)
    end
  end

  for _, name in ipairs(custom) do
    local install = servers[name].custom_install
    local function custom_done(success, err)
      finish_job(name, { name }, success, err)
    end
    if install == "http_language_server" then
      require("config.lsp.httpls").install(custom_done)
    else
      vim.schedule(function()
        custom_done(false, "Unknown custom installer: " .. tostring(install))
      end)
    end
  end

  if #packages == 0 then
    return
  end

  local ok_registry, registry = pcall(require, "mason-registry")
  if not ok_registry then
    vim.notify("Mason registry is unavailable: " .. tostring(registry), vim.log.levels.ERROR)
    for _, package_name in ipairs(packages) do
      finish_job(package_name, package_to_servers[package_name], false, registry)
    end
    return
  end

  local function install_packages()
    for _, package_name in ipairs(packages) do
      local ok_package, package = pcall(registry.get_package, package_name)
      if not ok_package then
        vim.schedule(function()
          finish_job(package_name, package_to_servers[package_name], false, package)
        end)
      elseif package:is_installed() then
        vim.schedule(function()
          finish_job(package_name, package_to_servers[package_name], true)
        end)
      else
        vim.notify("Installing Mason LSP package: " .. package_name, vim.log.levels.INFO)
        local ok_install, install_err = pcall(function()
          return package:install({}, function(success, result)
            vim.schedule(function()
              finish_job(package_name, package_to_servers[package_name], success, result)
            end)
          end)
        end)
        if not ok_install then
          vim.schedule(function()
            finish_job(package_name, package_to_servers[package_name], false, install_err)
          end)
        end
      end
    end
  end

  -- Mason's package registry is downloaded lazily; make sure it is available before get_package().
  registry.refresh(function(success, result)
    vim.schedule(function()
      if not success then
        local err = "Failed to refresh Mason registry: " .. (type(result) == "string" and result or vim.inspect(result))
        vim.notify(err, vim.log.levels.ERROR)
        for _, package_name in ipairs(packages) do
          finish_job(package_name, package_to_servers[package_name], false, err)
        end
        return
      end
      install_packages()
    end)
  end)
end

local function prompt_for(names)
  local index = 1

  local function ask_next()
    if index > #names then
      return
    end
    local name = names[index]
    index = index + 1
    local server = servers[name]
    local description = server
      and (server.package and ("Mason: " .. server.package) or server.source or server.cmd)
      or "unknown"
    vim.ui.select(prompt_choices, {
      prompt = ("Install LSP %s (%s)?"):format(name, description),
    }, function(choice)
      prompted[name] = true
      if choice == "Install" then
        install_names({ name }, function()
          ask_next()
        end)
      elseif choice == "Don't ask again" then
        ignored[name] = true
        save_ignored()
        ask_next()
      else
        ask_next()
      end
    end)
  end

  ask_next()
end

local function server_filetypes(name)
  local ok, config = pcall(function()
    return vim.lsp.config[name]
  end)
  if ok and config and type(config.filetypes) == "table" then
    return config.filetypes
  end
  return {}
end

local function check_missing_for_filetype(filetype, buf)
  if filetype == "" then
    return
  end
  local to_prompt = {}
  local manual = {}
  for name in pairs(pending) do
    if not ignored[name] and not prompted[name] then
      if vim.tbl_contains(server_filetypes(name), filetype) then
        if is_installed(name) then
          enable_server(name)
        elseif servers[name] and (servers[name].package or servers[name].custom_install) then
          table.insert(to_prompt, name)
        else
          prompted[name] = true
          table.insert(manual, name)
        end
      end
    end
  end
  table.sort(to_prompt)
  table.sort(manual)
  if #manual > 0 then
    vim.notify(
      "This file requires an LSP server not available in Mason: " .. table.concat(manual, ", ") .. ". Install it manually.",
      vim.log.levels.WARN
    )
  end
  if #to_prompt > 0 then
    prompt_for(to_prompt)
  end
  _ = buf
end

function M.install(names, callback)
  if type(names) == "string" then
    names = { names }
  end
  install_names(names, callback)
end

function M.missing_servers()
  local missing = {}
  for name in pairs(pending) do
    if not is_installed(name) then
      table.insert(missing, name)
    end
  end
  table.sort(missing)
  return missing
end

function M.install_missing()
  local missing = M.missing_servers()
  if #missing == 0 then
    vim.notify("All LSP servers are already installed.", vim.log.levels.INFO)
    return
  end
  prompt_for(missing)
end

function M.setup()
  load_ignored()
  vim.api.nvim_create_user_command("LspInstallMissing", function()
    M.install_missing()
  end, { desc = "Install missing LSP servers via Mason" })
  vim.api.nvim_create_autocmd("FileType", {
    group = vim.api.nvim_create_augroup("lsp_installer", { clear = true }),
    callback = function(args)
      if vim.bo[args.buf].buftype ~= "" and vim.bo[args.buf].buftype ~= "help" then
        return
      end
      check_missing_for_filetype(vim.bo[args.buf].filetype, args.buf)
    end,
  })
end

function M.enable(name)
  local server = servers[name]
  if not server or is_installed(name) then
    enable_server(name)
    return
  end
  pending[name] = true
end

return M
