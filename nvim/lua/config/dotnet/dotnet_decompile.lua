-- Replace Roslyn metadata-as-source stubs with real decompiled implementation code

local M = {}

local uv = vim.uv

local function strip_cr(line)
  return (line or ""):gsub("\r$", "")
end

local function parse_metadata_file(path)
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok or type(lines) ~= "table" then
    return nil
  end

  local ref_path
  for i = 1, math.min(#lines, 10) do
    local line = strip_cr(lines[i])
    local found = line:match("^//%s*(.-%.dll)%s*$")
    if found then
      ref_path = found
      break
    end
  end
  if not ref_path then
    return nil
  end

  local namespace
  for _, line in ipairs(lines) do
    local found = strip_cr(line):match("^%s*namespace%s+([%w_%.]+)")
    if found then
      namespace = found
      break
    end
  end

  local type_name = vim.fn.fnamemodify(path, ":t:r")
  local full_name = namespace and (namespace .. "." .. type_name) or type_name

  return {
    lines = lines,
    ref_path = ref_path,
    type_name = full_name,
  }
end

local function find_runtime_dir(shared_root, version)
  local exact = shared_root .. "/" .. version
  if uv.fs_stat(exact) then
    return exact
  end

  local maj, min = version:match("^(%d+)%.(%d+)")
  local best
  local ok, iter = pcall(vim.fs.dir, shared_root)
  if not ok then
    return nil
  end
  for name, typ in iter do
    if typ == "directory" then
      local nmaj, nmin = name:match("^(%d+)%.(%d+)")
      if maj and nmaj == maj and min == nmin then
        return shared_root .. "/" .. name
      end
      best = best or name
    end
  end
  return best and (shared_root .. "/" .. best) or nil
end

local function runtime_candidates(ref_path)
  local dotnet_root, framework, version, assembly =
    ref_path:match("^(.-)/packs/([^/]+)/([^/]+)/ref/[^/]+/([^/]+%.dll)$")
  if not dotnet_root then
    return nil, nil
  end

  local shared_framework = framework:gsub("%.Ref$", "")
  local shared_root = dotnet_root .. "/shared/" .. shared_framework
  local runtime_dir = find_runtime_dir(shared_root, version)
  if not runtime_dir then
    return nil, nil
  end

  local candidates = {}
  local primary = runtime_dir .. "/" .. assembly
  if uv.fs_stat(primary) then
    table.insert(candidates, primary)
  end
  local corelib = runtime_dir .. "/System.Private.CoreLib.dll"
  if uv.fs_stat(corelib) and corelib ~= primary then
    table.insert(candidates, corelib)
  end
  return candidates, runtime_dir
end

local function apply_decompiled_source(buf, text, source)
  local lines = vim.split(text:gsub("\r\n", "\n"):gsub("\n+$", ""), "\n", { plain = true })
  table.insert(lines, 1, "")
  table.insert(lines, 1, "// Decompiled from " .. source)

  vim.schedule(function()
    if not vim.api.nvim_buf_is_valid(buf) then
      return
    end
    vim.bo[buf].readonly = false
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.bo[buf].readonly = true
    vim.bo[buf].filetype = "cs"
    vim.diagnostic.enable(false, { bufnr = buf })
  end)
end

local function load_metadata_buffer(buf, lines)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].readonly = true
  vim.bo[buf].swapfile = false
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].filetype = "cs"
  vim.diagnostic.enable(false, { bufnr = buf })
end

local function result_locations(results)
  local locations = {}
  for _, response in pairs(results or {}) do
    if not response.err then
      local result = response.result
      if type(result) == "table" then
        if result.uri then
          table.insert(locations, result)
        elseif result[1] then
          for _, loc in ipairs(result) do
            if loc.uri then
              table.insert(locations, loc)
            end
          end
        end
      end
    end
  end
  return locations
end

local function read_source_lines(path)
  local bufnr = vim.fn.bufnr(path)
  if bufnr ~= -1 and vim.api.nvim_buf_is_loaded(bufnr) then
    return vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  end
  local ok, lines = pcall(vim.fn.readfile, path)
  if ok and type(lines) == "table" then
    return lines
  end
