-- Previews in a pane beside the file: PDF, SVG and compiled LaTeX.
-- An SVG is first turned into a PDF, so all three share one zoomable viewer.
local M = {}
local api = vim.api
local cache = vim.fn.stdpath('cache') .. '/sublimate'
pcall(vim.fn.mkdir, cache, 'p') -- two windows may start at the same moment
local views = {} -- buffer -> view

local function fail(msg) vim.notify('preview: ' .. msg, vim.log.levels.ERROR, { timeout = 8000 }) end

local function run(cmd, opts, done)
  if vim.fn.executable(cmd[1]) == 0 then return fail(cmd[1] .. ': not found') end
  vim.system(cmd, opts, vim.schedule_wrap(done))
end

local function pane_size(win)
  local t = Snacks.image.terminal.size()
  local cols, rows = api.nvim_win_get_width(win), api.nvim_win_get_height(win)
  return math.floor(cols * t.cell_width), math.floor(rows * t.cell_height)
end

local function status(v)
  local name = vim.fn.fnamemodify(v.title, ':t')
  local page = v.pages > 1 and ('   Page %d of %d'):format(v.page, v.pages) or ''
  vim.b[v.buf].sublimate_status = ('%s%s   %d%%%%   arrows scroll, + - zoom, 0 fits%s'):format(name, page,
    math.floor(v.zoom * 100 + 0.5), v.pages > 1 and ', PgUp PgDn pages' or '')
  vim.cmd.redrawstatus()
end

local function draw(v)
  if v.busy then v.again = true; return end
  local win = vim.fn.bufwinid(v.buf)
  if win == -1 or not v.pw then return end
  v.busy = true
  local W, H = pane_size(win)
  local dpi = math.min(W / v.pw, H / v.ph) * 72 * v.zoom
  local w, h = math.floor(v.pw * dpi / 72), math.floor(v.ph * dpi / 72)
  v.max_x, v.max_y = math.max(0, w - W), math.max(0, h - H)
  if v.bottom then v.y = v.max_y; v.bottom = nil end
  v.x = v.x and math.max(0, math.min(v.x, v.max_x)) or math.floor(v.max_x / 2)
  v.y = math.max(0, math.min(v.y, v.max_y))
  v.H, v.W = H, W
  v.n = v.n + 1
  local out = ('%s/%d-%d-%d'):format(cache, vim.fn.getpid(), v.buf, v.n)
  local cmd = { 'pdftoppm', '-png', '-singlefile', '-r', ('%.2f'):format(dpi), '-f', v.page, '-l', v.page,
    '-x', v.x, '-y', v.y, '-W', math.min(w, W), '-H', math.min(h, H), v.pdf, out }
  if v.raster then
    local k = v.pw / w -- picture pixels for each screen pixel
    local cw, ch = math.min(w, W), math.min(h, H)
    cmd = { 'magick', v.raster .. '[0]', '-crop', ('%dx%d+%d+%d'):format(math.ceil(cw * k), math.ceil(ch * k), v.x * k, v.y * k),
      '+repage', '-resize', cw .. 'x' .. ch .. '!', out .. '.png' }
  end
  run(cmd, {}, function(r)
    v.busy = false
    if not api.nvim_buf_is_valid(v.buf) then return end
    if r.code ~= 0 then return fail(v.title .. ': rendering failed\n' .. r.stderr) end
    local old, old_file = v.placement, v.file
    v.file = out .. '.png'
    v.placement = Snacks.image.placement.new(v.buf, v.file, { conceal = true, auto_resize = true })
    -- Size the picture by its pixels, not by the resolution stored in the file.
    local state = v.placement.state
    v.placement.state = function(self)
      self.img.info = nil
      vim.schedule(function() if api.nvim_buf_is_valid(v.buf) then vim.bo[v.buf].modified = false end end)
      return state(self)
    end
    if old then old:close() end
    if old_file then os.remove(old_file) end
    status(v)
    if v.again then v.again = nil; draw(v) end
  end)
end

