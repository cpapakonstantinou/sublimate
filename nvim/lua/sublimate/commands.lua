-- Every command and its shortcut, in one table. The command palette
-- (Ctrl+Shift+P) and :SublimateKeys both read from here, so edit freely.
--
-- The rule behind the shortcuts:
--                      the text or file     the editor
--   Ctrl, work with    Ctrl                 Ctrl+Shift
--   Alt, go to         Alt                  Alt+Shift
-- Ctrl+Alt is left free for your own. In the terminal pane the Shift ones still
-- reach the editor, and plain Ctrl and Alt go to the shell.
local api = vim.api
local edit, panes, cursors, preview = require('sublimate.edit'), require('sublimate.panes'), require('sublimate.cursors'), require('sublimate.preview')
local snippets = require('sublimate.snippets')
local paths = require('sublimate.paths')
local fold = require('sublimate.fold')
local M = {}

local function tree()
  local open = Snacks.picker.get({ source = 'explorer' })[1]
  if open then open:close() else Snacks.explorer.open(); vim.defer_fn(panes.to_group, 100) end
end
local function focus_tree()
  local open = Snacks.picker.get({ source = 'explorer' })[1]
  if open then open:focus('list') else Snacks.explorer.open() end
end
local function keys(s) return function() api.nvim_feedkeys(vim.keycode(s), 'n', false) end end
local function undo(cmd)
  return function()
    if cursors.active() then cursors.clear() end
    vim.cmd('silent! ' .. cmd)
  end
end