end

local function strip_code(line)
  line = line:gsub("//.*", "")
  line = line:gsub('"[^"]*"', '""')
  line = line:gsub("'[^']*'", "''")
  return line
end

local function find_enclosing_type(path, line_no)
  local lines = read_source_lines(path)
  if not lines or #lines == 0 then
    return nil
  end
  line_no = math.max(1, math.min(line_no or 1, #lines))

  local namespace
  local depth = 0
  local stack = {}

  for i = 1, line_no do
    local raw = strip_cr(lines[i])
    local code = strip_code(raw)

    local ns = code:match("^%s*namespace%s+([%w_%.]+)")
    if ns then
      namespace = ns
    end

    local type_name = code:match("%f[%a]class%s+([%a_][%w_]*)")
      or code:match("%f[%a]struct%s+([%a_][%w_]*)")
      or code:match("%f[%a]interface%s+([%a_][%w_]*)")
      or code:match("%f[%a]enum%s+([%a_][%w_]*)")
      or code:match("%f[%a]record%s+([%a_][%w_]*)")

    if type_name then
      table.insert(stack, { name = type_name, base = depth, opened = false })
    end

    local opens, closes = 0, 0
    for ch in code:gmatch("[{}]") do
      if ch == "{" then
        opens = opens + 1
      else
        closes = closes + 1
      end
    end
    depth = depth + opens - closes

    for _, entry in ipairs(stack) do
      if depth > entry.base then
        entry.opened = true
      end
    end
    while #stack > 0 do
      local top = stack[#stack]
      if top.opened and depth <= top.base then
        table.remove(stack)
      else
        break
      end
    end
  end

  if #stack == 0 then
    return nil
  end

  local names = {}
  for _, entry in ipairs(stack) do
    table.insert(names, entry.name)
  end
  local full_name = table.concat(names, ".")
  if namespace and namespace ~= "" then
    full_name = namespace .. "." .. full_name
  end
  return full_name
end

local function find_project_file(path)
  local dir = vim.fs.dirname(path)
  if not dir then
    return nil
  end
  return vim.fs.find(function(name)
    return name:match("%.csproj$") ~= nil
  end, { path = dir, upward = true, type = "file", limit = 1 })[1]
end

local function project_assembly_info(csproj)
  local ok, lines = pcall(vim.fn.readfile, csproj)
  if not ok or type(lines) ~= "table" then
    return nil, nil
  end
  local text = table.concat(lines, "\n")
  local assembly = text:match("<AssemblyName>%s*([^<%s]+)%s*</AssemblyName>")
    or vim.fn.fnamemodify(csproj, ":t:r")
  local tfm = text:match("<TargetFramework>%s*([^<%s]+)%s*</TargetFramework>")
  if not tfm then
    local tfms = text:match("<TargetFrameworks>%s*([^<]+)%s*</TargetFrameworks>")
    if tfms then
      tfm = vim.trim(tfms:match("([^;]+)"))
    end
  end
  return assembly, tfm
end

local function find_project_dll(csproj, assembly, tfm)
  local bin_dir = vim.fs.joinpath(vim.fs.dirname(csproj), "bin")
  if uv.fs_stat(bin_dir) == nil then
    return nil
  end

  local dll_name = assembly .. ".dll"
  local matches = vim.fs.find(function(name)
    return name == dll_name
  end, { path = bin_dir, type = "file", limit = 50 })

  local best, best_score
  for _, path in ipairs(matches) do
    local stat = uv.fs_stat(path)
    local score = (stat and stat.mtime and stat.mtime.sec or 0)
    if tfm and path:find("/" .. tfm .. "/", 1, true) then
      score = score + 10000000000
    end
    if path:find("/Debug/", 1, true) then
      score = score + 1000000
    end
    if not best or score > best_score then
      best, best_score = path, score
    end
  end
  return best
end

local function ilspy_args(mode)
  if mode == "il" then
    return { "--ilcode" }
  end
  return { "-lv", "CSharp1" }
end

local function open_code_buffer(text, type_name, assembly, word, mode)
  local is_il = mode == "il"
  local cache_key = is_il and "dotnet-il" or "dotnet-decompiled"
  local ext = is_il and ".il" or ".cs"
  local filetype = is_il and "il" or "cs"
  local header = is_il and "// IL from " or "// Decompiled C# (minimal syntax) from "

  local version = vim.fn.fnamemodify(assembly, ":h:t")
  local cache_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), cache_key, version)
  vim.fn.mkdir(cache_dir, "p")
  local safe_name = type_name:gsub("[^%w%._-]", "_")
  local out_path = vim.fs.joinpath(cache_dir, safe_name .. ext)
  local lines = vim.split(text:gsub("\r\n", "\n"):gsub("\n+$", ""), "\n", { plain = true })
  table.insert(lines, 1, "")
  table.insert(lines, 1, header .. assembly)
  vim.fn.writefile(lines, out_path)

  vim.cmd("vsplit")
  vim.cmd("silent edit! " .. vim.fn.fnameescape(out_path))
  local buf = vim.api.nvim_get_current_buf()
  vim.bo.filetype = filetype
  vim.bo.modifiable = false
  vim.bo.readonly = true
  vim.diagnostic.enable(false, { bufnr = buf })
  if word and word ~= "" then
    if vim.fn.search("\\<" .. vim.fn.escape(word, "\\") .. "\\>", "w") == 0 then
      vim.cmd("normal! gg")
    end
  else
    vim.cmd("normal! gg")
  end
end

local function open_from_metadata(mode, path, word)
  local parsed = parse_metadata_file(path)
  if not parsed then
    return false
  end
  local candidates, runtime_dir = runtime_candidates(parsed.ref_path)
  local ilspy = vim.fn.exepath("ilspycmd")
  if ilspy == "" or not candidates or #candidates == 0 then
    return false
  end

  local function try_candidate(idx)
    local assembly = candidates[idx]
    if not assembly then
      vim.notify("Could not decompile " .. parsed.type_name, vim.log.levels.WARN)
      return
    end
    local cmd = { ilspy, "--disable-updatecheck" }
    vim.list_extend(cmd, ilspy_args(mode))
    vim.list_extend(cmd, { "-t", parsed.type_name, "-r", runtime_dir, assembly })
    vim.system(cmd, { text = true }, function(obj)
      if obj.code == 0 and obj.stdout and obj.stdout ~= "" then
        vim.schedule(function()
          open_code_buffer(obj.stdout, parsed.type_name, assembly, word, mode)
        end)
      else
        vim.schedule(function()
          try_candidate(idx + 1)
        end)
      end
    end)
  end

  try_candidate(1)
  return true
end

local function open_from_source(mode, path, line, word)
  local type_name = find_enclosing_type(path, line)
  if not type_name then
    vim.notify("Could not determine the enclosing C# type", vim.log.levels.WARN)
    return false
  end

  local csproj = find_project_file(path)
  if not csproj then
    vim.notify("No .csproj found for " .. path, vim.log.levels.WARN)
    return false
  end

  local assembly, tfm = project_assembly_info(csproj)
  if not assembly then
    return false
  end

  local ilspy = vim.fn.exepath("ilspycmd")
  if ilspy == "" then
    vim.notify("ilspycmd is required", vim.log.levels.WARN)
    return false
  end

  local function run(dll_path)
    local cmd = { ilspy, "--disable-updatecheck" }
    vim.list_extend(cmd, ilspy_args(mode))
    vim.list_extend(cmd, { "-t", type_name, dll_path })
    vim.system(cmd, { text = true }, function(obj)
      if obj.code == 0 and obj.stdout and obj.stdout ~= "" then
        vim.schedule(function()
          open_code_buffer(obj.stdout, type_name, dll_path, word, mode)
        end)
      else
        vim.schedule(function()
          vim.notify("Could not decompile " .. type_name, vim.log.levels.WARN)
        end)
      end
    end)
  end

  local dll = find_project_dll(csproj, assembly, tfm)
  if dll then
    run(dll)
    return true
  end

  vim.notify("Building project...", vim.log.levels.INFO)
  vim.system({ "dotnet", "build", csproj, "--nologo", "-v", "q" }, { text = true }, function(obj)
    if obj.code ~= 0 then
      vim.schedule(function()
        vim.notify("Failed to build project", vim.log.levels.ERROR)
      end)
      return
    end
    vim.schedule(function()
      local built = find_project_dll(csproj, assembly, tfm)
      if built then
        run(built)
      else
        vim.notify("Could not find built assembly for " .. type_name, vim.log.levels.WARN)
      end
    end)
  end)
  return true
end

local function parse_frame_name(frame_name)
  if type(frame_name) ~= "string" then
    return nil, nil
  end
  local head = vim.trim(frame_name:match("^([^%(]+)") or frame_name)
  local method = head:match("([^%.]+)$")
  local type_name = head:match("^(.+)%.[^%.]+$")
  if type_name then
    type_name = type_name:gsub("%.$", "")
  end
  if not type_name or type_name == "" then
    return nil, method
  end
  return type_name, method
end

--- Decompile a type from an assembly for a DAP stack frame.
---@param frame table dap.StackFrame
---@param assembly string Path to the assembly containing the frame
---@param cb fun(ok: boolean, path?: string, line?: integer)
function M.decompile_frame(frame, assembly, cb)
  local type_name, method = parse_frame_name(frame and frame.name)
  local ilspy = vim.fn.exepath("ilspycmd")
  if not type_name or ilspy == "" or type(assembly) ~= "string" or assembly == "" or not uv.fs_stat(assembly) then
    cb(false)
    return
  end

  local cmd = { ilspy, "--disable-updatecheck", "-lv", "CSharp1" }
  local ref_dir = vim.fs.dirname(assembly)
  if ref_dir and ref_dir ~= "" then
    vim.list_extend(cmd, { "-r", ref_dir })
  end
  vim.list_extend(cmd, { "-t", type_name, assembly })

  vim.system(cmd, { text = true }, function(obj)
    if obj.code ~= 0 or not obj.stdout or obj.stdout == "" then
      vim.schedule(function()
        cb(false)
      end)
      return
    end

    vim.schedule(function()
      local version = vim.fn.fnamemodify(assembly, ":h:t")
      local cache_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "dotnet-decompiled", version)
      vim.fn.mkdir(cache_dir, "p")
      local safe_name = type_name:gsub("[^%w%._-]", "_")
      local out_path = vim.fs.joinpath(cache_dir, safe_name .. ".cs")
      local lines = vim.split(obj.stdout:gsub("\r\n", "\n"):gsub("\n+$", ""), "\n", { plain = true })
      table.insert(lines, 1, "")
      table.insert(lines, 1, "// Decompiled C# (minimal syntax) from " .. assembly)
      vim.fn.writefile(lines, out_path)

      local line_no = 1
      if method and method ~= "" and not method:match("^%.") then
        local needle = vim.pesc(method) .. "%s*%("
        for i, text in ipairs(lines) do
          if text:find("%f[%w_]" .. needle) then
            line_no = i
            break
          end
        end
      end

      cb(true, out_path, line_no)
    end)
  end)
