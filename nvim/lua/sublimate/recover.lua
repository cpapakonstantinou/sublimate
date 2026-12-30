-- Unsaved edits survive a crash and a normal quit, also in files that never
-- had a name. Every window keeps a folder of its own, named after the computer
-- and the process, in ~/.local/state/sublimate/unsaved:
--   meta.json   which files, and where the cursor was
--   3.txt       the text of buffer 3
--   alive       touched every minute
-- A new window takes over folders whose owner has gone. A home folder can be
-- shared by several login nodes, where a process cannot be checked, so there an
-- owner counts as gone when "alive" is three minutes old.
local M = {}
local api, uv = vim.api, vim.uv
local root = vim.fn.stdpath('state') .. '/unsaved'
local limit = 20 * 1024 * 1024 -- bytes; larger files are not kept

local function started(pid)
  local f = io.open('/proc/' .. pid .. '/stat')
  if not f then return end
  local s = f:read('*a')
  f:close()
  local n = 2
  for field in s:match('^.*%)(.*)$'):gmatch('%S+') do
    n = n + 1
    if n == 22 then return field end
  end
end
local host = uv.os_gethostname()
M.id = table.concat({ host, uv.os_getpid(), started('self') or '0' }, '~')
local mine = root .. '/' .. M.id

local stored = {} -- buffer -> changedtick that is on disk
local on, busy, warned = false, false, false

local function keepable(b)
  return api.nvim_buf_is_loaded(b) and vim.bo[b].buftype == '' and vim.bo[b].buflisted and vim.bo[b].modified
end

local function text_of(b) return table.concat(api.nvim_buf_get_lines(b, 0, -1, false), '\n') end

