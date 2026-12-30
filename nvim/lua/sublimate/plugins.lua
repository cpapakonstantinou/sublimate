require('monokai-pro').setup({ devicons = false })
require('sublimate.themes').start()

-- Tree, finder and inline images -------------------------------------------
-- The side bar comes with one-letter Vim shortcuts such as d for delete. They
-- are switched off so that a stray key press cannot change your files.
local tree_keys = {
  ['<Esc>'] = 'focus_editor',
  ['<CR>'] = 'confirm',
  ['<Right>'] = 'confirm',
  ['<Left>'] = 'explorer_close',
  ['<LeftRelease>'] = { 'confirm', mode = { 'n', 'i' } },
  ['<2-LeftMouse>'] = false,
  ['<F2>'] = 'explorer_rename',
  ['<Del>'] = 'explorer_del',
  ['<C-n>'] = 'explorer_add',
  ['<C-c>'] = 'explorer_yank',
  ['<C-v>'] = 'explorer_paste',
  ['<BS>'] = 'explorer_up',
  ['<F5>'] = 'explorer_update',
}
local mine = {}
for k in pairs(tree_keys) do mine[k:lower()] = true end
local function off(defaults)
  for k in pairs(defaults) do
    local special = k:find('^<') and not k:lower():find('^<[ac]%-') and k ~= '<leader>/'
    if not special and not mine[k:lower()] then tree_keys[k] = false end
  end
end
off(require('snacks.picker.config.defaults').defaults.win.list.keys)
off(require('snacks.picker.config.sources').explorer.win.list.keys)

-- Fonts in other terminals often lack the icons, so there are plain ones too.
local plain = vim.g.plain_icons
require('snacks').setup({
  explorer = { replace_netrw = false },
  input = { enabled = true, icon = plain and '> ' or nil },
  notifier = { enabled = true, icons = plain and { error = '!', warn = '!', info = 'i', debug = '-', trace = '-' } or nil },
  bigfile = { enabled = true },
  image = {
    -- PDFs are left out here because sublimate.preview has a paged viewer.
    formats = { 'png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp', 'tiff', 'avif' },
    doc = { inline = true, float = false, max_width = 70, max_height = 20 },
    math = { latex = { font_size = 'large' } },
  },
  picker = {
    ui_select = true,
    prompt = plain and '> ' or nil,
    icons = plain and { files = { dir = '+ ', dir_open = '- ', file = '  ' } } or nil,
    win = { input = { keys = { ['<Esc>'] = { 'close', mode = { 'n', 'i' } } } } },
    sources = {
      files = { hidden = true, layout = { preset = 'select' } },
      explorer = {
        hidden = true,
        layout = { preset = 'sidebar', preview = false, hidden = { 'input' }, layout = { width = 30, min_width = 24 } },
        win = { list = { keys = tree_keys } },
        actions = { focus_editor = function() require('sublimate.panes').focus(1) end },
      },
    },
  },
})

-- Tabs, icons, auto-closing brackets ----------------------------------------
require('mini.icons').setup({ style = vim.g.plain_icons and 'ascii' or 'glyph' })
MiniIcons.mock_nvim_web_devicons()
require('mini.tabline').setup()
require('mini.pairs').setup()

-- CSV: every column gets a colour, and Ctrl+Shift+B lines the columns up ----------
require('csvview').setup({ view = { display_mode = 'border', header_lnum = true } })

-- Markdown is drawn formatted in place; the line you are on stays plain text --
require('render-markdown').setup({
  render_modes = true,
  latex = { enabled = false }, -- equations are drawn as images instead
  sign = { enabled = false },
  heading = { width = 'block', min_width = 60, icons = plain and {} or nil },
  code = { width = 'block', min_width = 60 },
  checkbox = plain and { unchecked = { icon = '[ ] ' }, checked = { icon = '[x] ' } } or nil,
  link = { enabled = not plain },
})

-- Syntax highlighting ---------------------------------------------------------
local M = {}
M.languages = { 'awk', 'bash', 'bibtex', 'c', 'cpp', 'css', 'csv', 'dot', 'gnuplot', 'go', 'html', 'javascript', 'json', 'latex', 'make', 'python',
  'rust', 'toml', 'typescript', 'xml', 'yaml' }

-- Run by libexec/build. Downloads only what is missing, damaged or another version.
function M.install()
  local ts = require('nvim-treesitter')
  -- init.lua adds missing plugins but leaves one at an older version alone.
  local old = {}
  for _, p in ipairs(vim.pack.get()) do
    if p.active and p.rev ~= p.spec.version then old[#old + 1] = p.spec.name end
  end
  if #old > 0 then
    vim.pack.update(old, { force = true })
    if vim.list_contains(old, 'nvim-treesitter') then ts.update(M.languages):wait(600000) end
  end
  local broken = {}
  for _, l in ipairs(M.languages) do
    if not pcall(vim.treesitter.language.inspect, l) then broken[#broken + 1] = l end
  end
  if #broken > 0 then ts.install(broken, { force = true }):wait(600000) end
  ts.install(M.languages):wait(600000) -- those without highlighting rules
end

-- Run by libexec/build: says what is wrong, or nothing.
function M.test()
  local wrong = {}
  for _, p in ipairs(vim.pack.get()) do
    if p.active and p.rev ~= p.spec.version then wrong[#wrong + 1] = p.spec.name .. ': wrong version' end
  end
  for _, l in ipairs(M.languages) do
    local ok, err = pcall(vim.treesitter.language.inspect, l)
    if ok then ok, err = pcall(vim.treesitter.query.get, l, 'highlights') end
    if not ok then wrong[#wrong + 1] = l .. ': ' .. tostring(err) end
  end
  if #wrong > 0 then io.stderr:write(table.concat(wrong, '\n'), '\n') end
end

vim.filetype.add({ extension = {
  tex = 'tex', svg = 'svg', snippets = 'snippets', ['sublime-snippet'] = 'xml',
  gp = 'gnuplot', plt = 'gnuplot', gpi = 'gnuplot', gnuplot = 'gnuplot',
  puml = 'plantuml', plantuml = 'plantuml', pu = 'plantuml', iuml = 'plantuml', wsd = 'plantuml',
} })
vim.api.nvim_create_autocmd('FileType', { callback = function(ev)
  local marks = { plantuml = "' %s", gnuplot = '# %s', awk = '# %s', dot = '// %s', snippets = '# %s' }
  if marks[ev.match] then vim.bo[ev.buf].commentstring = marks[ev.match] end
  if ev.match == 'snippets' then vim.bo[ev.buf].expandtab = false end
end })
vim.g.tex_flavor = 'latex'
vim.treesitter.language.register('latex', { 'tex', 'plaintex' })
vim.treesitter.language.register('xml', { 'svg' })
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev) pcall(vim.treesitter.start, ev.buf) end,
})
return M