-- { name, shortcut(s), function }
M.list = {
  { 'File: New', '<C-n>', function() vim.cmd.enew() end },
  { 'File: Open', '<C-o>', function() Snacks.picker.files() end },
  { 'File: Open Recent', nil, function() Snacks.picker.recent() end },
  { 'File: Open Folder', nil, function()
    vim.ui.input({ prompt = 'Open folder', default = vim.fn.getcwd() .. '/', completion = 'dir' }, function(d)
      if d and vim.fn.isdirectory(vim.fn.expand(d)) == 1 then
        vim.cmd.cd(vim.fn.fnameescape(vim.fn.expand(d)))
        local open = Snacks.picker.get({ source = 'explorer' })[1]
        if open then open:close() end
        Snacks.explorer.open({ cwd = vim.fn.getcwd() })
      end
    end)
  end },
  { 'File: Save', '<C-s>', edit.save },
  { 'File: Save As', nil, edit.save_as },
  { 'File: Close Tab', '<C-w>', panes.close_tab },
  { 'File: Reopen Closed File', '<C-S-t>', panes.reopen },
  { 'File: Quit', '<C-S-q>', function() require('sublimate.recover').quit() end },

  { 'Edit: Undo', '<C-z>', undo('undo') },
  { 'Edit: Redo', '<C-y>', undo('redo') },
  { 'Edit: Copy', { '<C-c>', '<C-Insert>' }, edit.copy },
  { 'Edit: Cut', { '<C-x>', '<S-Del>' }, edit.cut },
  { 'Edit: Duplicate Line', '<C-r>', edit.duplicate },
  { 'Edit: Delete Line', '<C-k>', edit.delete_line },
  { 'Edit: Move Line Up', '<C-Up>', function() edit.move_lines(-1) end },
  { 'Edit: Move Line Down', '<C-Down>', function() edit.move_lines(1) end },
  { 'Edit: Join Lines', '<C-j>', edit.join },
  { 'Edit: Toggle Comment', { '<C-/>', '<C-_>' }, edit.comment },
  { 'Edit: Indent', '<C-]>', function() edit.indent(1) end },
  { 'Edit: Unindent', '<C-[>', function() edit.indent(-1) end },
  { 'Edit: Toggle Tabs or Spaces for Indents', '<C-Tab>', function()
    vim.bo.expandtab = not vim.bo.expandtab
    vim.notify('indent: ' .. (vim.bo.expandtab and 'spaces' or 'tabs'))
  end },
  { 'Edit: Insert Line After', '<C-CR>', function() edit.new_line(false) end },
  { 'Edit: Insert Line Before', '<C-e>', function() edit.new_line(true) end },
  { 'Edit: Sort Lines', '<F9>', edit.sort },
  { 'Edit: Switch Case', '<C-u>', edit.switch_case },
  { 'Edit: Upper Case', nil, function() edit.case(vim.fn.toupper) end },
  { 'Edit: Lower Case', nil, function() edit.case(vim.fn.tolower) end },

  { 'Selection: Select All', '<C-a>', edit.select_all },
  { 'Selection: Expand to Line', '<C-l>', edit.select_line },
  { 'Selection: Expand to Brackets', '<C-b>', edit.select_brackets },
  { 'Selection: Add Next Match', '<C-d>', function() cursors.add_next() end },
  { 'Selection: Skip Match', '<C-p>', function() cursors.add_next(true) end },
  { 'Selection: Add All Matches', '<C-g>', cursors.add_all },
  { 'Selection: Split into Lines', '<C-t>', cursors.split_lines },
  { 'Selection: Add Cursor Above', '<C-,>', function() cursors.add_line(-1) end },
  { 'Selection: Add Cursor Below', '<C-.>', function() cursors.add_line(1) end },

  { 'Find: Find', '<C-f>', edit.find },
  { 'Find: Find Next', { '<M-n>', '<F3>' }, function() edit.find_next() end },
  { 'Find: Find Previous', { '<M-p>', '<S-F3>', '<F15>' }, function() edit.find_next(true) end },
  { 'Find: Replace', '<C-h>', edit.replace },
  { 'Find: Find in Files', '<C-S-f>', function() Snacks.picker.grep() end },

  { 'Goto: Anything', '<M-S-p>', function() Snacks.picker.files() end },
  { 'Goto: Symbol', '<M-r>', function() Snacks.picker.treesitter({ filter = { default = true, markdown = true } }) end },
  { 'Goto: Line', '<M-g>', edit.goto_line },
  { 'Goto: Matching Bracket', '<M-m>', function() vim.cmd('normal! %') end },
  { 'Goto: Open Tabs', nil, function() Snacks.picker.buffers() end },

  { 'View: Toggle Side Bar', '<C-S-e>', tree },
  { 'View: Focus Side Bar', '<M-S-0>', focus_tree },
  { 'View: Command Palette', { '<C-S-p>', '<F1>' }, function() M.palette() end },
  { 'View: Preview (LaTeX, Markdown, diagrams, plots, SVG, CSV)', '<C-S-b>', preview.toggle },
  { 'View: Export Preview as PDF', nil, preview.export_pdf },
  { 'View: Next Tab', '<M-S-PageDown>', function() panes.cycle(1) end },
  { 'View: Previous Tab', '<M-S-PageUp>', function() panes.cycle(-1) end },
  { 'View: Pane to the Left', '<M-S-Left>', function() panes.toward(-1, 0) end },
  { 'View: Pane to the Right', '<M-S-Right>', function() panes.toward(1, 0) end },
  { 'View: Pane Above', '<M-S-Up>', function() panes.toward(0, -1) end },
  { 'View: Pane Below', '<M-S-Down>', function() panes.toward(0, 1) end },
  { 'View: Move File to the Next Pane', '<C-S-PageDown>', function() panes.move_file(1) end },
  { 'View: Move File to the Previous Pane', '<C-S-PageUp>', function() panes.move_file(-1) end },
  { 'View: Next Pane', '<F6>', function() panes.next_pane(1) end },
  { 'View: Previous Pane', { '<S-F6>', '<F18>' }, function() panes.next_pane(-1) end },
  { 'View: Terminal', '<C-S-`>', function() Snacks.terminal.toggle() end },
  { 'View: Colour Theme', nil, function() require('sublimate.themes').pick() end },
  { 'View: Fold', '<C-S-[>', fold.close },
  { 'View: Unfold', '<C-S-]>', fold.open },
  { 'View: Fold All', nil, fold.close_all },
  { 'View: Unfold All', nil, fold.open_all },
  { 'View: Toggle Word Wrap', nil, function() vim.wo.wrap = not vim.wo.wrap end },
  { 'View: Toggle Line Numbers', nil, function() vim.wo.number = not vim.wo.number end },
  { 'View: Toggle Vim Mode', nil, function()
    vim.g.vim_mode = not vim.g.vim_mode or nil
    vim.notify(vim.g.vim_mode and 'vim mode: on' or 'vim mode: off')
    edit.insert()
  end },
  { 'Layout: Single', '<C-S-1>', function() panes.layout('single') end },
  { 'Layout: 2 Columns', '<C-S-2>', function() panes.layout('columns', 2) end },
  { 'Layout: 3 Columns', '<C-S-3>', function() panes.layout('columns', 3) end },
  { 'Layout: 4 Columns', '<C-S-4>', function() panes.layout('columns', 4) end },
  { 'Layout: 2 Rows', '<C-S-8>', function() panes.layout('rows', 2) end },
  { 'Layout: 3 Rows', '<C-S-9>', function() panes.layout('rows', 3) end },
  { 'Layout: Grid', '<C-S-5>', function() panes.layout('grid') end },

  { 'Snippets: Insert', nil, snippets.pick },
  { 'Snippets: Edit', nil, snippets.edit },
  { 'Snippets: Open Folder', nil, function()
    vim.fn.mkdir(snippets.dir, 'p')
    vim.ui.open(snippets.dir)
  end },

  { 'Tools: Word Count', nil, function() require('sublimate.words').show() end },
  { 'Help: Manual', nil, function()
    Snacks.terminal.open({ paths.lib .. '/src/bin/sublimate', '--man', '5' }, { auto_close = true })
  end },
  { 'Tools: Shortcuts by Modifier', nil, function() M.by_modifier() end },
  { 'Tools: Settings and Key Bindings', nil, function() M.user_file() end },
}
if vim.env.SSH_CONNECTION then
  table.insert(M.list, { 'File: Disconnect and Keep Running', nil, function() vim.cmd.detach() end })
