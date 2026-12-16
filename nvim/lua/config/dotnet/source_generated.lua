-- Browse C# source generated files through the Roslyn workspace API without building the project

local M = {}

local helper_path = vim.fn.stdpath("config") .. "/tools/roslyn-source-gen.cs"

local function find_target(explicit)
  if explicit and explicit ~= "" then
    return vim.fn.fnamemodify(explicit, ":p")
  end

  local bufname = vim.api.nvim_buf_get_name(0)
  if bufname ~= "" and bufname:match("%.csproj$") then
    return bufname
  end

  local start = bufname ~= "" and vim.fs.dirname(bufname) or vim.fn.getcwd()
  local csproj = vim.fs.find(function(name)
    return name:match("%.csproj$") ~= nil
  end, { path = start, upward = true, type = "file", limit = 1 })[1]
  if csproj then
    return csproj
  end

  return vim
    .fs.find(function(name)
      return name:match("%.sln$") ~= nil or name:match("%.slnx$") ~= nil
    end, { path = start, upward = true, type = "file", limit = 1 })[1]
end

local function find_buffer(name)
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_buf_get_name(buf) == name then
      return buf
    end
  end
  return nil
end

local function document_name(item)
  return string.format("source-generated://%s/%s/%s", item.project, item.generator, item.hintName)
end

local function open_document(item, command)
  local name = document_name(item)
  local buf = find_buffer(name)
  if not buf then
    buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(buf, name)
  end

  vim.bo[buf].modifiable = true
  local lines = vim.split(item.source or "", "\n", { plain = true })
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].filetype = "cs"
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].buflisted = true
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false
  vim.bo[buf].readonly = true

  if command == "tab" then
    vim.cmd("tab split")
  elseif command == "vsplit" then
    vim.cmd("vsplit")
  elseif command == "split" then
    vim.cmd("split")
  end

  vim.api.nvim_set_current_buf(buf)
  local short = item.hintName:match("([^/]+)$") or item.hintName
  vim.wo.winbar = "󰑕 " .. short .. "  [source generated]"
end

local group = vim.api.nvim_create_augroup("source_generated_buffers", { clear = true })

vim.api.nvim_create_autocmd("BufWinEnter", {
  group = group,
  pattern = "source-generated://*",
  callback = function(args)
    local short = args.file:match("([^/]+)$") or args.file
    vim.wo.winbar = "󰑕 " .. short .. "  [source generated]"
  end,
})

local function show_documents(target, data)
  local documents = data.documents or {}
  if #documents == 0 then
    local message = "No source generated files found for " .. vim.fn.fnamemodify(target, ":t")
    local warnings = data.warnings or {}
    if #warnings > 0 then
      message = message .. "\n" .. warnings[1]
    end
    vim.notify(message, vim.log.levels.WARN)
    return
  end

  local show_project = target:match("%.slnx?$") ~= nil
  local items = {}
  for _, doc in ipairs(documents) do
    local label = doc.generator .. "  " .. doc.hintName
    if show_project then
      label = doc.project .. "  " .. label
    end
    items[#items + 1] = {
      text = label,
      project = doc.project,
      generator = doc.generator,
      hintName = doc.hintName,
      source = doc.text,
      preview = { text = doc.text, ft = "cs" },
      preview_title = doc.hintName,
    }
  end

  require("snacks").picker.pick({
    title = "Source Generated · " .. vim.fn.fnamemodify(target, ":t"),
    items = items,
    format = "text",
    preview = "preview",
    confirm = function(picker, item, action)
      picker:close()
      if item then
        open_document(item, action and action.cmd)
      end
    end,
  })
end

local function run_for_target(target)
  vim.notify("Loading source generated files for " .. vim.fn.fnamemodify(target, ":t") .. "...", vim.log.levels.INFO)
  vim.system({
    helper_path,
    target,
  }, {
    cwd = vim.fs.dirname(helper_path),
    text = true,
    timeout = 180000,
    env = {
      DOTNET_EnableDiagnostics = "0",
      DOTNET_NOLOGO = "1",
      DOTNET_CLI_TELEMETRY_OPTOUT = "1",
    },
  }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        local output = vim.trim((result.stderr or "") .. "\n" .. (result.stdout or ""))
        vim.notify("Failed to load source generated files:\n" .. output, vim.log.levels.ERROR)
        return
      end

      local ok, data = pcall(vim.json.decode, result.stdout or "")
      if not ok or type(data) ~= "table" then
        vim.notify("Invalid response from Roslyn source generator helper", vim.log.levels.ERROR)
        return
      end

      show_documents(target, data)
    end)
  end)
end

function M.pick(target)
  target = find_target(target)
  if not target then
    vim.notify("No .csproj, .sln or .slnx found for the current buffer", vim.log.levels.WARN)
    return
  end
  run_for_target(target)
end

vim.api.nvim_create_user_command("SourceGenerated", function(opts)
  M.pick(opts.args ~= "" and opts.args or nil)
end, { nargs = "?", complete = "file", desc = "Browse source generated C# files" })

return M