end

local function open_code_navigation(mode)
  local word = vim.fn.expand("<cword>")
  local params = vim.lsp.util.make_position_params(0, "utf-16")
  vim.lsp.buf_request_all(0, "textDocument/definition", params, function(results)
    for _, loc in ipairs(result_locations(results)) do
      local ok, path = pcall(vim.uri_to_fname, loc.uri)
      if ok and type(path) == "string" then
        if path:find("/MetadataAsSource/", 1, true) then
          if open_from_metadata(mode, path, word) then
            return
          end
        elseif path:match("%.cs$") then
          local line = loc.range and loc.range.start and (loc.range.start.line + 1) or 1
          if open_from_source(mode, path, line, word) then
            return
          end
        end
      end
    end
    vim.notify("Decompiled view is only available for C# symbols", vim.log.levels.INFO)
  end)
end

function M.open_il()
  open_code_navigation("il")
end

function M.open_minimal_csharp()
  open_code_navigation("csharp")
end

local ASM_HARNESS_SOURCE = [[
using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;

class Program
{
    static int Main(string[] args)
    {
        if (args.Length < 5) return 2;
        string assemblyPath = args[0];
        string assemblyName = args[1];
        string typeName = args[2];
        string methodName = args[3];
        bool preferPath = args[4] == "1";

        Type type = null;
        if (preferPath && File.Exists(assemblyPath))
        {
            try { type = Assembly.LoadFrom(assemblyPath).GetType(typeName, false); } catch { }
        }
        if (type == null)
        {
            try { type = Type.GetType(typeName, false); } catch { }
        }
        if (type == null)
        {
            try { type = Assembly.Load(assemblyName).GetType(typeName, false); } catch { }
        }
        if (type == null)
        {
            try { type = Assembly.Load("System.Private.CoreLib").GetType(typeName, false); } catch { }
        }
        if (type == null && !preferPath && File.Exists(assemblyPath))
        {
            try { type = Assembly.LoadFrom(assemblyPath).GetType(typeName, false); } catch { }
        }
        if (type == null)
        {
            Console.Error.WriteLine("Type not found: " + typeName);
            return 3;
        }

        var flags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Instance | BindingFlags.DeclaredOnly;
        MethodBase[] methods = type.GetMethods(flags).Where(m => m.Name == methodName).ToArray();
        if (methods.Length == 0)
        {
            methods = type.GetConstructors(flags).Where(m => m.Name == methodName).ToArray();
        }
        if (methods.Length == 0)
        {
            Console.Error.WriteLine("Method not found: " + typeName + "." + methodName);
            return 4;
        }
        foreach (var method in methods)
        {
            try { RuntimeHelpers.PrepareMethod(method.MethodHandle); } catch { }
        }
        return 0;
    }
}
]]