local function load_pdf(v, pdf)
  run({ 'pdfinfo', '-f', v.page, '-l', v.page, pdf }, { text = true }, function(r)
    if r.code ~= 0 then return fail(v.title .. ': invalid PDF\n' .. r.stderr) end
    v.pdf, v.raster = pdf, nil
    v.pages = tonumber(r.stdout:match('Pages:%s*(%d+)')) or 1
    local w, h = r.stdout:match('size:%s*([%d.]+) x ([%d.]+)')
    local rot = tonumber(r.stdout:match('rot:%s*(%d+)')) or 0
    v.pw, v.ph = tonumber(w), tonumber(h)
    if rot % 180 == 90 then v.pw, v.ph = v.ph, v.pw end
    if v.page > v.pages then v.page = v.pages; return load_pdf(v, pdf) end
    draw(v)
  end)
end

local function turn(v, step, bottom)
  local p = v.page + step
  if p < 1 or p > v.pages then return end
  v.page, v.y, v.bottom = p, 0, bottom
  load_pdf(v, v.pdf)
end

local function scroll(v, dy)
  if dy > 0 and v.y >= v.max_y then return turn(v, 1) end
  if dy < 0 and v.y <= 0 then return turn(v, -1, true) end
  v.y = v.y + dy * v.H
  v.y = math.floor(v.y)
  draw(v)
end

local function zoom(v, f)
  local new = f and math.max(1, math.min(v.zoom * f, 8)) or 1
  local k = new / v.zoom
  v.y = math.floor((v.y + v.H / 2) * k - v.H / 2)
  v.x = v.x and math.floor((v.x + v.W / 2) * k - v.W / 2)
  if new == 1 then v.x = nil end
  v.zoom = new
  draw(v)
end

local function make_view(buf, title)
  local v = { buf = buf, title = title, page = 1, pages = 1, zoom = 1, y = 0, n = 0 }
  views[buf] = v
  if not vim.bo[buf].buflisted then vim.bo[buf].buftype = 'nofile' end
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = 'image'
  vim.bo[buf].modifiable = false
  vim.b[buf].sublimate_preview = title
  local function map(keys, fn)
    for _, k in ipairs(keys) do vim.keymap.set('n', k, function() if v.max_y then fn() end end, { buffer = buf, nowait = true }) end
  end
  map({ '<Down>', '<ScrollWheelDown>', 'j' }, function() scroll(v, 0.15) end)
  map({ '<Up>', '<ScrollWheelUp>', 'k' }, function() scroll(v, -0.15) end)
  map({ '<Space>' }, function() scroll(v, 0.9) end)
  map({ '<Right>', 'l' }, function() v.x = v.x + math.floor(v.W * 0.15); draw(v) end)
  map({ '<Left>', 'h' }, function() v.x = v.x - math.floor(v.W * 0.15); draw(v) end)
  map({ '<PageDown>' }, function() turn(v, 1) end)
  map({ '<PageUp>' }, function() turn(v, -1) end)
  map({ '+', '=', '<C-ScrollWheelUp>' }, function() zoom(v, 1.25) end)
  map({ '-', '<C-ScrollWheelDown>' }, function() zoom(v, 0.8) end)
  map({ '0' }, function() zoom(v) end)
  for _, k in ipairs({ 'q', '<Esc>' }) do
    vim.keymap.set('n', k, function()
      if vim.bo[buf].buflisted then Snacks.bufdelete(buf) else api.nvim_win_close(0, true) end
    end, { buffer = buf, nowait = true })
  end
  api.nvim_create_autocmd('BufWipeout', { buffer = buf, callback = function()
    if v.file then os.remove(v.file) end
    views[buf] = nil
  end })
  return v
end

local function window_options(win)
  vim.w[win].sublimate_pane = true
  for k, o in pairs({ number = false, cursorline = false, wrap = false, list = false, statuscolumn = '', foldcolumn = '0' }) do
    api.nvim_set_option_value(k, o, { win = win, scope = 'local' })
  end
end

-- The preview pane for a source file, made on first use.
local function side_view(source)
  for _, v in pairs(views) do
    if v.source == source and vim.fn.bufwinid(v.buf) ~= -1 then return v end
  end
  local from = api.nvim_get_current_win()
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  local win = api.nvim_open_win(buf, false, { split = 'right', win = from })
  window_options(win)
  local v = make_view(buf, source)
  v.source = source
  return v
end

function M.is_open(source)
  for _, v in pairs(views) do
    if v.source == source and vim.fn.bufwinid(v.buf) ~= -1 then return v end
  end
end