end
if vim.env.MODULEPATH then table.insert(M.list, { 'Tools: Load Module', nil, function() require('sublimate.modules').pick() end }) end
for i = 1, 4 do
  table.insert(M.list, { 'Goto: Group ' .. i, nil, function() panes.focus(i) end })
  table.insert(M.list, { 'Goto: Move File to Group ' .. i, nil, function() panes.move_file_to(i) end })
end
for i = 1, 9 do table.insert(M.list, { 'Goto: Tab ' .. i, '<M-S-' .. i .. '>', function() panes.tab(i) end }) end

-- Your own settings, in a file that upgrades leave alone.
local user = paths.user .. '/init.lua'
function M.user_file()
  if not vim.uv.fs_stat(user) then
    vim.fn.mkdir(vim.fs.dirname(user), 'p')
    vim.fn.writefile({
      '-- Settings and shortcuts, read at start. See sublimate(5).',
      '',
      '-- vim.o.shiftwidth = 2   -- indent width',
      '-- vim.o.tabstop = 2',
      '',
      '-- bind(shortcut, command name or function)',
      "-- local bind = require('sublimate.commands').bind",
      "-- bind('<F8>', 'Layout: Grid')",
      '-- C Ctrl, S Shift, M Alt: <C-S-d>, <C-M-g>',
      '',
      '-- unbind frees a shortcut.',
      "-- require('sublimate.commands').unbind('<C-e>')",
    }, user)
  end
  vim.cmd.edit(vim.fn.fnameescape(user))
end

local pretty = { C = 'Ctrl', S = 'Shift', M = 'Alt' }
function M.label(k)
  if not k then return '' end
  if type(k) == 'table' then k = k[1] end
  return vim.trim((k:gsub('<(.-)>', function(s)
    s = s:gsub('(%u)%-', function(m) return pretty[m] .. '+' end):gsub('CR', 'Enter')
    return s:gsub('%+(%l)$', function(x) return '+' .. x:upper() end) .. ' '
  end)))
end