local function semver_compare(a, b)
  local ap, bp = {}, {}
  for n in a:gmatch("%d+") do
    table.insert(ap, tonumber(n))
  end
  for n in b:gmatch("%d+") do
    table.insert(bp, tonumber(n))
  end
  for i = 1, math.max(#ap, #bp) do
    local av, bv = ap[i] or 0, bp[i] or 0
    if av ~= bv then
      return av < bv
    end
  end
  return false
end

local function harness_target_framework()
  local dotnet = vim.fn.exepath("dotnet")
  if dotnet == "" then
    return "net10.0"
  end
  local root = vim.fs.dirname(vim.fn.resolve(dotnet))
  local shared = vim.fs.joinpath(root, "shared", "Microsoft.NETCore.App")
  local versions = {}
  local ok, iter = pcall(vim.fs.dir, shared)
  if ok then
    for name, typ in iter do
      if typ == "directory" then
        table.insert(versions, name)
      end
    end
  end
  table.sort(versions, semver_compare)
  local version = versions[#versions] or "10.0.0"
  local maj, min = version:match("^(%d+)%.(%d+)")
  return "net" .. (maj or "10") .. "." .. (min or "0")
end

local function ensure_asm_harness(cb)
  local tfm = harness_target_framework()
  local dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "dotnet-asm-harness", tfm)
  local out_dir = vim.fs.joinpath(dir, "out")
  local dll = vim.fs.joinpath(out_dir, "AsmHarness.dll")
  if uv.fs_stat(dll) then
    cb(dll)
    return
  end

  vim.fn.mkdir(dir, "p")
  local csproj = vim.fs.joinpath(dir, "AsmHarness.csproj")
  vim.fn.writefile({
    '<Project Sdk="Microsoft.NET.Sdk">',
    "  <PropertyGroup>",
    "    <OutputType>Exe</OutputType>",
    "    <TargetFramework>" .. tfm .. "</TargetFramework>",
    "    <AssemblyName>AsmHarness</AssemblyName>",
    "    <ImplicitUsings>disable</ImplicitUsings>",
    "    <Nullable>disable</Nullable>",
    "  </PropertyGroup>",
    "</Project>",
  }, csproj)
  vim.fn.writefile(vim.split(ASM_HARNESS_SOURCE, "\n", { plain = true }), vim.fs.joinpath(dir, "Program.cs"))

  vim.notify("Building assembly helper...", vim.log.levels.INFO)
  vim.system({
    "dotnet",
    "build",
    csproj,
    "-c",
    "Release",
    "--nologo",
    "-v",
    "q",
    "-o",
    out_dir,
  }, { text = true }, function(obj)
    vim.schedule(function()
      if obj.code == 0 and uv.fs_stat(dll) then
        cb(dll)
      else
        vim.notify("Failed to build assembly helper", vim.log.levels.ERROR)
      end
    end)
  end)
end

local function extract_asm_sections(output, type_name, method_name)
  local sections = {}
  local current
  local needle = type_name .. ":" .. method_name
  for line in ((output or "") .. "\n"):gmatch("(.-)\n") do
    if line:match("^; Assembly listing for method ") then
      if current then
        table.insert(sections, table.concat(current, "\n"))
      end
      if line:find(needle, 1, true) then
        current = { line }
      else
        current = nil
      end
    elseif current then
      table.insert(current, line)
    end
  end
  if current then
    table.insert(sections, table.concat(current, "\n"))
  end
  return table.concat(sections, "\n\n")
end

local function open_asm_buffer(text, type_name, method_name, assembly, word)
  local version = vim.fn.fnamemodify(assembly, ":h:t")
  local cache_dir = vim.fs.joinpath(vim.fn.stdpath("cache"), "dotnet-asm", version)
  vim.fn.mkdir(cache_dir, "p")
  local safe_name = (type_name .. "." .. method_name):gsub("[^%w%._-]", "_")
  local out_path = vim.fs.joinpath(cache_dir, safe_name .. ".asm")
  local lines = vim.split(text:gsub("\r\n", "\n"):gsub("\n+$", ""), "\n", { plain = true })
  table.insert(lines, 1, "")
  table.insert(lines, 1, "// JIT assembly from " .. assembly)
  vim.fn.writefile(lines, out_path)

  vim.cmd("vsplit")
  vim.cmd("silent edit! " .. vim.fn.fnameescape(out_path))
  local buf = vim.api.nvim_get_current_buf()
  vim.bo.filetype = "asm"
  vim.bo.modifiable = false
  vim.bo.readonly = true
  vim.diagnostic.enable(false, { bufnr = buf })
  local target = word and word ~= "" and word or method_name
  if vim.fn.search("\\<" .. vim.fn.escape(target, "\\") .. "\\>", "w") == 0 then
    vim.cmd("normal! gg")
  end
end

local function run_asm_view(ctx)
  ensure_asm_harness(function(harness)
    local env = vim.tbl_extend("force", vim.fn.environ(), {
      DOTNET_JitDisasm = "*",
      DOTNET_TieredCompilation = "0",
      DOTNET_TieredPGO = "0",
      DOTNET_ReadyToRun = "0",
    })
    local cmd = {
      "dotnet",
      harness,
      ctx.assembly_path,
      ctx.assembly_name,
      ctx.type_name,
      ctx.method_name,
      ctx.prefer_path and "1" or "0",
    }
    vim.system(cmd, { text = true, env = env }, function(obj)
      vim.schedule(function()
        if obj.code ~= 0 and obj.stderr and obj.stderr ~= "" then
          vim.notify("Could not disassemble " .. ctx.type_name .. "." .. ctx.method_name .. ": " .. vim.trim(obj.stderr), vim.log.levels.WARN)
          return
        end
        local asm = extract_asm_sections(obj.stdout or "", ctx.type_name, ctx.method_name)
        if asm == "" then
          vim.notify("No JIT assembly output for " .. ctx.type_name .. "." .. ctx.method_name, vim.log.levels.WARN)
          return
        end
        open_asm_buffer(asm, ctx.type_name, ctx.method_name, ctx.assembly_path, ctx.word)
      end)
    end)
  end)
end

local function asm_from_metadata(path, method_name, word)
  local parsed = parse_metadata_file(path)
  if not parsed then
    return false
  end
  local candidates, _ = runtime_candidates(parsed.ref_path)
  if not candidates or #candidates == 0 then
    return false
  end
  run_asm_view({
    assembly_path = candidates[1],
    assembly_name = vim.fn.fnamemodify(parsed.ref_path, ":t:r"),
    type_name = parsed.type_name,
    method_name = method_name,
    prefer_path = false,
    word = word,
  })
  return true
end

local function asm_from_source(path, line, method_name, word)
  local type_name = find_enclosing_type(path, line)
  if not type_name then
    vim.notify("Could not determine the enclosing C# type", vim.log.levels.WARN)
    return false
  end
  local csproj = find_project_file(path)
  if not csproj then
    vim.notify("No .csproj found for " .. path, vim.log.levels.WARN)
    return false
  end
  local assembly, tfm = project_assembly_info(csproj)
  if not assembly then
    return false
  end

  local function run(dll_path)
    run_asm_view({
      assembly_path = dll_path,
      assembly_name = assembly,
      type_name = type_name,
      method_name = method_name,
      prefer_path = true,
      word = word,
    })
  end

  local dll = find_project_dll(csproj, assembly, tfm)
  if dll then
    run(dll)
    return true
  end

  vim.notify("Building project...", vim.log.levels.INFO)
  vim.system({ "dotnet", "build", csproj, "--nologo", "-v", "q" }, { text = true }, function(obj)
    if obj.code ~= 0 then
      vim.schedule(function()
        vim.notify("Failed to build project", vim.log.levels.ERROR)
      end)
      return
    end
    vim.schedule(function()
      local built = find_project_dll(csproj, assembly, tfm)
      if built then
        run(built)
      else
        vim.notify("Could not find built assembly for " .. type_name, vim.log.levels.WARN)
      end
    end)
  end)
  return true
end

function M.open_assembly()
  local word = vim.fn.expand("<cword>")
  local params = vim.lsp.util.make_position_params(0, "utf-16")
  vim.lsp.buf_request_all(0, "textDocument/definition", params, function(results)
    for _, loc in ipairs(result_locations(results)) do
      local ok, path = pcall(vim.uri_to_fname, loc.uri)
      if ok and type(path) == "string" then
        if path:find("/MetadataAsSource/", 1, true) then
          if asm_from_metadata(path, word, word) then
            return
          end
        elseif path:match("%.cs$") then
          local line = loc.range and loc.range.start and (loc.range.start.line + 1) or 1
          if asm_from_source(path, line, word, word) then
            return
          end
        end
      end
    end
    vim.notify("Assembly view is only available for C# methods", vim.log.levels.INFO)
  end)
end

M.setup = function()
  vim.filetype.add({
    extension = {
      il = "il",
    },
  })
  vim.api.nvim_create_autocmd("BufReadCmd", {
    group = vim.api.nvim_create_augroup("dotnet_decompile_metadata", { clear = true }),
    pattern = "*/MetadataAsSource/*",
    callback = function(args)
      local parsed = parse_metadata_file(args.file)
      if not parsed then
        return
      end

      -- Show the original metadata stub immediately as a fallback
      load_metadata_buffer(args.buf, parsed.lines)

      local ilspy = vim.fn.exepath("ilspycmd")
      if ilspy == "" then
        return
      end

      local candidates, runtime_dir = runtime_candidates(parsed.ref_path)
      if not candidates or #candidates == 0 then
        return
      end

      local function try_candidate(idx)
        local assembly = candidates[idx]
        if not assembly then
          return
        end
        local cmd = {
          ilspy,
          "--disable-updatecheck",
          "-t",
          parsed.type_name,
          "-r",
          runtime_dir,
          assembly,
        }
        vim.system(cmd, { text = true }, function(obj)
          if obj.code == 0 and obj.stdout and obj.stdout ~= "" then
            apply_decompiled_source(args.buf, obj.stdout, assembly)
          else
            vim.schedule(function()
              try_candidate(idx + 1)
            end)
          end
        end)
      end

      try_candidate(1)
    end,
  })
end

M.setup()

return M