-- Showing a result in the pane beside its source --------------------------------
local function program(name)
  -- Our own bin/magick is always there, so look past it.
  for _, dir in ipairs(vim.split(vim.env.PATH, ':')) do
    local p = dir .. '/' .. name
    if dir ~= require('sublimate.paths').shipped .. '/bin' and vim.fn.executable(p) == 1 then return true end
  end
  return false
end
local function has_magick() return program('magick') or program('convert') end

local function temp(file, ext) return cache .. '/' .. vim.fn.sha256(file):sub(1, 12) .. ext end

local function show_raster(file, picture)
  run({ 'magick', 'identify', '-format', '%w %h\n', picture .. '[0]' }, { text = true }, function(r)
    local w, h = (r.stdout or ''):match('(%d+) (%d+)')
    if not w then return fail('unreadable image\n' .. r.stderr) end
    local v = side_view(file)
    v.pdf, v.raster, v.page, v.pages, v.pw, v.ph = nil, picture, 1, 1, tonumber(w), tonumber(h)
    draw(v)
  end)
end

local function show_svg(file, svg)
  if program('rsvg-convert') then
    local pdf = temp(file, '.pdf')
    run({ 'rsvg-convert', '-f', 'pdf', '-o', pdf, svg }, { text = true }, function(r)
      if r.code ~= 0 then return fail('SVG error\n' .. r.stderr) end
      load_pdf(side_view(file), pdf)
    end)
  elseif has_magick() then
    -- Drawn at three times its size, so that zooming in stays readable.
    local png = temp(file, '.svg.png')
    -- Some builds of ImageMagick call rsvg-convert themselves. When that
    -- fails, msvg: picks the simpler renderer that is built in.
    local function try(source, on_error)
      run({ 'magick', '-background', 'white', '-density', '288', source, '-flatten', png }, { text = true }, function(r)
        if r.code == 0 then show_raster(file, png) else on_error(r) end
      end)
    end
    try(svg, function()
      try('msvg:' .. svg, function(r)
        fail('ImageMagick: SVG rendering failed; rsvg-convert recommended\n' .. r.stderr)
      end)
    end)
  else
    fail('rsvg-convert, magick: not found')
  end
end

-- Shows a finished picture, whatever kind it turned out to be.
local function show(file, result)
  local f = io.open(result, 'rb')
  local head = f and f:read(256) or ''
  if f then f:close() end
  if head:find('^%%PDF') then load_pdf(side_view(file), result)
  elseif head:find('^%%!') then fail('PostScript output unsupported; use pdf, svg or png')
  elseif head:find('^\137PNG') or head:find('^\255\216') or head:find('^GIF8') then show_raster(file, result)
  elseif head:find('<svg') or head:find('<%?xml') then show_svg(file, result)
  else fail(vim.fs.basename(file) .. ': no output') end
end

function M.svg(file) show_svg(file, file) end

-- Diagrams and plots ------------------------------------------------------------
local LIMIT = 60000 -- give up on a script after a minute

local function failed(what, r)
  if r.code == 0 then return false end
  local text = vim.trim((r.stderr or '') .. '\n' .. (r.signal == 15 and 'timeout after 60 s' or ''))
  fail(what .. '\n' .. text)
  return true
end

function M.dot(file)
  local pdf = temp(file, '.pdf')
  run({ 'dot', '-Tpdf', '-o', pdf, file }, { cwd = vim.fs.dirname(file), text = true, timeout = LIMIT }, function(r)
    if not failed('dot: failed', r) then show(file, pdf) end
  end)
end

function M.plantuml(file)
  local svg = program('rsvg-convert')
  local out = temp(file, svg and '.svg' or '.png')
  local text = table.concat(vim.fn.readfile(file), '\n')
  run({ 'plantuml', svg and '-tsvg' or '-tpng', '-charset', 'UTF-8', '-pipe' }, {
    cwd = vim.fs.dirname(file), stdin = text, timeout = LIMIT, env = { JAVA_TOOL_OPTIONS = '-Djava.awt.headless=true' },
  }, function(r)
    r.stderr = (r.stderr or ''):gsub('Picked up [^\n]*\n?', '')
    if failed('plantuml: failed', r) then return end
    local f = assert(io.open(out, 'wb'))
    f:write(r.stdout)
    f:close()
    show(file, out)
  end)
end

