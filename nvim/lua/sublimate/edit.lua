-- Line and selection commands.
local M = {}
local api = vim.api

-- The selection as { row, col, end_row, end_col }, 0-based and end-exclusive.
local function live_range()
  local m = api.nvim_get_mode().mode
  if not m:find('^[vVsS\22\19]') then return nil end
  local a, b = vim.fn.getpos('v'), vim.fn.getpos('.')
  if a[2] > b[2] or a[2] == b[2] and a[3] > b[3] then a, b = b, a end
  local r = { a[2] - 1, a[3] - 1, b[2] - 1, b[3] - 1 }
  if m:find('^[VS]') then r[2], r[4] = 0, #vim.fn.getline(b[2]) end
  r[2] = math.min(r[2], #vim.fn.getline(r[1] + 1))
  r[4] = math.min(r[4], #vim.fn.getline(r[3] + 1))
  return r
end

M.selected = live_range

-- Commands never run inside a selection. M.run remembers it, leaves it, runs
-- the command (which reads the selection with M.range()), and resumes typing.
local held, job
function M.range() return held end

function M.run(fn, range)
  local r = range or live_range()
  if not r then
    -- Close an open suggestion list first, or it would undo the command.
    if not api.nvim_get_mode().mode:find('^ic') then return fn() end
    M._plain = fn
    return api.nvim_feedkeys(vim.keycode('<C-x><C-z><Cmd>lua require("sublimate.edit")._plain()<CR>'), 'in', false)
  end
  job = { fn = fn, range = r, cursor = api.nvim_win_get_cursor(0) }
  api.nvim_feedkeys(vim.keycode('<C-\\><C-n><Cmd>lua require("sublimate.edit")._job()<CR>'), 'in', false)
end
function M._job()
  local j = job
  job, held = nil, j.range
  pcall(api.nvim_win_set_cursor, 0, j.cursor)
  local ok, err = pcall(j.fn)
  held = nil
  if vim.bo.buftype == '' then M.insert() end
  if not ok then vim.notify(err, vim.log.levels.ERROR) end
end

function M.insert()
  if not vim.g.vim_mode then vim.cmd.startinsert() end
end

function M.select(r)
  local m = api.nvim_get_mode().mode
  api.nvim_win_set_cursor(0, { r[1] + 1, r[2] })
  M._end = function() api.nvim_win_set_cursor(0, { r[3] + 1, r[4] }) end
  api.nvim_feedkeys(vim.keycode(((m:find('^i') or held and not vim.g.vim_mode) and '<C-\\><C-o>' or '') .. 'v<Cmd>lua require("sublimate.edit")._end()<CR><C-g>'), 'in', false)
end

function M.word_at_cursor()
  local p = api.nvim_win_get_cursor(0)
  local line, from = api.nvim_get_current_line(), 1
  while true do
    local s, e = line:find('[%w_\128-\255]+', from)
    if not s or s - 1 > p[2] then return end
    if e >= p[2] then return { text = line:sub(s, e), row = p[1] - 1, s = s - 1, e = e } end
    from = e + 1
  end
end

function M.select_word()
  local w = M.word_at_cursor()
  if not w then return end
  vim.b.sublimate_word = w.text
  M.select({ w.row, w.s, w.row, w.e })
end

function M.select_all()
  local n = api.nvim_buf_line_count(0)
  M.select({ 0, 0, n - 1, #vim.fn.getline(n) })
end

function M.select_line()
  local r = M.range()
  local p = api.nvim_win_get_cursor(0)
  local first, last = r and r[1] or p[1] - 1, r and r[3] or p[1] - 1
  if r and r[4] == 0 and r[3] > r[1] then last = last - 1 end
  if r and r[2] == 0 and r[4] == 0 and r[3] > r[1] then last = last + 1 end
  if last + 1 < api.nvim_buf_line_count(0) then
    M.select({ first, 0, last + 1, 0 })
  else
    M.select({ first, 0, last, #vim.fn.getline(last + 1) })
  end
end

function M.select_brackets()
  local p = vim.fn.searchpairpos('[([{]', '', '[])}]', 'bnW')
  local q = vim.fn.searchpairpos('[([{]', '', '[])}]', 'nW')
  if p[1] > 0 and q[1] > 0 then M.select({ p[1] - 1, p[2], q[1] - 1, q[2] - 1 }) end
end

function M.copy(cutting)
  local r = M.range()
  if r then
    vim.fn.setreg('+', table.concat(api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {}), '\n'), 'v')
    if not cutting then M.select(r) end
  else
    vim.fn.setreg('+', api.nvim_get_current_line(), 'V')
  end
end

function M.cut()
  local r = M.range()
  M.copy(true)
  if r then
    api.nvim_buf_set_text(0, r[1], r[2], r[3], r[4], {})
    api.nvim_win_set_cursor(0, { r[1] + 1, r[2] })
  else
    M.delete_line()
  end
end

-- Rows touched by the selection or cursor: first and last, 0-based.
local function rows()
  local r = M.range()
  local p = api.nvim_win_get_cursor(0)
  if not r then return p[1] - 1, p[1] - 1 end
  return r[1], (r[4] == 0 and r[3] > r[1]) and r[3] - 1 or r[3], r
end

function M.delete_line()
  local a, b = rows()
  api.nvim_buf_set_lines(0, a, b + 1, false, {})
  local row = math.min(a + 1, api.nvim_buf_line_count(0))
  api.nvim_win_set_cursor(0, { row, 0 })
end

function M.duplicate()
  local a, b, r = rows()
  if r then
    local text = api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {})
    api.nvim_buf_set_text(0, r[3], r[4], r[3], r[4], text)
    local h = #text - 1
    M.select({ r[3], r[4], r[3] + h, h == 0 and r[4] + #text[1] or #text[#text] })
  else
    local p = api.nvim_win_get_cursor(0)
    api.nvim_buf_set_lines(0, b + 1, b + 1, false, api.nvim_buf_get_lines(0, a, b + 1, false))
    api.nvim_win_set_cursor(0, { p[1] + 1, p[2] })
  end
end

function M.move_lines(step)
  local a, b, r = rows()
  if a + step < 0 or b + step >= api.nvim_buf_line_count(0) then return end
  local p = api.nvim_win_get_cursor(0)
  local block = api.nvim_buf_get_lines(0, a, b + 1, false)
  local top = step < 0 and a - 1 or a
  local other = api.nvim_buf_get_lines(0, step < 0 and a - 1 or b + 1, step < 0 and a or b + 2, false)[1]
  if step < 0 then table.insert(block, other) else table.insert(block, 1, other) end
  api.nvim_buf_set_lines(0, top, top + #block, false, block)
  if r then M.select({ r[1] + step, r[2], math.min(r[3] + step, api.nvim_buf_line_count(0) - 1), r[4] })
  else api.nvim_win_set_cursor(0, { p[1] + step, p[2] }) end
end

function M.indent(step)
  local a, b, r = rows()
  local p = api.nvim_win_get_cursor(0)
  local unit = vim.bo.expandtab and (' '):rep(vim.fn.shiftwidth()) or '\t'
  local lines = api.nvim_buf_get_lines(0, a, b + 1, false)
  local delta = {}
  for i, l in ipairs(lines) do
    local new
    if step > 0 then new = l == '' and l or unit .. l
    else new = l:gsub(vim.bo.expandtab and '^' .. (' ?'):rep(#unit) or '^\t', '', 1) end
    delta[i] = #new - #l
    lines[i] = new
  end
  api.nvim_buf_set_lines(0, a, b + 1, false, lines)
  if r then
    M.select({ r[1], math.max(r[2] + (r[2] > 0 and delta[1] or 0), 0), r[3], math.max(r[4] + (r[4] > 0 and delta[r[3] - a + 1] or 0), 0) })
  else
    api.nvim_win_set_cursor(0, { p[1], math.max(p[2] + delta[1], 0) })
  end
end

function M.comment()
  local a, b, r = rows()
  local p = api.nvim_win_get_cursor(0)
  local before = #vim.fn.getline(p[1])
  require('vim._comment').toggle_lines(a + 1, b + 1, { a + 1, 0 })
  local d = #vim.fn.getline(p[1]) - before
  if r then M.select({ a, 0, b, #vim.fn.getline(b + 1) })
  else api.nvim_win_set_cursor(0, { p[1], math.max(p[2] + d, 0) }) end
end

function M.delete_word()
  local p, line = api.nvim_win_get_cursor(0), api.nvim_get_current_line()
  if p[2] >= #line then
    if p[1] < api.nvim_buf_line_count(0) then api.nvim_buf_set_text(0, p[1] - 1, #line, p[1], 0, {}) end
    return
  end
  local rest = line:sub(p[2] + 1)
  local n = #(rest:match('^%s+') or rest:match('^[%w_\128-\255]+%s*') or rest:match('^[^%w%s_\128-\255]+%s*'))
  api.nvim_buf_set_text(0, p[1] - 1, p[2], p[1] - 1, p[2] + n, {})
end

function M.join()
  local a, b = rows()
  vim.cmd(('%d,%djoin'):format(a + 1, math.max(b + 1, a + 2)))
end

function M.new_line(above)
  local row = api.nvim_win_get_cursor(0)[1]
  local ind = api.nvim_get_current_line():match('^%s*')
  local at = above and row - 1 or row
  api.nvim_buf_set_lines(0, at, at, false, { ind })
  api.nvim_win_set_cursor(0, { at + 1, #ind })
end

function M.sort()
  local a, b, r = rows()
  vim.cmd(r and ('%d,%dsort'):format(a + 1, b + 1) or '%sort')
end

function M.case(fn)
  local r = M.range()
  if not r then return end
  local text = vim.tbl_map(fn, api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {}))
  api.nvim_buf_set_text(0, r[1], r[2], r[3], r[4], text)
  M.select({ r[1], r[2], r[3], #text == 1 and r[2] + #text[1] or #text[#text] })
end

-- lower, UPPER, Capitalised and round again, for the selection or the word.
function M.switch_case()
  local r, p = M.range(), api.nvim_win_get_cursor(0)
  if not r then
    local w = M.word_at_cursor()
    if not w then return end
    r = { w.row, w.s, w.row, w.e }
  end
  local lines = api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {})
  local text = table.concat(lines, '\n')
  local lower, upper = vim.fn.tolower(text), vim.fn.toupper(text)
  local title = vim.fn.substitute(lower, [[\<.]], [[\u&]], 'g')
  local new = text == lower and upper or text == upper and title ~= upper and title or lower
  lines = vim.split(new, '\n')
  api.nvim_buf_set_text(0, r[1], r[2], r[3], r[4], lines)
  if M.range() then
    M.select({ r[1], r[2], r[3], #lines == 1 and r[2] + #lines[1] or #lines[#lines] })
  else
    api.nvim_win_set_cursor(0, p)
  end
end

function M.wrap(open, close)
  local r = M.range()
  if not r then return end
  api.nvim_buf_set_text(0, r[3], r[4], r[3], r[4], { close })
  api.nvim_buf_set_text(0, r[1], r[2], r[1], r[2], { open })
  M.select({ r[1], r[2] + 1, r[3], r[4] + (r[1] == r[3] and 1 or 0) })
end

-- Find and replace ------------------------------------------------------------
local function pattern(text)
  return '\\V' .. (text:find('%u') and '\\C' or '\\c') .. text:gsub('\\', '\\\\'):gsub('\n', '\\n')
end

local function selected_text()
  local r = M.range()
  if r and r[1] == r[3] then return api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {})[1] end
end

function M.find()
  local default = selected_text() or ''
  local win, start = api.nvim_get_current_win(), vim.fn.winsaveview()
  local id
  local function show(text)
    if id then pcall(vim.fn.matchdelete, id, win); id = nil end
    vim.fn.winrestview(start)
    if text ~= '' then
      id = vim.fn.matchadd('Search', pattern(text), 10, -1, { window = win })
      vim.fn.search(pattern(text), 'c')
    end
    vim.cmd.redraw()
    return {}
  end
  local ok, text = pcall(vim.fn.input, { prompt = 'Find: ', default = default, highlight = show, cancelreturn = vim.NIL })
  if id then pcall(vim.fn.matchdelete, id, win) end
  if not ok or text == vim.NIL or text == '' then return vim.fn.winrestview(start) end
  vim.fn.setreg('/', pattern(text))
  vim.o.hlsearch = true
  vim.fn.winrestview(start)
  M.find_next(false, true)
end

function M.find_next(back, here)
  local pat = vim.fn.getreg('/')
  if pat == '' then return M.find() end
  if vim.fn.search(pat, back and 'b' or (here and 'c' or '')) == 0 then
    vim.notify('find: no match')
  else
    vim.o.hlsearch = true
    vim.cmd('normal! zv')
  end
end

function M.replace()
  local default = selected_text() or ''
  local ok, from = pcall(vim.fn.input, { prompt = 'Replace: ', default = default, cancelreturn = vim.NIL })
  if not ok or from == vim.NIL or from == '' then return end
  local ok2, to = pcall(vim.fn.input, { prompt = 'With: ', cancelreturn = vim.NIL })
  if not ok2 or to == vim.NIL then return end
  local view = vim.fn.winsaveview()
  local sep = '\1'
  pcall(vim.cmd, ('%%s%s%s%s%s%sgc'):format(sep, pattern(from), sep, to:gsub('[\\&~]', '\\%0'), sep))
  vim.fn.winrestview(view)
end

function M.goto_line()
  vim.ui.input({ prompt = 'Go to line' }, function(s)
    local n = tonumber(s)
    if n then api.nvim_win_set_cursor(0, { math.max(1, math.min(n, api.nvim_buf_line_count(0))), 0 }) end
    M.insert()
  end)
end

function M.save_as()
  local buf = api.nvim_get_current_buf()
  local name = api.nvim_buf_get_name(buf)
  vim.ui.input({ prompt = 'Save as', default = name ~= '' and name or vim.fn.getcwd() .. '/', completion = 'file' }, function(f)
    if f and f ~= '' then
      vim.fn.mkdir(vim.fs.dirname(vim.fn.fnamemodify(f, ':p')), 'p')
      local ok, err = pcall(vim.cmd, 'confirm saveas ' .. vim.fn.fnameescape(f))
      if not ok then vim.notify(err, vim.log.levels.ERROR) end
      vim.cmd('filetype detect')
    end
    M.insert()
  end)
end

function M.save()
  if vim.bo.buftype ~= '' or vim.bo.filetype == 'image' then return end
  if api.nvim_buf_get_name(0) == '' then return M.save_as() end
  local ok, err = pcall(vim.cmd, 'silent write')
  if ok then vim.notify('wrote ' .. vim.fn.expand('%:t')) else vim.notify(err, vim.log.levels.ERROR) end
end

return M
