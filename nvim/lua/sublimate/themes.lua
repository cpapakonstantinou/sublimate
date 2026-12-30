-- Colour themes. "View: Colour Theme" previews them as you move through the
-- list and remembers the one you pick.
local M = {}
local api = vim.api
local saved = vim.fn.stdpath('state') .. '/theme'

M.list = {
  { 'Sublimate', 'sublimate' },
  { 'Monokai Pro', 'monokai-pro' },
  { 'Monokai Pro Classic', 'monokai-pro-classic' },
  { 'Monokai Pro Machine', 'monokai-pro-machine' },
  { 'Monokai Pro Octagon', 'monokai-pro-octagon' },
  { 'Monokai Pro Ristretto', 'monokai-pro-ristretto' },
  { 'Monokai Pro Spectrum', 'monokai-pro-spectrum' },
  { 'Monokai Pro Light', 'monokai-pro-light' },
}

-- Parts of Sublimate that other themes do not know about, or that are hard to
-- see in them.
local function fill()
  local function get(name) return api.nvim_get_hl(0, { name = name, link = false }) end
  local function set(name, hl) api.nvim_set_hl(0, name, hl) end
  local normal = get('Normal')
  set('SnacksImageMath', { fg = normal.fg })
  set('Folded', { bg = get('CursorLine').bg })
  set('FoldColumn', { fg = get('LineNr').fg })
  if vim.g.colors_name == 'sublimate' then return end

  -- Lists and the file tree: one background, readable names, a visible row.
  local side, dim = get('SnacksPickerTree').bg or normal.bg, get('NormalFloat').fg
  local row, accent = get('NormalFloat').bg, get('DiagnosticError').fg
  for name, hl in pairs(api.nvim_get_hl(0, {})) do
    if name:find('^SnacksPicker') and hl.bg then
      hl.bg = nil
      set(name, hl)
    end
  end
  set('NormalFloat', { fg = normal.fg, bg = side })
  set('FloatBorder', { fg = dim, bg = side })
  set('SnacksPicker', { fg = normal.fg, bg = side })
  set('SnacksPickerBorder', { fg = dim, bg = side })
  set('SnacksPickerTree', { fg = row })
  set('SnacksPickerListCursorLine', { bg = row })

  -- Tabs: the current one stands out, a changed file is orange.
  local changed = get('DiagnosticWarn').fg
  for state, hl in pairs({
    Current = { fg = normal.fg, bg = normal.bg, bold = true, underline = true, sp = accent },
    Visible = { fg = normal.fg, bg = normal.bg },
    Hidden = { fg = dim, bg = side },
  }) do
    set('MiniTabline' .. state, hl)
    set('MiniTablineModified' .. state, vim.tbl_extend('force', hl, { fg = changed }))
  end
  set('MiniTablineFill', { bg = side })

  set('SublimateMatch', { link = 'Visual' })
  set('MCursor', { reverse = true })
  set('CsvViewDelimiter', { link = 'NonText' })
  set('CsvViewHeaderLine', { bold = true, underline = true })
  local n = 0
  for _, fg in ipairs({ accent, changed, get('String').fg, get('Function').fg, get('DiagnosticInfo').fg, get('Number').fg, normal.fg, dim, accent }) do
    set('CsvViewCol' .. n, { fg = fg })
    n = n + 1
  end
end

-- Some themes announce themselves twice while loading. fill() reads the theme's
-- own colours, so it must run once, after the last of them.
local loading = false
api.nvim_create_autocmd('ColorScheme', { callback = function() if not loading then fill() end end })

M.current = 'sublimate'
local function apply(name)
  vim.o.background = name:find('light') and 'light' or 'dark'
  loading = true
  local ok, err = pcall(vim.cmd.colorscheme, name)
  loading = false
  if ok then fill() end
  if not ok then vim.notify('theme: ' .. name .. ': ' .. err, vim.log.levels.ERROR) end
  if ok then M.current = name end
  return ok
end

-- Equations are pictures in the theme's text colour, so draw them again.
local function redraw_equations()
  for _, b in ipairs(api.nvim_list_bufs()) do
    local ft = vim.bo[b].filetype
    if api.nvim_buf_is_loaded(b) and (ft == 'tex' or ft == 'markdown') then
      pcall(api.nvim_exec_autocmds, 'BufWritePost', { buffer = b, group = 'snacks.image.inline.' .. b })
    end
  end
end

function M.set(name)
  if apply(name) then
    vim.fn.mkdir(vim.fs.dirname(saved), 'p')
    vim.fn.writefile({ name }, saved)
    redraw_equations()
  end
end

function M.start()
  local name = vim.fn.filereadable(saved) == 1 and vim.fn.readfile(saved)[1] or 'sublimate'
  if name == 'sublimate' or not apply(name) then apply('sublimate') end
end

function M.pick()
  local before, chosen = M.current, false
  local items = {}
  for i, t in ipairs(M.list) do items[i] = { text = t[1], theme = t[2], idx = i } end
  Snacks.picker.pick({
    title = 'Colour Theme',
    items = items,
    layout = { preset = 'select' },
    format = function(i) return { { i.text }, { i.theme == before and '   in use' or '', 'Comment' } } end,
    on_show = function(p)
      for i, t in ipairs(M.list) do if t[2] == before then p.list:view(i) end end
    end,
    on_change = function(_, i) if i and M.current ~= i.theme then vim.schedule(function() if not chosen then apply(i.theme) end end) end end,
    confirm = function(p, i)
      chosen = true
      p:close()
      if i then M.set(i.theme) end
    end,
    on_close = function()
      if not chosen then
        chosen = true
        vim.schedule(function() if M.current ~= before then apply(before) end end)
      end
    end,
  })
end

return M