-- A script that sets its own terminal and output is left to do so, and the
-- file it wrote is shown. Otherwise the plot goes straight to the preview.
function M.gnuplot(file)
  local out, dir, started = temp(file, '.plot'), vim.fs.dirname(file), os.time()
  os.remove(out)
  run({ 'gnuplot', '-e', "set terminal pdfcairo size 16cm,10cm; set output '" .. out .. "'", file },
    { cwd = dir, text = true, timeout = LIMIT }, function(r)
      if failed('gnuplot: failed', r) then return end
      local own
      for _, l in ipairs(vim.fn.readfile(file)) do
        local name = l:match('^%s*set%s+ou?t?p?u?t?%s+["\']([^"\']+)["\']')
        if name then own = vim.fs.normalize(name:find('^[/~]') and name or vim.fs.joinpath(dir, name)) end
      end
      local st = own and vim.uv.fs_stat(own)
      if st and st.mtime.sec >= started then return show(file, own) end
      st = vim.uv.fs_stat(out)
      if st and st.size > 0 then return show(file, out) end
      fail('script produced no displayable output')
    end)
end

-- LaTeX -----------------------------------------------------------------------
local building = {}

local function tex_root(file)
  for _, l in ipairs(api.nvim_buf_get_lines(vim.fn.bufadd(file), 0, 10, false)) do
    local root = l:match('^%%%s*!%s*[Tt][Ee][Xx]%s+root%s*=%s*(.-)%s*$')
    if root then return vim.fs.normalize(vim.fs.joinpath(vim.fs.dirname(file), root)) end
  end
  return file
end

