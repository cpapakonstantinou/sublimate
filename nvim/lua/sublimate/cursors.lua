-- Multiple cursors with Sublime's behaviour, on top of the cursors built into
-- Neovim 0.13.
--
-- There are two phases. While you press Ctrl+D the matches are only
-- highlighted ("picking"). The first edit or arrow key turns them into real
-- cursors ("live"), and Neovim then repeats what you type at each one.
local M = {}
local api = vim.api
local ns = api.nvim_create_namespace('nvim.multicursor')
local hl = api.nvim_create_namespace('sublimate.matches')
local state -- { buf, phase, text, len, word, marks }

local function feed(keys, flags)
  api.nvim_feedkeys(vim.keycode(keys), flags or 'n', false)
end

function M.active() return state ~= nil and state.buf == api.nvim_get_current_buf() end

function M.count()
  if not M.active() then return 1 end
  if state.phase == 'picking' then return #state.ranges end
  return #api.nvim_buf_get_extmarks(state.buf, ns, 0, -1, {}) + 1
end

local special = { '<BS>', '<Del>', '<Left>', '<Right>', '<Home>', '<End>', '<Up>', '<Down>', '<Esc>', '<CR>', '<Tab>', '<C-v>', '<C-c>', '<C-x>' }

function M.clear()
  if not state then return end
  local buf = state.buf
  if api.nvim_buf_is_valid(buf) then
    for _, k in ipairs(special) do pcall(vim.keymap.del, 'i', k, { buffer = buf }) end
    api.nvim_buf_clear_namespace(buf, hl, 0, -1)
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    vim.bo[buf].autocomplete = false
    vim.b[buf].minipairs_disable = nil
  end
  state = nil
  vim.cmd.redrawstatus()
end

-- Neovim repeats typing live only when insert mode starts after the cursors
-- exist, so this leaves insert mode, places them, and comes back.
local pending
function M._place()
  local p = pending
  pending = nil
  api.nvim_buf_clear_namespace(0, ns, 0, -1)
  local main = table.remove(p)
  api.nvim_win_set_cursor(0, { main[1] + 1, main[2] })
  for _, c in ipairs(p) do
    if c[1] ~= main[1] or c[2] ~= main[2] then api.nvim_buf_set_extmark(0, ns, c[1], c[2], {}) end
  end
end

-- positions: list of {row, col}, 0-based; the last one is the main cursor.
local function go_live(positions, keys)
  local buf = api.nvim_get_current_buf()
  if not state then state = { buf = buf } end
  state.phase = 'live'
  api.nvim_buf_clear_namespace(buf, hl, 0, -1)
  for _, k in ipairs(special) do pcall(vim.keymap.del, 'i', k, { buffer = buf }) end
  vim.bo[buf].autocomplete = false
  vim.b[buf].minipairs_disable = true
  pending = positions
  vim.keymap.set('i', '<Esc>', function() M.finish() end, { buffer = buf })
  vim.keymap.set('i', '<C-v>', '<C-r><C-o>+', { buffer = buf })
  local esc = (api.nvim_get_mode().mode:find('^i') or require('sublimate.edit').range()) and '<C-\\><C-n>' or ''
  feed(esc .. '<Cmd>lua require("sublimate.cursors")._place()<CR>1q=i' .. (keys or ''), 'int')
end

function M.finish()
  local pos = api.nvim_win_get_cursor(0)
  feed('<Esc><Cmd>lua require("sublimate.cursors")._end(' .. pos[1] .. ',' .. pos[2] .. ')<CR>i', 'int')
end
function M._end(row, col)
  M.clear()
  pcall(api.nvim_win_set_cursor, 0, { row, col })
end

local function at(which)
  return vim.tbl_map(function(r) return { r[1], which == 'end' and r[2] + state.len or r[2] } end, state.ranges)
end

local function commit(keys, which) go_live(at(which), keys) end

