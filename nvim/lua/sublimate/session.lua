-- Over SSH the editor keeps running when the connection drops. The sublimate
-- command finds it again through a small file in ~/.local/state/sublimate/sessions,
-- named after the computer and the process. It holds the address to connect to,
-- and "used" or "free" for whether a terminal is attached.
local M = {}
local api, uv = vim.api, vim.uv
if not (vim.env.SSH_CONNECTION or vim.env.SSH_TTY) then return M end

local id = require('sublimate.recover').id
local dir = vim.fn.stdpath('state') .. '/sessions'
local file = dir .. '/' .. id
-- On the computer's own disk: sockets rarely work on network drives, and
-- /run/user is emptied when you log out.
local place = '/tmp/sublimate-' .. uv.getuid()

local address
local function note(state)
  if address then pcall(vim.fn.writefile, { address, state }, file) end
end

local function listen()
  vim.fn.mkdir(place, 'p', 448)
  local s = uv.fs_lstat(place)
  if not s or s.type ~= 'directory' or s.uid ~= uv.getuid() or s.mode % 64 ~= 0 then return end
  local ok, started = pcall(vim.fn.serverstart, place .. '/' .. uv.os_getpid())
  if not ok then return end
  address = started
  vim.fn.mkdir(dir, 'p', 448)
  note('used')
  uv.new_timer():start(60000, 60000, function() uv.fs_utime(file, os.time(), os.time(), function() end) end)
  return true
end

-- Asks every attached terminal for a sign of life. A dropped connection can
-- look open for hours, but nobody answers there.
local function answers()
  if #api.nvim_list_uis() == 0 then return false end
  local alive = false
  require('vim.tty').request('\27[c', { timeout = 1500 }, function(r) alive = r:find('^\27%[%?') ~= nil return alive end)
  vim.wait(1500, function() return alive end, 20)
  return alive
end

-- For the sublimate command: empty when someone is using this editor.
function M.info()
  if answers() then return '' end
  local files, unsaved = 0, 0
  for _, b in ipairs(api.nvim_list_bufs()) do
    if vim.bo[b].buflisted and vim.bo[b].buftype == '' then
      if api.nvim_buf_get_name(b) ~= '' or vim.bo[b].modified then files = files + 1 end
      if vim.bo[b].modified then unsaved = unsaved + 1 end
    end
  end
  return ('%s, %d file%s%s'):format(vim.fn.fnamemodify(vim.fn.getcwd(), ':~'), files, files == 1 and '' or 's',
    unsaved > 0 and ', ' .. unsaved .. ' unsaved' or '')
end

-- Lets go of the dropped terminal, and learns what the new one can do.
function M.prepare(all_keys, files)
  for _, ui in ipairs(api.nvim_list_uis()) do pcall(vim.fn.chanclose, ui.chan) end
  vim.g.all_keys = all_keys == '1'
  M.open = vim.split(files, '\n', { trimempty = true })
  return 'ok'
end

-- Pictures live in the terminal, so a new one has to receive them again.
local sent = setmetatable({}, { __mode = 'k' })
local image = require('snacks.image.image')
local send = image.send
function image:send()
  sent[self] = true
  return send(self)
end
local function resend()
  local t = Snacks.image.terminal
  t._terminal, t._env = nil, nil
  t.detect(function()
    local visible = {}
    for img in pairs(sent) do
      img.sent = false
      for _, p in pairs(img.placements) do
        p._state = nil
        -- The others are sent when you go to their tab.
        if #p:wins() > 0 then visible[#visible + 1] = p end
      end
    end
    for _, p in ipairs(visible) do pcall(p.update, p) end
  end)
end

local idle = assert(uv.new_timer())
local first = true
api.nvim_create_autocmd('UIEnter', { callback = function(ev)
  idle:stop()
  pcall(api.nvim_chan_set, vim.v.event.chan or 0, { detach = true })
  if first then
    first = false
    if listen() then
      api.nvim_create_autocmd('VimLeavePre', { callback = function()
        address = nil
        vim.fn.delete(file)
      end })
    end
    return
  end
  note('used')
  vim.schedule(function()
    for _, name in ipairs(M.open or {}) do vim.cmd.edit(vim.fn.fnameescape(name)) end
    M.open = nil
    vim.cmd('redraw!')
    resend()
  end)
end })
-- Forgotten editors close after a day. Unsaved edits come back next time.
api.nvim_create_autocmd('UILeave', { callback = function()
  if #api.nvim_list_uis() <= 1 then note('free') end
  idle:start(24 * 3600 * 1000, 3600 * 1000, vim.schedule_wrap(function()
    if #api.nvim_list_uis() == 0 and not require('sublimate.recover').flush() then vim.cmd('qall!') end
  end))
end })
return M