local function show_errors(root, log)
  local items = {}
  for f, l, msg in log:gmatch('\n([^\n:]+):(%d+): ([^\n]+)') do
    if not msg:find('^%s*==>') then items[#items + 1] = { filename = vim.fs.joinpath(vim.fs.dirname(root), f), lnum = tonumber(l), text = msg, type = 'E' } end
  end
  if #items == 0 then return fail('latex: failed\n' .. log:sub(-600)) end
  vim.fn.setqflist({}, ' ', { title = 'LaTeX', items = items })
  vim.cmd('botright copen ' .. math.min(#items + 1, 8) .. ' | setlocal nobuflisted | wincmd p')
  fail(('latex: line %d: %s'):format(items[1].lnum, items[1].text))
end

function M.tex(file)
  local root = tex_root(file)
  if building[root] then building[root] = 'again'; return end
  local dir, stem = vim.fs.dirname(root), vim.fn.fnamemodify(root, ':t:r')
  local aux = cache .. '/tex-' .. vim.fn.sha256(root):sub(1, 12)
  vim.fn.mkdir(aux, 'p')
  local name = vim.fs.basename(root)
  local flags = { '-interaction=nonstopmode', '-halt-on-error', '-file-line-error' }
  local cmd, passes
  if vim.fn.executable('latexmk') == 1 then
    cmd = vim.list_extend({ 'latexmk', '-pdf', '-auxdir=' .. aux, '-outdir=' .. aux }, flags)
  elseif vim.fn.executable('tectonic') == 1 then
    cmd = { 'tectonic', '--outdir', aux }
  elseif vim.fn.executable('pdflatex') == 1 then
    cmd, passes = vim.list_extend({ 'pdflatex', '-output-directory=' .. aux }, flags), 2
  else
    return fail('latexmk, tectonic, pdflatex: not found')
  end
  cmd[#cmd + 1] = name
  building[root] = 'busy'
  local function step(left)
    run(cmd, { cwd = dir, text = true }, function(r)
      if r.code == 0 and left > 1 then return step(left - 1) end
      local again = building[root] == 'again'
      building[root] = nil
      if r.code ~= 0 then
        show_errors(root, '\n' .. r.stdout .. '\n' .. r.stderr)
      else
        if vim.fn.getqflist({ title = 0 }).title == 'LaTeX' then vim.cmd.cclose() end
        load_pdf(side_view(file), aux .. '/' .. stem .. '.pdf')
      end
      if again then M.tex(file) end
    end)
  end
  step(passes or 1)
end

function M.export_pdf()
  local file = api.nvim_buf_get_name(0)
  local v = M.is_open(file)
  if not v then return vim.notify('preview: not open') end
  if not v.pdf then return vim.notify('preview: not a PDF') end
  local target = vim.fn.fnamemodify(file, ':r') .. '.pdf'
  if vim.uv.fs_stat(target) and vim.fn.confirm('Replace ' .. vim.fs.basename(target) .. '?', '&Yes\n&No', 2) ~= 1 then return end
  vim.uv.fs_copyfile(v.pdf, target)
  vim.notify('wrote ' .. target)
end

local builders = { svg = M.svg, tex = M.tex, plaintex = M.tex, dot = M.dot, gnuplot = M.gnuplot, plantuml = M.plantuml }

-- Ctrl+Shift+B ------------------------------------------------------------------------
function M.toggle()
  local file, ft = api.nvim_buf_get_name(0), vim.bo.filetype
  if vim.b.sublimate_preview then return end
  if ft == 'csv' or ft == 'tsv' then return vim.cmd.CsvViewToggle() end
  if ft == 'markdown' then
    local win = api.nvim_get_current_win()
    require('render-markdown').preview()
    return vim.defer_fn(function()
      if api.nvim_win_is_valid(win) then vim.wo[win].conceallevel = 2 end
    end, 100)
  end
  local build = builders[ft]
  if not build then
    return vim.notify('preview: unsupported file type')
  end
  if file == '' then return vim.notify('preview: file not saved') end
  local open = M.is_open(file)
  if open then return api.nvim_win_close(vim.fn.bufwinid(open.buf), true) end
  if vim.bo.modified then vim.cmd('silent write') end
  build(file)
end

-- Keep an open preview up to date when the file is saved.
api.nvim_create_autocmd('BufWritePost', {
  callback = function(ev)
    local file = api.nvim_buf_get_name(ev.buf)
    local build = builders[vim.bo[ev.buf].filetype]
    if build and M.is_open(file) then build(file) end
  end,
})

-- Closing a file closes its preview too.
api.nvim_create_autocmd('BufDelete', { callback = function(ev)
  local file = api.nvim_buf_get_name(ev.buf)
  vim.schedule(function()
    local v = file ~= '' and vim.fn.buflisted(file) == 0 and M.is_open(file)
    if v then pcall(api.nvim_win_close, vim.fn.bufwinid(v.buf), true) end
  end)
end })

-- Pictures and PDFs are only viewed. Saving one would replace it with text.
api.nvim_create_autocmd('BufWriteCmd', {
  pattern = { '*.pdf', '*.png', '*.jpg', '*.jpeg', '*.gif', '*.bmp', '*.webp', '*.tiff', '*.avif' },
  callback = function(ev)
    vim.bo[ev.buf].modified = false
    vim.notify('read-only: image or PDF')
  end,
})

api.nvim_create_autocmd('BufReadCmd', {
  pattern = '*.pdf',
  callback = function(ev)
    local file = vim.fn.fnamemodify(ev.file, ':p')
    window_options(0)
    local v = make_view(ev.buf, file)
    vim.schedule(function() Snacks.image.terminal.detect(function() load_pdf(v, file) end) end)
  end,
})

-- Hide the source of an equation while its picture is shown. The source comes
-- back on the line you are editing.
api.nvim_create_autocmd('BufWinEnter', { pattern = { '*.tex', '*.md' }, callback = function() vim.wo.conceallevel = 2 end })

-- A window that showed a PDF gets its line numbers and wrapping back.
api.nvim_create_autocmd('BufWinEnter', { callback = function(ev)
  if vim.bo[ev.buf].filetype ~= 'image' and vim.w.sublimate_pane then
    vim.w.sublimate_pane = nil
    for _, o in ipairs({ 'number', 'cursorline', 'wrap', 'list', 'statuscolumn', 'foldcolumn' }) do
      vim.wo[0][0][o] = vim.go[o]
    end
  end
end })

local timer = assert(vim.uv.new_timer())
api.nvim_create_autocmd({ 'WinResized', 'VimResized', 'BufWinEnter' }, {
  callback = function()
    timer:start(120, 0, vim.schedule_wrap(function()
      for _, v in pairs(views) do
        local win = vim.fn.bufwinid(v.buf)
        if win ~= -1 and v.W then
          window_options(win)
          local W, H = pane_size(win)
          if W ~= v.W or H ~= v.H then draw(v) end
        end
      end
    end))
  end,
})

return M
