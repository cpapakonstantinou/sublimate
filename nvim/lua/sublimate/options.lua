local o = vim.opt
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1
o.termguicolors = true
o.number = true
o.cursorline = true
o.signcolumn = 'no'
o.mouse = 'a'
o.mousemodel = 'extend'
o.scrolloff = 3
o.wrap = true
o.linebreak = true
o.breakindent = true
o.whichwrap:append('<,>,[,]')
o.virtualedit = 'onemore'
o.expandtab = true
o.shiftwidth = 4
o.tabstop = 4
o.softtabstop = 4
o.smartindent = true
o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.undofile = true
o.swapfile = false
o.autoread = true
o.confirm = true
o.hidden = true
o.laststatus = 3
o.showmode = false
o.showcmd = false
o.shortmess:append('IcC')
o.guicursor = 'n-c-sm:block,i-ci-ve-v:ver25,r-cr-o:hor20'
o.fillchars = { eob = ' ', vert = '│' }
o.updatetime = 300
-- Shift+arrows and the mouse select text, and typing replaces the selection.
o.keymodel = 'startsel,stopsel'
o.selectmode = 'mouse,key'
o.selection = 'exclusive'
-- Suggest words from open files while typing. Tab accepts.
-- Only typing brings the list up. Left on all the time, it would also open when
-- the cursor merely lands at the end of a word.
vim.api.nvim_create_autocmd('InsertCharPre', { callback = function(ev)
  vim.bo[ev.buf].autocomplete = vim.bo[ev.buf].buftype == '' and not require('sublimate.cursors').active()
end })
vim.api.nvim_create_autocmd({ 'InsertEnter', 'InsertLeave' }, { callback = function(ev) vim.bo[ev.buf].autocomplete = false end })
o.complete = '.,w,b'
o.completeopt = 'menuone,noselect,popup'
o.pumheight = 8

-- Over SSH, copying reaches your computer's clipboard through the terminal.
-- Pasting that way would let any program on the other side read your clipboard,
-- so Ctrl+V pastes what was copied here and the terminal's own paste key
-- (Ctrl+Shift+V) pastes from your computer.
if vim.env.SSH_CONNECTION or vim.env.SSH_TTY then
  local copied = { ['+'] = { {}, 'v' }, ['*'] = { {}, 'v' } }
  local function copy(reg)
    local send = require('vim.ui.clipboard.osc52').copy(reg)
    return function(lines, kind)
      copied[reg] = { lines, kind }
      send(lines)
    end
  end
  local function paste(reg) return function() return copied[reg] end end
  vim.g.clipboard = { name = 'terminal', copy = { ['+'] = copy('+'), ['*'] = copy('*') }, paste = { ['+'] = paste('+'), ['*'] = paste('*') } }
end

-- Set by the sublimate command when the terminal passes on every shortcut.
vim.g.all_keys = vim.env.SUBLIMATE_KEYS == '1' or vim.env.KITTY_WINDOW_ID ~= nil
vim.g.plain_icons = vim.env.SUBLIMATE_ICONS == '0'

function _G.SublimateStatus()
  local buf = vim.api.nvim_win_get_buf(vim.g.statusline_winid or 0)
  local b = vim.bo[buf]
  if b.buftype == 'terminal' then return ' Terminal   Alt+Shift+arrows leave it   Ctrl+Shift+` hides it' end
  if b.filetype:find('^snacks_') then return '' end
  local page = vim.b[buf].sublimate_status
  if page then return ' ' .. page .. '%=' .. 'Esc or q closes ' end
  local cursors = require('sublimate.cursors').count()
  local left = cursors > 1 and (cursors .. ' cursors') or 'Line %{line(".")}, Column %c'
  local indent = b.expandtab and ('Spaces: ' .. b.shiftwidth) or ('Tab Size: ' .. b.tabstop)
  local ok, words = pcall(function() return require('sublimate.words').status() end)
  return (' %s%s%%=%s%s%s    %s '):format(vim.g.vim_mode and 'VIM MODE  ' or '', left, vim.g.all_keys and '' or 'F1 Commands    ', ok and words or '', indent,
    b.filetype == '' and 'Plain Text' or b.filetype)
end
o.statusline = '%!v:lua.SublimateStatus()'

vim.cmd.colorscheme('sublimate')
