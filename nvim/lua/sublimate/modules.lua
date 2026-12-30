-- "Tools: Load Module": loads one of the system's environment modules into the
-- running editor, so previews and new terminals find its programs.
local M = {}
local init = require('sublimate.paths').shipped .. '/bin/module-init.sh'

-- Runs in bash, because "module" is a shell function there.
local function bash(script, arg, done)
  vim.system({ 'bash', '-c', '. "$0"; ' .. script, init, arg }, { text = true }, vim.schedule_wrap(done))
end

function M.names(text)
  local names, seen = {}, {}
  for line in text:gmatch('[^\n]+') do
    -- Lines that end in : or / are folders. Marks such as (default) follow a name.
    local name = line:match('^([%w][^%s()<>:]*)')
    if name and not line:find('[:/]%s*$') and not seen[name] then
      seen[name] = true
      names[#names + 1] = name
    end
  end
  return names
end

function M.load(name)
  bash('module load "$1" >&2; echo; echo "=env="; env -0', name, function(r)
    local old = vim.env.PATH
    local loaded = vim.env.LOADEDMODULES
    local new = {}
    for entry in ((r.stdout or ''):match('=env=\n(.*)') or ''):gmatch('[^%z]+') do
      local k, v = entry:match('^([%a_][%w_]*)=(.*)$')
      if k then new[k] = v end
    end
    if (new.LOADEDMODULES or '') == (loaded or '') then
      return vim.notify('modules: ' .. name .. ': not loaded\n' .. vim.trim(r.stderr or ''), vim.log.levels.WARN)
    end
    local skip = { _ = true, SHLVL = true, PWD = true, OLDPWD = true, LINES = true, COLUMNS = true }
    for k in pairs(vim.fn.environ()) do
      if k:match('^[%a_][%w_]*$') and not skip[k] and new[k] == nil then vim.env[k] = nil end
    end
    for k, v in pairs(new) do if not skip[k] then vim.env[k] = v end end
    -- Our own bin/magick has to stay in front of the real one.
    local bin = require('sublimate.paths').shipped .. '/bin'
    local rest = vim.tbl_filter(function(d) return d ~= bin end, vim.split(vim.env.PATH or old, ':'))
    vim.env.PATH = bin .. ':' .. table.concat(rest, ':')
    vim.notify('modules: ' .. name .. ': loaded for this session')
  end)
end

function M.pick()
  bash('module -t avail 2>&1', '', function(r)
    local names = M.names(r.stdout or '')
    if #names == 0 then return vim.notify('modules: none available', vim.log.levels.WARN) end
    vim.ui.select(names, { prompt = 'Load Module' }, function(name) if name then M.load(name) end end)
  end)
end

return M
