-- Splits, in Sublime's terms: a "group" is a window that shows a file.
local M = {}

function M.is_file(win)
  return vim.api.nvim_win_get_config(win).relative == '' and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ''
end

function M.is_group(win)
  if vim.api.nvim_win_get_config(win).relative ~= '' then return false end
  local b = vim.api.nvim_win_get_buf(win)
  return vim.bo[b].buftype == '' or vim.b[b].sublimate_preview ~= nil
end

function M.groups()
  return vim.tbl_filter(M.is_group, vim.api.nvim_tabpage_list_wins(0))
end

function M.focus(n)
  local w = M.groups()[n]
  if w then vim.api.nvim_set_current_win(w) end
end

-- Move to a window that holds a file, if we are not in one.
function M.to_group()
  if not M.is_file(0) then
    for _, w in ipairs(M.groups()) do
      if M.is_file(w) then return vim.api.nvim_set_current_win(w) end
    end
  end
end

-- shape: 'single' | 'columns' | 'rows' | 'grid'
function M.layout(shape, n)
  M.to_group()
  local keep = vim.api.nvim_get_current_win()
  for _, w in ipairs(M.groups()) do
    if w ~= keep then pcall(vim.api.nvim_win_close, w, false) end
  end
  if shape == 'columns' then
    for _ = 2, n do vim.cmd('rightbelow vsplit') end
  elseif shape == 'rows' then
    for _ = 2, n do vim.cmd('rightbelow split') end
  elseif shape == 'grid' then
    vim.cmd('rightbelow vsplit | rightbelow split')
    vim.api.nvim_set_current_win(keep)
    vim.cmd('rightbelow split')
  end
  vim.cmd('wincmd =')
  vim.api.nvim_set_current_win(keep)
end

function M.move_file_to(n)
  local target = M.groups()[n]
  if not target then return end
  local buf, from = vim.api.nvim_get_current_buf(), vim.api.nvim_get_current_win()
  if target == from then return end
  local alt = vim.fn.bufnr('#')
  vim.api.nvim_win_set_buf(target, buf)
  if alt > 0 and alt ~= buf and vim.bo[alt].buflisted then vim.api.nvim_win_set_buf(from, alt) end
  vim.api.nvim_set_current_win(target)
end

-- Every pane you can be in: files, previews, the side bar and the terminal.
local function all_panes()
  return vim.tbl_filter(function(w)
    local ft = vim.bo[vim.api.nvim_win_get_buf(w)].filetype
    if vim.api.nvim_win_get_config(w).relative ~= '' then return ft == 'snacks_picker_list' end
    return ft ~= 'snacks_layout_box'
  end, vim.api.nvim_tabpage_list_wins(0))
end

-- Alt+Shift+arrows: the nearest pane on that side.
function M.toward(dx, dy)
  local function box(w)
    local p = vim.api.nvim_win_get_position(w)
    return p[2], p[1], p[2] + vim.api.nvim_win_get_width(w), p[1] + vim.api.nvim_win_get_height(w)
  end
  local here = vim.api.nvim_get_current_win()
  local l, t, r, b = box(here)
  local row = t + math.max(0, math.min(vim.fn.winline() - 1, b - t - 1))
  local best, score
  for _, w in ipairs(all_panes()) do
    local wl, wt, wr, wb = box(w)
    local gap = dx > 0 and wl - r or dx < 0 and l - wr or dy > 0 and wt - b or t - wb
    -- Panes that are not level with the cursor count as further away.
    local off
    if dx ~= 0 then off = (row < wt and wt - row) or (row >= wb and row - wb + 1) or 0
    else off = (l >= wr and l - wr + 1) or (wl >= r and wl - r + 1) or math.abs(l - wl) / 100 end
    if w ~= here and gap >= 0 and (not score or gap + off * 10 < score) then best, score = w, gap + off * 10 end
  end
  if best then vim.api.nvim_set_current_win(best) end
end

-- F6: every pane in turn, left to right.
function M.next_pane(step)
  local wins = all_panes()
  local pos = {}
  for _, w in ipairs(wins) do pos[w] = vim.api.nvim_win_get_position(w) end
  table.sort(wins, function(a, b)
    if pos[a][2] ~= pos[b][2] then return pos[a][2] < pos[b][2] end
    return pos[a][1] < pos[b][1]
  end)
  local here = vim.api.nvim_get_current_win()
  for i, w in ipairs(wins) do
    if w == here then return vim.api.nvim_set_current_win(wins[(i - 1 + step) % #wins + 1]) end
  end
  if wins[1] then vim.api.nvim_set_current_win(wins[1]) end
end

local function listed()
  return vim.tbl_filter(function(b) return vim.bo[b].buflisted end, vim.api.nvim_list_bufs())
end

function M.tab(n)
  M.to_group()
  local b = listed()[n]
  if b then vim.api.nvim_set_current_buf(b) end
end

function M.cycle(step)
  M.to_group()
  local bufs, cur = listed(), vim.api.nvim_get_current_buf()
  if #bufs == 0 then return end
  local i = 1
  for k, b in ipairs(bufs) do if b == cur then i = k end end
  vim.api.nvim_set_current_buf(bufs[(i - 1 + step) % #bufs + 1])
end

function M.move_file(step)
  local g, here = vim.tbl_filter(M.is_file, vim.api.nvim_tabpage_list_wins(0)), vim.api.nvim_get_current_win()
  for i, w in ipairs(g) do
    if w == here and #g > 1 then
      local target = g[(i - 1 + step) % #g + 1]
      for n, x in ipairs(M.groups()) do if x == target then return M.move_file_to(n) end end
    end
  end
end

-- Closed files, for Ctrl+Shift+T
local closed = {}
vim.api.nvim_create_autocmd('BufDelete', {
  callback = function(ev)
    if vim.bo[ev.buf].buftype == '' and ev.file ~= '' then table.insert(closed, vim.fn.fnamemodify(ev.file, ':p')) end
  end,
})
function M.reopen()
  local f = table.remove(closed)
  if f then M.to_group(); vim.cmd.edit(vim.fn.fnameescape(f)) end
end

function M.close_tab()
  if vim.b.sublimate_preview and not vim.bo.buflisted then return vim.api.nvim_win_close(0, true) end
  if M.is_file(0) then Snacks.bufdelete() else M.to_group() end
end

return M
