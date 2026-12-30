-- Code folding. Blocks come from the syntax parsers, or from the indentation
-- where a language has no fold rules. Files open unfolded.
local M = {}
local api = vim.api

vim.o.foldlevelstart = 99
vim.o.foldtext = '' -- the first line stays as it is, with its colours
vim.opt.foldopen = { 'mark', 'percent', 'quickfix', 'search', 'tag', 'undo' }
local plain = vim.g.plain_icons
vim.opt.fillchars:append({ fold = ' ', foldopen = plain and 'v' or '', foldclose = plain and '>' or '', foldsep = ' ', foldinner = ' ' })

-- Without fold rules, a line and the deeper indented lines below it are a block.
local cache = {}
function M.indent()
  local buf, tick = api.nvim_get_current_buf(), vim.b.changedtick
  if cache.buf ~= buf or cache.tick ~= tick then
    local levels, open, blank = {}, {}, {}
    local last, last_indent
    for l = 1, api.nvim_buf_line_count(buf) do
      if vim.fn.getline(l):find('%S') then
        local indent = vim.fn.indent(l)
        if last and indent > last_indent then
          open[#open + 1] = last_indent
          levels[last] = '>' .. #open
        end
        while #open > 0 and open[#open] >= indent do open[#open] = nil end
        for _, b in ipairs(blank) do levels[b] = #open end
        levels[l], blank, last, last_indent = #open, {}, l, indent
      else
        levels[l] = 0
        blank[#blank + 1] = l
      end
    end
    cache = { buf = buf, tick = tick, levels = levels }
  end
  return cache.levels[vim.v.lnum] or 0
end

-- Only windows that show a text file get arrows.
local function setup(win)
  local buf = api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= '' or api.nvim_win_get_config(win).relative ~= '' then return end
  local o = vim.wo[win][0]
  o.foldcolumn = '1'
  local lang = vim.treesitter.language.get_lang(vim.bo[buf].filetype)
  local ok, rules = pcall(vim.treesitter.query.get, lang or '', 'folds')
  if vim.bo[buf].filetype == 'bigfile' then
    o.foldmethod = 'manual'
  elseif ok and rules and vim.treesitter.highlighter.active[buf] then
    o.foldmethod = 'expr'
    o.foldexpr = 'v:lua.vim.treesitter.foldexpr()'
  else
    o.foldmethod = 'expr'
    o.foldexpr = "v:lua.require'sublimate.fold'.indent()"
  end
end

-- Neovim brings folds up to date when you leave insert mode, which here never
-- happens. ":normal" counts as normal mode, so the update runs inside it.
function M._update()
  for _, win in ipairs(vim.fn.win_findbuf(api.nvim_get_current_buf())) do
    if vim.wo[win].foldmethod == 'expr' then vim._foldupdate(win, 0, api.nvim_buf_line_count(0)) end
  end
end
local run_update = vim.keycode('<Cmd>lua require("sublimate.fold")._update()<CR>')
local function normal(keys)
  local cursor = api.nvim_win_get_cursor(0)
  local ok = pcall(vim.cmd.normal, { keys, bang = true })
  if api.nvim_get_mode().mode:find('^i') then pcall(api.nvim_win_set_cursor, 0, cursor) end
  return ok
end
local timer, buf_of = assert(vim.uv.new_timer()), nil
local function later()
  buf_of = api.nvim_get_current_buf()
  timer:start(api.nvim_buf_line_count(0) > 5000 and 1000 or 250, 0, vim.schedule_wrap(function()
    if api.nvim_get_current_buf() ~= buf_of or vim.wo.foldmethod ~= 'expr' then return end
    local mode = api.nvim_get_mode().mode
    if vim.fn.pumvisible() == 1 or mode ~= 'i' and mode ~= 'n' then return later() end
    normal(run_update)
  end))
end
api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'TextChangedP', 'BufEnter' }, { callback = later })

api.nvim_create_autocmd({ 'BufWinEnter', 'FileType' }, { callback = function(ev)
  vim.schedule(function()
    if not api.nvim_buf_is_valid(ev.buf) then return end
    for _, win in ipairs(vim.fn.win_findbuf(ev.buf)) do setup(win) end
    later()
  end)
end })

-- How many lines a closed fold hides, after its first line.
local ns = api.nvim_create_namespace('sublimate_fold')
api.nvim_set_decoration_provider(ns, {
  on_win = function(_, win) return vim.wo[win].foldcolumn ~= '0' end,
  on_line = function(_, win, buf, row)
    api.nvim_win_call(win, function()
      local last = vim.fn.foldclosedend(row + 1)
      if last < 1 then return end
      local info = vim.fn.getwininfo(win)[1]
      local col = vim.fn.virtcol({ row + 1, '$' }) - info.leftcol
      if col < 0 or col > info.width - info.textoff - 12 then return end
      api.nvim_buf_set_extmark(buf, ns, row, 0, {
        ephemeral = true, hl_mode = 'combine', virt_text_win_col = col,
        virt_text = { { ('%s %d line%s'):format(plain and '...' or '⋯', last - row - 1, last - row == 2 and '' or 's'), 'Comment' } },
      })
    end)
  end,
})

-- Neovim can show the cursor only at the start of a closed fold. So it waits
-- there when you pass, and the fold opens once you move sideways or type. It
-- also opens when Find or Goto went to a line inside.
local at = {}
local function rest(line)
  at = { win = api.nvim_get_current_win(), line = line }
  local want = vim.fn.winsaveview()
  vim.fn.winrestview({ lnum = line, col = 0, curswant = math.max(want.curswant, want.col) })
end
api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI' }, { callback = function()
  local line, first = vim.fn.line('.'), vim.fn.foldclosed('.')
  if first < 1 then at = {} return end
  local stayed = at.win == api.nvim_get_current_win() and at.line == line
  if first ~= line or stayed and vim.fn.col('.') > 1 then
    at = {}
    normal('zv')
  elseif not stayed then
    rest(line)
  end
end })

local function to_first_line()
  local first = vim.fn.foldclosed('.')
  if first > 0 then rest(first) end
end
-- On a closed fold this folds the block around it.
function M.close()
  normal(run_update)
  normal('zc')
  to_first_line()
end
function M.open() normal('zo') end
function M.close_all()
  normal(run_update)
  pcall(vim.cmd, '%foldclose!')
  -- In LaTeX the sections are of interest, not the document around them.
  local body = vim.bo.filetype == 'tex' and vim.fn.search([[^\s*\\begin{document}]], 'cnw') or 0
  if body > 0 and vim.fn.foldclosed(body) == body then vim.cmd(body .. 'foldopen') end
  to_first_line()
end
function M.open_all() pcall(vim.cmd, '%foldopen!') end
return M