-- What should be on disk now: files to write, and the list of them.
local function collect()
  local write, meta, tooBig = {}, { entries = {} }, {}
  for _, b in ipairs(api.nvim_list_bufs()) do
    if keepable(b) then
      local name = api.nvim_buf_get_name(b)
      local size = api.nvim_buf_get_offset(b, api.nvim_buf_line_count(b))
      if size > limit then
        tooBig[#tooBig + 1] = name
      elseif name ~= '' or api.nvim_buf_line_count(b) > 1 or api.nvim_buf_get_lines(b, 0, 1, false)[1] ~= '' then
        local win = vim.fn.bufwinid(b)
        meta.entries[#meta.entries + 1] = {
          id = b, name = name, filetype = vim.bo[b].filetype, disk = vim.b[b].sublimate_disk,
          cursor = win ~= -1 and api.nvim_win_get_cursor(win) or api.nvim_buf_get_mark(b, '"'),
        }
        local tick = api.nvim_buf_get_changedtick(b)
        if stored[b] ~= tick then write[#write + 1] = { b = b, tick = tick, text = text_of(b) } end
      end
    end
  end
  return write, meta, tooBig
end

local function changed(meta)
  local n = 0
  for _ in pairs(stored) do n = n + 1 end
  if n ~= #meta.entries then return true end
  for _, e in ipairs(meta.entries) do if not stored[e.id] then return true end end
  return false
end

local function clean(meta)
  local keep = {}
  for _, e in ipairs(meta.entries) do keep[e.id] = true end
  for b in pairs(stored) do
    if not keep[b] then
      stored[b] = nil
      uv.fs_unlink(mine .. '/' .. b .. '.txt')
    end
  end
  if #meta.entries == 0 then vim.fn.delete(mine, 'rf') end
end

local function write_now(path, text)
  local fd, err = uv.fs_open(path .. '.new', 'w', 384)
  if not fd then return err end
  local n, werr = uv.fs_write(fd, text)
  uv.fs_close(fd)
  if n ~= #text then return werr or 'the disk is full' end
  local ok, rerr = uv.fs_rename(path .. '.new', path)
  return not ok and rerr or nil
end

-- Writes without making you wait, for network drives.
local function write_later(path, text, done)
  uv.fs_open(path .. '.part', 'w', 384, function(err, fd)
    if err then return done(err) end
    uv.fs_write(fd, text, nil, function(werr, n)
      uv.fs_close(fd, function()
        if werr or n ~= #text then return done(werr or 'the disk is full') end
        uv.fs_rename(path .. '.part', path, done)
      end)
    end)
  end)
end

local function folder() return vim.fn.mkdir(mine, 'p', 448) end

-- Returns an error, or nothing when every edit is safely on disk.
function M.flush()
  local write, meta, tooBig = collect()
  if #meta.entries > 0 then
    if not pcall(folder) then return 'cannot write to ' .. root end
    for _, w in ipairs(write) do
      local err = write_now(mine .. '/' .. w.b .. '.txt', w.text)
      if err then return err end
      stored[w.b] = w.tick
    end
    local err = write_now(mine .. '/meta.json', vim.json.encode(meta)) or write_now(mine .. '/alive', '')
    if err then return err end
  end
  clean(meta)
  if #tooBig > 0 then return table.concat(tooBig, ', ') .. ': too large' end
end

local function tick()
  if busy or not on then return end
  local write, meta = collect()
  if #write == 0 and not changed(meta) then return end
  if #meta.entries == 0 then return clean(meta) end
  busy = true
  local function finish(err)
    busy = false
    if err and not warned then
      warned = true
      vim.schedule(function() vim.notify('recover: backup failed: ' .. err, vim.log.levels.WARN) end)
    elseif not err then
      warned = false
      vim.schedule(function() clean(meta) end)
    end
  end
  if not pcall(folder) then return finish('cannot write to ' .. root) end
  local i = 0
  local function step(err)
    if err then return finish(err) end
    if i > 0 and write[i] then stored[write[i].b] = write[i].tick end
    i = i + 1
    if write[i] then return write_later(mine .. '/' .. write[i].b .. '.txt', write[i].text, step) end
    if i == #write + 1 then return write_later(mine .. '/meta.json', vim.json.encode(meta), step) end
    if i == #write + 2 then return write_later(mine .. '/alive', '', step) end
    finish()
  end
  step()
end

-- Bringing edits back ------------------------------------------------------------
local function stat(name)
  local s = name ~= '' and uv.fs_stat(name)
  return s and (s.mtime.sec .. '.' .. s.mtime.nsec .. ' ' .. s.size) or 'none'
end
api.nvim_create_autocmd({ 'BufReadPost', 'BufWritePost', 'BufNewFile', 'FileChangedShellPost' }, { callback = function(ev)
  if vim.bo[ev.buf].buftype == '' then vim.b[ev.buf].sublimate_disk = stat(api.nvim_buf_get_name(ev.buf)) end
end })

local function gone(dir, now)
  local where, pid, start = dir:match('^(.-)~(%d+)~(%d+)')
  if not where then return false end
  if where == 'closed' then return true, true end
  if where == host then return started(pid) ~= start end
  local alive = uv.fs_stat(root .. '/' .. dir .. '/alive') or uv.fs_stat(root .. '/' .. dir)
  return alive ~= nil and now - alive.mtime.sec > 180
end

local function bring_back(dir, moved)
  local f = io.open(dir .. '/meta.json', 'rb')
  local ok, meta = pcall(vim.json.decode, f and f:read('*a') or '')
  if f then f:close() end
  if not ok or type(meta) ~= 'table' then return {}, false end
  local buffers, complete = {}, true
  for _, e in ipairs(meta.entries or {}) do
    local t = io.open(dir .. '/' .. e.id .. '.txt', 'rb')
    if t then
      local lines = vim.split(t:read('*a'), '\n', { plain = true })
      t:close()
      local b
      if e.name ~= '' then
        b = vim.fn.bufadd(e.name)
        pcall(vim.fn.bufload, b)
        local differs = e.disk and stat(e.name) ~= 'none' and stat(e.name) ~= e.disk
        if vim.bo[b].modified or differs then
          vim.bo[b].buflisted = true
          moved[#moved + 1] = vim.fn.fnamemodify(e.name, ':t')
          b = nil
        end
      end
      b = b or api.nvim_create_buf(true, false)
      vim.bo[b].buflisted = true
      local set = pcall(api.nvim_buf_set_lines, b, 0, -1, false, lines)
      complete = complete and set
      vim.bo[b].modified = true
      if vim.bo[b].filetype == '' and e.filetype ~= '' then vim.bo[b].filetype = e.filetype end
      if type(e.cursor) == 'table' then
        pcall(api.nvim_buf_set_mark, b, '"', math.max(1, math.min(e.cursor[1], #lines)), e.cursor[2], {})
        vim.b[b].sublimate_cursor = e.cursor
      end
      buffers[#buffers + 1] = b
    end
  end
  return buffers, complete
end

-- only_crashed leaves alone what another window put down when you closed it.
function M.adopt(only_crashed)
  if not uv.fs_stat(root) then return end
  -- The file server's clock, not ours, decides how old a file is.
  local probe = root .. '/.' .. M.id
  write_now(probe, '')
  local now = (uv.fs_stat(probe) or { mtime = { sec = os.time() } }).mtime.sec
  uv.fs_unlink(probe)
  local all, moved, taken, crashed = {}, {}, {}, false
  local names = {}
  for name, kind in vim.fs.dir(root) do if kind == 'directory' and not vim.startswith(name, M.id) then names[#names + 1] = name end end
  for _, name in ipairs(names) do
    local dead, closed = gone(name, now)
    if dead and not (only_crashed and closed) then
      -- Renaming works for one window only, so two never bring back the same.
      local to = mine .. '~' .. #taken + 1
      if uv.fs_rename(root .. '/' .. name, to) then
        local buffers, complete = bring_back(to, moved)
        vim.list_extend(all, buffers)
        if complete then taken[#taken + 1] = to end
        crashed = crashed or not closed
      end
    end
  end
  if #all > 0 then
    local here = api.nvim_get_current_buf()
    if api.nvim_buf_get_name(here) == '' and not vim.bo[here].modified and vim.bo[here].buftype == '' then
      api.nvim_win_set_buf(0, all[1])
      if vim.b[all[1]].sublimate_cursor then pcall(api.nvim_win_set_cursor, 0, vim.b[all[1]].sublimate_cursor) end
      pcall(api.nvim_buf_delete, here, {})
    end
    vim.cmd.redrawtabline()
    if crashed then vim.notify(('recover: %d file%s restored'):format(#all, #all == 1 and '' or 's')) end
    if #moved > 0 then
      vim.notify('recover: ' .. table.concat(moved, ', ') .. ': changed on disk; edits restored in an untitled tab',
        vim.log.levels.WARN, { timeout = 15000 })
    end
  end
  -- The old copies go only when the edits are safe under our own name.
  if not M.flush() then for _, dir in ipairs(taken) do vim.fn.delete(dir, 'rf') end end
end

-- Quitting ---------------------------------------------------------------------
local function busy_terminals()
  for _, b in ipairs(api.nvim_list_bufs()) do
    if vim.bo[b].buftype == 'terminal' then
      local ok, pid = pcall(vim.fn.jobpid, vim.bo[b].channel)
      if ok and #api.nvim_get_proc_children(pid) > 0 then return true end
    end
  end
end

function M.quit()
  if not on then return vim.cmd('confirm qall') end
  if busy_terminals() and vim.fn.confirm('terminal: process running; quit?', '&Quit\n&Stay', 2) ~= 1 then return end
  local err = M.flush()
  if err then
    vim.notify('recover: backup failed: ' .. err, vim.log.levels.WARN)
    return vim.cmd('confirm qall')
  end
  -- A terminal that closes in the middle of quitting would stop the quitting.
  for _, b in ipairs(api.nvim_list_bufs()) do
    if api.nvim_buf_is_valid(b) and vim.bo[b].buftype == 'terminal' then pcall(api.nvim_buf_delete, b, { force = true }) end
  end
  vim.schedule(function() vim.cmd('qall!') end)
end

-- When the window is closed from outside, Neovim empties the buffers before it
-- says goodbye. The copies are then all there is, so they must stay as they are.
local function emptied()
  for b in pairs(stored) do
    if api.nvim_buf_is_valid(b) and not api.nvim_buf_is_loaded(b) and vim.bo[b].modified then return true end
  end
end
api.nvim_create_autocmd('UILeave', { callback = function() if on and not emptied() then M.flush() end end })
api.nvim_create_autocmd('VimLeavePre', { callback = function()
  if on and (emptied() or not M.flush()) and uv.fs_stat(mine) then
    uv.fs_rename(mine, root .. '/' .. (M.id:gsub('^.-~', 'closed~')) .. '~' .. os.time())
  end
  on = false
end })

function M.start()
  if on then return end
  on = true
  M.adopt()
  local minutes = 0
  uv.new_timer():start(2000, 2000, vim.schedule_wrap(tick))
  uv.new_timer():start(60000, 60000, vim.schedule_wrap(function()
    minutes = minutes + 1
    if next(stored) then write_later(mine .. '/alive', '', function() end) end
    if minutes <= 5 then M.adopt(true) end -- a dropped session on another login node
  end))
end

-- Only when someone is looking, not during installation.
api.nvim_create_autocmd('UIEnter', { once = true, callback = function() vim.defer_fn(M.start, 150) end })
return M
