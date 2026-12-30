-- Files are always ready to type in. Vim's normal mode is off unless you turn
-- it on with the command "Toggle Vim Mode".
local api = vim.api

-- Leaving a window while typing moves Vim's cursor one step back, so opening
-- and closing the palette would drift. Remember the place and put it back.
api.nvim_create_autocmd('WinLeave', { callback = function()
  if vim.bo.buftype == '' and api.nvim_get_mode().mode:find('^i') then
    vim.w.sublimate_cursor = api.nvim_win_get_cursor(0)
  end
end })
local function restore()
  local was, now = vim.w.sublimate_cursor, api.nvim_win_get_cursor(0)
  vim.w.sublimate_cursor = nil
  if was and was[1] == now[1] and was[2] > now[2] and was[2] - now[2] <= 4
    and vim.fn.strchars(api.nvim_get_current_line():sub(now[2] + 1, was[2])) == 1 then
    api.nvim_win_set_cursor(0, was)
  end
end

local function ready()
  if vim.g.vim_mode then return end
  local mode = api.nvim_get_mode().mode
  if vim.bo.buftype == '' and vim.bo.modifiable then
    if mode == 'n' then vim.cmd.startinsert() end
    if mode == 'n' or mode == 'i' then restore() end
  elseif mode == 'i' and (vim.bo.buftype == 'nofile' or vim.bo.filetype == 'image') and not vim.bo.modifiable then
    vim.cmd.stopinsert()
  end
end
api.nvim_create_autocmd({ 'BufEnter', 'WinEnter', 'VimEnter', 'CmdlineLeave' }, { callback = function() vim.schedule(ready) end })
-- Anything that ends in normal mode inside a file goes back to typing.
api.nvim_create_autocmd('ModeChanged', {
  pattern = '*:n',
  callback = function() vim.defer_fn(function() if vim.fn.state('mo') == '' then ready() end end, 30) end,
})

-- Undo in word-sized steps instead of one whole typing session.
for _, k in ipairs({ '<Space>', '<CR>' }) do
  if k == '<Space>' then vim.keymap.set('i', k, ' <C-g>u') end
end
api.nvim_create_autocmd('FileChangedShellPost', { callback = function() vim.notify('file changed on disk: reloaded') end })
api.nvim_create_autocmd({ 'FocusGained', 'BufEnter' }, { callback = function() if vim.bo.buftype == '' then vim.cmd.checktime() end end })
