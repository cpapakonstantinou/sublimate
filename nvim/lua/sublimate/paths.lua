-- Where things are. The program is one folder that works from any place:
--   LIB/nvim  LIB/kitty  LIB/tools   programs
--   LIB/site                         plugins and parsers
--   LIB/src/nvim                     these files
-- Your own files are in ~/.config/sublimate/user.
local M = {}
M.shipped = vim.uv.fs_realpath(vim.fs.dirname(debug.getinfo(1, 'S').source:sub(2)) .. '/../..')
M.lib = vim.env.SUBLIMATE_BUILD or vim.fs.dirname(vim.fs.dirname(M.shipped)) -- libexec/build sets it
M.user = vim.fn.stdpath('config') .. '/user'
return M