local function draw()
  api.nvim_buf_clear_namespace(state.buf, hl, 0, -1)
  for _, r in ipairs(state.ranges) do
    api.nvim_buf_set_extmark(state.buf, hl, r[1], r[2], { end_col = r[2] + state.len, hl_group = 'SublimateMatch', priority = 250 })
  end
  local last = state.ranges[#state.ranges]
  api.nvim_win_set_cursor(0, { last[1] + 1, last[2] + state.len })
  vim.cmd.redrawstatus()
end

local function matches(text, word)
  local out, from = {}, nil
  for row, line in ipairs(api.nvim_buf_get_lines(0, 0, -1, false)) do
    from = 1
    while true do
      local s, e = line:find(text, from, true)
      if not s then break end
      local ok = not word or (not line:sub(s - 1, s - 1):match('[%w_]') and not line:sub(e + 1, e + 1):match('[%w_]'))
      if ok or s == 1 and word and not line:sub(e + 1, e + 1):match('[%w_]') then out[#out + 1] = { row - 1, s - 1 } end
      from = e + 1
    end
  end
  return out
end

local function wipe() return ('<Del>'):rep(vim.fn.strchars(state.text)) end

local function pick(text, word, ranges)
  M.clear()
  local buf = api.nvim_get_current_buf()
  state = { buf = buf, phase = 'picking', text = text, len = #text, word = word, ranges = ranges }
  vim.bo[buf].autocomplete = false
  vim.b[buf].minipairs_disable = true
  local function map(k, fn) vim.keymap.set('i', k, fn, { buffer = buf }) end
  map('<BS>', function() commit(wipe()) end)
  map('<Del>', function() commit(wipe()) end)
  map('<Left>', function() commit() end)
  map('<Right>', function() commit('', 'end') end)
  map('<Home>', function() commit('<Home>') end)
  map('<End>', function() commit('<End>', 'end') end)
  map('<Up>', function() commit('<Up>') end)
  map('<Down>', function() commit('<Down>', 'end') end)
  map('<CR>', function() commit(wipe() .. '<CR>') end)
  map('<Tab>', function() commit('<Tab>') end)
  map('<C-v>', function() commit(wipe() .. '<C-r><C-o>+') end)
  map('<C-c>', function() vim.fn.setreg('+', state.text) end)
  map('<C-x>', function() vim.fn.setreg('+', state.text); commit(wipe()) end)
  map('<Esc>', function() M.clear() end)
end

-- Typing over the highlighted matches replaces all of them.
api.nvim_create_autocmd('InsertCharPre', {
  callback = function()
    if M.active() and state.phase == 'picking' then
      local char = vim.v.char
      vim.v.char = ''
      local keys = wipe()
      go_live(at('start'), keys .. (char == '<' and '<lt>' or char))
    end
  end,
})
api.nvim_create_autocmd({ 'BufLeave', 'WinLeave' }, { callback = function() if state then M.clear() end end })

local function selection()
  local edit = require('sublimate.edit')
  local r = edit.range()
  if r and r[1] == r[3] then
    local text = api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {})[1]
    return text, { r[1], r[2] }
  end
end

function M.add_next(skip)
  if M.active() and state.phase == 'live' then return end
  if not M.active() then
    local text, pos = selection()
    if not text then return require('sublimate.edit').select_word() end
    if text == '' then return end
    local word = vim.b.sublimate_word == text
    pick(text, word, { pos })
  end
  local last = state.ranges[#state.ranges]
  local seen, all = {}, matches(state.text, state.word)
  for _, r in ipairs(state.ranges) do seen[r[1] .. ',' .. r[2]] = true end
  local after, before
  for _, m in ipairs(all) do
    if not seen[m[1] .. ',' .. m[2]] then
      if m[1] > last[1] or m[1] == last[1] and m[2] > last[2] then after = after or m else before = before or m end
    end
  end
  local new = after or before
  if skip and new then table.remove(state.ranges) end
  if new then table.insert(state.ranges, new) end
  draw()
end

function M.add_all()
  if M.active() and state.phase == 'live' then return end
  local text, pos, word
  if M.active() then
    text, word = state.text, state.word
  else
    text, pos = selection()
    if not text then
      local w = require('sublimate.edit').word_at_cursor()
      if not w then return end
      text, word = w.text, true
    else
      word = vim.b.sublimate_word == text
    end
  end
  local all = matches(text, word)
  if #all == 0 then return end
  pick(text, word, all)
  draw()
end

local function current()
  local p = api.nvim_win_get_cursor(0)
  local out = {}
  if M.active() and state.phase == 'live' then
    for _, m in ipairs(api.nvim_buf_get_extmarks(0, ns, 0, -1, {})) do out[#out + 1] = { m[2], m[3] } end
  end
  return out, { p[1] - 1, p[2] }
end

function M.add_line(step)
  if M.active() and state.phase == 'picking' then return end
  local all, main = current()
  local row = main[1] + step
  local line = api.nvim_buf_get_lines(0, math.max(row, 0), math.max(row, 0) + 1, false)[1]
  if row < 0 or not line then return end
  state = state or { buf = api.nvim_get_current_buf() }
  state.col = state.col or main[2]
  all[#all + 1] = main
  all[#all + 1] = { row, math.min(state.col, #line) }
  go_live(all)
end

function M.click()
  local m = vim.fn.getmousepos()
  if m.winid ~= api.nvim_get_current_win() or m.line == 0 then return end
  if M.active() and state.phase == 'picking' then return end
  local all, main = current()
  all[#all + 1] = main
  local line = vim.fn.getline(m.line)
  all[#all + 1] = { m.line - 1, math.min(m.column - 1, #line) }
  go_live(all)
end

function M.split_lines()
  local r = require('sublimate.edit').range()
  if not r or r[1] == r[3] then return end
  local last, out = r[4] == 0 and r[3] - 1 or r[3], {}
  for row = r[1], last do out[#out + 1] = { row, row == r[3] and r[4] or #vim.fn.getline(row + 1) } end
  go_live(out)
end

return M
