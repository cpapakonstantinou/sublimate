-- Snippets: type a short word and press Tab.
--
-- The ones that come with Sublimate are in snippets/. Yours go in
-- user/snippets/, which upgrades never touch, and win when the word is the
-- same. Two kinds of file work there:
--   <language>.snippets    many snippets in one file, as in snippets/tex.snippets
--   *.sublime-snippet      files copied straight from Sublime Text
local M = {}
local api = vim.api
local shipped = require('sublimate.paths').shipped .. '/snippets'
M.dir = require('sublimate.paths').user .. '/snippets'
local cache

-- In .snippets files LaTeX and code are written as they are. Only $1, ${1:text}
-- and \$ are special, so protect every other backslash and dollar sign.
local function plain(body)
  local out, i = {}, 1
  while i <= #body do
    local two = body:sub(i, i + 1)
    if two == '\\$' then out[#out + 1] = two; i = i + 2
    elseif two:sub(1, 1) == '\\' then out[#out + 1] = '\\\\'; i = i + 1
    elseif two:sub(1, 1) == '$' and not two:match('^%$[%d{]') then out[#out + 1] = '\\$'; i = i + 1
    else out[#out + 1] = two:sub(1, 1); i = i + 1 end
  end
  return table.concat(out)
end

local function add(all, ft, s)
  all[ft] = all[ft] or {}
  all[ft][s.trigger] = s
end

local function read_snippets(all, path)
  local ft, current = vim.fn.fnamemodify(path, ':t:r'), nil
  local function finish()
    if not current then return end
    while current.lines[#current.lines] == '' do table.remove(current.lines) end
    current.body = plain(table.concat(current.lines, '\n'))
    add(all, ft, current)
    current = nil
  end
  for n, line in ipairs(vim.fn.readfile(path)) do
    local trigger, name = line:match('^snippet%s+(%S+)%s*(.*)$')
    if trigger then
      finish()
      current = { trigger = trigger, name = name, lines = {}, file = path, lnum = n }
    elseif current and (line:match('^%s') or line == '') then
      table.insert(current.lines, (line:gsub('^\t', '', 1):gsub('^    ', '', 1)))
    end
  end
  finish()
end

local scopes = { { 'tex', 'tex' }, { 'c%+%+', 'cpp' }, { 'source%.c%f[%A]', 'c' }, { 'python', 'python' }, { 'markdown', 'markdown' },
  { 'makefile', 'make' }, { 'awk', 'awk' }, { 'gnuplot', 'gnuplot' }, { 'plantuml', 'plantuml' }, { 'dot', 'dot' }, { 'shell', 'sh' } }

local function read_sublime(all, path)
  local xml = table.concat(vim.fn.readfile(path), '\n'):gsub('\r', ''):gsub('<!%-%-.-%-%->', '')
  local function tag(name)
    local v = xml:match('<' .. name .. '>(.-)</' .. name .. '>')
    if not v then return end
    local data = v:match('^%s*<!%[CDATA%[(.*)%]%]>%s*$')
    return data or (v:gsub('&lt;', '<'):gsub('&gt;', '>'):gsub('&quot;', '"'):gsub('&apos;', "'"):gsub('&amp;', '&'))
  end
  local body, trigger = tag('content'), tag('tabTrigger')
  if not body or not trigger then return end
  body = body:gsub('^\n', ''):gsub('\n$', ''):gsub('%$SELECTION', ''):gsub('%$TM_SELECTED_TEXT', '')
  local s = { trigger = trigger, name = tag('description') or vim.fn.fnamemodify(path, ':t:r'), body = body, file = path, lnum = 1 }
  local scope, any = tag('scope') or '', false
  for _, m in ipairs(scopes) do
    if scope:find(m[1]) then add(all, m[2], s); any = true end
  end
  if not any then add(all, 'all', s) end
end

local function load()
  local all = {}
  for _, dir in ipairs({ shipped, M.dir }) do
    for _, f in ipairs(vim.fn.glob(dir .. '/**/*.snippets', true, true)) do read_snippets(all, f) end
    for _, f in ipairs(vim.fn.glob(dir .. '/**/*.sublime-snippet', true, true)) do read_sublime(all, f) end
  end
  return all
end

local also = { cpp = { 'c' }, plaintex = { 'tex' }, bash = { 'sh' } }

function M.list()
  cache = cache or load()
  local ft, found = vim.bo.filetype, {}
  for _, l in ipairs(vim.list_extend({ 'all' }, vim.list_extend(vim.deepcopy(also[ft] or {}), { ft }))) do
    found = vim.tbl_extend('force', found, cache[l] or {})
  end
  return found
end

function M.expand(body)
  local ok, err = pcall(vim.snippet.expand, body)
  if not ok then vim.notify('snippets: syntax error: ' .. err, vim.log.levels.ERROR) end
end

-- The snippet whose word ends at the cursor, if any.
local function match()
  local p = api.nvim_win_get_cursor(0)
  local before, best = api.nvim_get_current_line():sub(1, p[2]), nil
  for word, s in pairs(M.list()) do
    if vim.endswith(before, word) and (not best or #word > #best.trigger) then
      local prev = before:sub(-#word - 1, -#word - 1)
      if #before == #word or not (word:match('^[%w_]') and prev:match('[%w_\\]')) then best = s end
    end
  end
  return best, p
end

function M.at_cursor() return match() ~= nil end

function M.trigger()
  local s, p = match()
  if not s then return end
  api.nvim_buf_set_text(0, p[1] - 1, p[2] - #s.trigger, p[1] - 1, p[2], {})
  M.expand(s.body)
end

function M.pick()
  local items = {}
  for word, s in vim.spairs(M.list()) do
    items[#items + 1] = { text = word .. ' ' .. s.name, word = word, s = s }
  end
  if #items == 0 then return vim.notify('snippets: none for filetype ' .. (vim.bo.filetype ~= '' and vim.bo.filetype or 'text')) end
  Snacks.picker.pick({
    title = 'Snippets',
    items = items,
    layout = { preset = 'select' },
    format = function(i) return { { ('%-8s'):format(i.word), 'String' }, { i.s.name } } end,
    confirm = function(p, i)
      p:close()
      if i then vim.defer_fn(function() require('sublimate.edit').insert(); vim.schedule(function() M.expand(i.s.body) end) end, 60) end
    end,
  })
end

-- Opens your snippet file for the current language, and makes it if needed.
function M.edit()
  local ft = vim.bo.filetype
  if ft == '' or ft == 'snippets' or vim.bo.buftype ~= '' then ft = 'all' end
  vim.fn.mkdir(M.dir, 'p')
  local path = M.dir .. '/' .. ft .. '.snippets'
  local new = not vim.uv.fs_stat(path)
  vim.cmd.edit(vim.fn.fnameescape(path))
  if new then
    api.nvim_buf_set_lines(0, 0, -1, false, {
      '# Your ' .. ft .. ' snippets. Indent the text with a tab. $1, $2 are the gaps, $0 is where you end up.',
      '# Example, without the # signs:',
      '# snippet hi  Say hello',
      '#\tHello ${1:name}$0',
      '',
    })
    api.nvim_win_set_cursor(0, { 5, 0 })
  end
end

api.nvim_create_autocmd('BufWritePost', { pattern = { '*.snippets', '*.sublime-snippet' }, callback = function() cache = nil end })

return M