-- Every shortcut, sorted by the keys you hold down.
function M.by_modifier()
  local order = { 'Do: text', 'Do: editor', 'Go: text', 'Go: editor', 'Yours', 'Other' }
  local items = {}
  for i, c in ipairs(M.list) do
    for _, k in ipairs(type(c[2]) == 'table' and c[2] or { c[2] }) do
      local has = {}
      for m in k:match('^<([^>]*)'):gmatch('([CSM])%-') do has[m] = true end
      local g = has.C and (has.M and 5 or has.S and 2 or 1) or has.M and (has.S and 4 or 3) or 6
      if k ~= '<F51>' and k ~= '<C-_>' and k ~= '<F15>' and k ~= '<F18>' then
        items[#items + 1] = { text = order[g] .. ' ' .. M.label(k) .. ' ' .. c[1], group = order[g], key = M.label(k), name = c[1], n = g * 1000 + i, run = c[3] }
      end
    end
  end
  table.sort(items, function(a, b) return a.n < b.n end)
  Snacks.picker.pick({
    title = 'Shortcuts by Modifier',
    items = items,
    layout = { preset = 'select' },
    format = function(i) return { { ('%-13s'):format(i.group), 'Comment' }, { ('%-22s'):format(i.key), 'String' }, { i.name } } end,
    confirm = function(p, i)
      p:close()
      if i then vim.defer_fn(function() edit.run(i.run) end, 60) end
    end,
  })
end

function M.palette()
  local range = edit.range()
  local items = {}
  for i, c in ipairs(M.list) do items[i] = { text = c[1], key = M.label(c[2]), run = c[3], idx = i } end
  Snacks.picker.pick({
    title = 'Command Palette',
    items = items,
    layout = { preset = 'select' },
    format = function(item) return { { item.text }, { '  ' .. item.key, 'Comment' } } end,
    confirm = function(p, item)
      p:close()
      if item then vim.defer_fn(function() edit.run(item.run, range) end, 60) end
    end,
  })
end

-- Inside the terminal plain Ctrl and Alt belong to the shell. Shift means the
-- editor, so those still work, and so do F6 and your own shortcuts.
local function in_terminal(k, name)
  return (k:find('^<C%-S%-') or k:find('^<M%-S%-') or k:find('F6>$') or k == '<F18>' or k == '<F1>' or name:find('^User') or k:find('^<C%-M%-')) ~= nil
end

local function map_command(k, c)
  vim.keymap.set({ 'i', 'n', 's', 'x' }, k, function()
    local kind = c[1]:match('^%a+')
    if vim.bo.filetype == 'snacks_picker_list' and not c[1]:find('Side Bar') and not c[1]:find('Pane') then panes.to_group() end
    if vim.b.sublimate_preview and (kind == 'Edit' or kind == 'Selection' or kind == 'Find') then return end
    local live = cursors.active() and not (c[1]:find('^Selection') or c[1]:find('^Edit: Copy'))
    if live and not c[1]:find('^Edit') then cursors.clear() end
    edit.run(c[3])
  end, { desc = c[1] })
  if in_terminal(k, c[1]) then vim.keymap.set('t', k, function() c[3]() end, { desc = c[1] }) end
end

for _, c in ipairs(M.list) do
  for _, k in ipairs(type(c[2]) == 'table' and c[2] or { c[2] }) do
    if k ~= '<C-[>' and k ~= '<C-m>' or vim.g.all_keys then map_command(k, c) end
  end
end

function M.unbind(key)
  for _, m in ipairs({ 'i', 'n', 's', 'x', 't' }) do pcall(vim.keymap.del, m, key) end
  for _, c in ipairs(M.list) do
    local keys = vim.tbl_filter(function(k) return k:lower() ~= key:lower() end, type(c[2]) == 'table' and c[2] or { c[2] })
    c[2] = #keys > 0 and keys or nil
  end
end

-- For user/init.lua: bind('<F8>', 'Layout: Grid') or bind('<F8>', function() ... end)
function M.bind(key, what)
  M.unbind(key)
  if type(what) == 'function' then
    local c = { 'User: ' .. M.label(key), key, what }
    table.insert(M.list, c)
    return map_command(key, c)
  end
  for _, c in ipairs(M.list) do
    if c[1] == what then
      local keys = type(c[2]) == 'table' and c[2] or { c[2] }
      table.insert(keys, 1, key)
      c[2] = keys
      return map_command(key, c)
    end
  end
  vim.notify('user/init.lua: unknown command: ' .. what, vim.log.levels.WARN)
end

local map = vim.keymap.set
-- Vim reads an unknown Alt key as Esc plus a letter, which would run a Vim
-- command on your text. Make the unused ones do nothing.
local quiet = { '<C-q>', '<C-PageUp>', '<C-PageDown>', '<M-Left>', '<M-Right>', '<M-Up>', '<M-Down>' }
for c in ('abcdefghijklmnopqrstuvwxyz0123456789'):gmatch('.') do
  quiet[#quiet + 1] = '<M-' .. c .. '>'
  quiet[#quiet + 1] = '<M-S-' .. c .. '>'
end
for _, k in ipairs(quiet) do
  for _, m in ipairs({ 'i', 's' }) do
    if vim.fn.maparg(k, m) == '' then map(m, k, function() end) end
  end
end
map('i', '<C-v>', '<C-g>u<C-r><C-o>+')
map('s', '<C-v>', '<C-g>"_c<C-r><C-o>+')
map({ 'n', 'x' }, '<C-v>', '"+P')
map('i', '<C-BS>', '<C-g>u<C-w>')
map('i', '<C-Del>', function() edit.run(edit.delete_word) end)
map('t', '<C-S-v>', function() vim.api.nvim_paste(vim.fn.getreg('+'), true, -1) end)
map({ 'n', 'x' }, '<C-S-c>', '"+y')
map('s', '<C-S-c>', '<C-c>', { remap = true })
-- As everywhere on Linux, the middle button pastes what the mouse selected.
map({ 'x', 's' }, '<LeftRelease>', function()
  local kind = vim.fn.mode():gsub('[sS\19]', { s = 'v', S = 'V', ['\19'] = '\22' })
  local ok, lines = pcall(vim.fn.getregion, vim.fn.getpos('v'), vim.fn.getpos('.'), { type = kind })
  if ok and table.concat(lines) ~= '' then pcall(vim.fn.setreg, '*', lines, kind) end
  return '<LeftRelease>'
end, { expr = true })
map({ 'i', 's' }, '<S-Tab>', function()
  if vim.snippet.active({ direction = -1 }) then return vim.snippet.jump(-1) end
  edit.run(function() edit.indent(-1) end)
end)
map('s', '<Tab>', function()
  if vim.snippet.active({ direction = 1 }) then return vim.snippet.jump(1) end
  edit.run(function() edit.indent(1) end)
end)
map('s', '<BS>', '<C-g>"_c')
map('s', '<Del>', '<C-g>"_c')
map('i', '<C-LeftMouse>', cursors.click)
map('i', '<LeftMouse>', function()
  cursors.clear()
  return '<LeftMouse>'
end, { expr = true })
-- Tab: next gap of a snippet, then a snippet word, then a suggestion, then a tab.
map('i', '<Tab>', function()
  if not cursors.active() then
    if vim.snippet.active({ direction = 1 }) then return '<Cmd>lua vim.snippet.jump(1)<CR>' end
    if snippets.at_cursor() then
      return (vim.fn.pumvisible() == 1 and '<C-e>' or '') .. '<Cmd>lua require("sublimate.snippets").trigger()<CR>'
    end
  end
  if vim.fn.pumvisible() == 1 then return vim.fn.complete_info({ 'selected' }).selected >= 0 and '<C-y>' or '<C-n><C-y>' end
  return '<Tab>'
end, { expr = true })
map('i', '<CR>', function()
  return (vim.fn.pumvisible() == 1 and vim.keycode('<C-e>') or '') .. vim.keycode('<C-g>u') .. MiniPairs.cr()
end, { expr = true, replace_keycodes = false })
map('i', '<Esc>', function()
  if vim.g.vim_mode then return keys('<Esc>')() end
  if vim.fn.pumvisible() == 1 then return keys('<C-e>')() end
  if vim.snippet.active() then vim.snippet.stop() end
  vim.o.hlsearch = false
end)
-- Up and Down move by what you see when long lines wrap.
for k, v in pairs({ Down = 'gj', Up = 'gk' }) do
  map('i', '<' .. k .. '>', function() return vim.fn.pumvisible() == 1 and '<' .. (k == 'Down' and 'C-n' or 'C-p') .. '>' or '<C-o>' .. v end, { expr = true })
end
-- Typing a bracket or quote with text selected wraps the text.
for open, close in pairs({ ['('] = ')', ['['] = ']', ['{'] = '}', ['"'] = '"', ["'"] = "'", ['`'] = '`' }) do
  map('s', open, function() edit.run(function() edit.wrap(open, close) end) end)
end

api.nvim_create_user_command('SublimateKeys', function()
  for _, c in ipairs(M.list) do if c[2] then print(('%-22s %s'):format(M.label(c[2]), c[1])) end end
end, {})

-- Start with the side bar when given a folder or nothing; colour CSVs on open.
api.nvim_create_autocmd('VimEnter', {
  callback = function()
    local arg = vim.fn.argv(0)
    if arg ~= '' and vim.fn.isdirectory(arg) == 1 then
      local dir = api.nvim_get_current_buf()
      vim.cmd.cd(vim.fn.fnameescape(arg))
      vim.cmd.enew()
      pcall(api.nvim_buf_delete, dir, { force = true })
    end
    vim.schedule(function()
      if #api.nvim_list_uis() > 0 and #Snacks.picker.get({ source = 'explorer' }) == 0 and (arg == '' or vim.fn.isdirectory(arg) == 1) then
        Snacks.explorer.open()
        vim.defer_fn(panes.to_group, 100)
      end
    end)
  end,
})
api.nvim_create_autocmd('FileType', { pattern = { 'csv', 'tsv' }, callback = function(ev)
  vim.schedule(function() if api.nvim_buf_is_valid(ev.buf) then pcall(require('csvview').enable, ev.buf) end end)
end })

if vim.uv.fs_stat(user) then
  vim.schedule(function()
    local ok, err = pcall(dofile, user)
    if not ok then vim.notify('user/init.lua: ' .. err, vim.log.levels.ERROR) end
  end)
end

return M
