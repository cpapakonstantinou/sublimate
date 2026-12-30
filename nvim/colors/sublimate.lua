-- Monokai-like colours.
vim.cmd.highlight('clear')
vim.o.background = 'dark'
vim.g.colors_name = 'sublimate'
local c = { bg = '#272822', side = '#1e1f1c', line = '#32332b', sel = '#49483e', fg = '#f8f8f2', dim = '#90918b',
  com = '#88846f', red = '#f92672', green = '#a6e22e', yellow = '#e6db74', blue = '#66d9ef', purple = '#ae81ff', orange = '#fd971f' }
local function hl(t) for k, v in pairs(t) do vim.api.nvim_set_hl(0, k, type(v) == 'string' and { link = v } or v) end end
hl {
  Normal = { fg = c.fg, bg = c.bg }, NormalFloat = { fg = c.fg, bg = c.side }, FloatBorder = { fg = c.sel, bg = c.side },
  FloatTitle = { fg = c.yellow, bg = c.side }, LineNr = { fg = c.dim }, CursorLineNr = { fg = c.fg, bg = c.line },
  CursorLine = { bg = c.line }, Visual = { bg = '#5a5947' }, Search = { fg = c.bg, bg = c.yellow }, CurSearch = { fg = c.bg, bg = c.orange },
  IncSearch = 'CurSearch', WinSeparator = { fg = c.sel }, StatusLine = { fg = '#c8c8c0', bg = c.side }, StatusLineNC = 'StatusLine',
  Pmenu = { fg = c.fg, bg = c.side }, PmenuSel = { bg = c.sel }, MatchParen = { underline = true, bold = true, sp = c.yellow },
  NonText = { fg = '#5b5c52' }, Directory = { fg = c.blue }, Title = { fg = c.green, bold = true },
  ErrorMsg = { fg = c.red }, WarningMsg = { fg = c.orange }, Question = { fg = c.green }, MsgArea = { fg = c.fg },
  MCursor = { fg = c.bg, bg = c.fg }, SublimateMatch = 'Visual',
  Comment = { fg = c.com }, String = { fg = c.yellow }, Character = 'String', Number = { fg = c.purple }, Boolean = 'Number', Float = 'Number',
  Constant = { fg = c.purple }, Identifier = { fg = c.fg }, Function = { fg = c.green }, Statement = { fg = c.red }, Keyword = 'Statement',
  Operator = 'Statement', PreProc = { fg = c.red }, Type = { fg = c.blue, italic = true }, Special = { fg = c.blue }, Delimiter = { fg = c.fg },
  Underlined = { underline = true }, Error = { fg = c.red }, Todo = { fg = c.orange, bold = true },
  ['@variable'] = { fg = c.fg }, ['@variable.parameter'] = { fg = c.orange }, ['@property'] = { fg = c.fg }, ['@tag'] = { fg = c.red },
  ['@tag.attribute'] = { fg = c.green }, ['@markup.link'] = { fg = c.blue, underline = true }, ['@markup.raw'] = { fg = c.yellow },
  ['@markup.strong'] = { bold = true }, ['@markup.italic'] = { italic = true }, ['@function.macro'] = { fg = c.blue }, ['@module'] = { fg = c.green },
  MiniTablineCurrent = { fg = c.fg, bg = c.bg, bold = true }, MiniTablineVisible = { fg = c.fg, bg = '#34352f' }, MiniTablineHidden = { fg = c.dim, bg = c.side },
  MiniTablineModifiedCurrent = { fg = c.orange, bg = c.bg, bold = true }, MiniTablineModifiedVisible = { fg = c.orange, bg = '#34352f' },
  MiniTablineModifiedHidden = { fg = c.orange, bg = c.side }, MiniTablineFill = { bg = c.side }, TabLineFill = { bg = c.side },
  SnacksPicker = 'NormalFloat', SnacksPickerDir = { fg = c.dim }, SnacksPickerMatch = { fg = c.orange, bold = true }, SnacksPickerListCursorLine = { bg = c.sel },
  RenderMarkdownCode = { bg = c.side }, RenderMarkdownH1Bg = { bg = '#3b4a1d' }, RenderMarkdownH2Bg = { bg = '#34401f' }, RenderMarkdownH3Bg = { bg = '#2f3720' },
  CsvViewDelimiter = { fg = c.sel }, CsvViewHeaderLine = { bold = true, underline = true },
}
for i, col in ipairs { c.red, c.orange, c.yellow, c.green, c.blue, c.purple, '#fd9ac1', '#8be9c0', '#c8c8c0' } do hl { ['CsvViewCol' .. (i - 1)] = { fg = col } } end
