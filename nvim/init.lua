-- Sublimate: a Neovim setup that behaves like Sublime Text.
-- Everything is Lua. There are six plugins, each at a fixed commit from the
-- file "versions".
if vim.fn.has('nvim-0.13') == 0 then
  error('sublimate: neovim 0.13 or newer required')
end

-- Load only what belongs to this copy, not other files in your home folder.
local here = vim.uv.fs_realpath(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)))
local home, data = vim.fn.stdpath('config'), vim.fn.stdpath('data') .. '/site'
local function others(list)
  return vim.tbl_filter(function(d) return not vim.startswith(d .. '/', home .. '/') and not vim.startswith(d .. '/', data .. '/') end, list)
end
vim.opt.rtp = vim.list_extend({ here }, others(vim.opt.rtp:get()))
local paths = require('sublimate.paths')
local site = paths.lib .. '/site'
vim.opt.rtp:append(site)
vim.opt.packpath = vim.list_extend({ site }, others(vim.opt.packpath:get()))

-- bin/magick lets equations render where the system ImageMagick refuses PDFs.
vim.env.PATH = paths.shipped .. '/bin:' .. vim.env.PATH

require('sublimate.options')

-- libexec/build downloads the plugins. The editor itself only loads them.
local plugins = require('sublimate.versions').plugins()
if vim.env.SUBLIMATE_BUILD then
  vim.pack.add(plugins, { confirm = false, load = true })
else
  for _, p in ipairs(plugins) do vim.cmd.packadd(p.name) end
end

require('sublimate.plugins')
require('sublimate.typing')
require('sublimate.fold')
require('sublimate.commands')
require('sublimate.recover')
require('sublimate.session')
