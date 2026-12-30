-- Reads the plugins from the file "versions".
local M = {}

function M.plugins()
  local list = {}
  for _, line in ipairs(vim.fn.readfile(require('sublimate.paths').shipped .. '/versions')) do
    local f = vim.split(line, '%s+', { trimempty = true })
    if f[2] == 'plugin' and not vim.startswith(line, '#') then
      list[#list + 1] = { name = f[1], version = f[3], src = f[5] }
    end
  end
  return list
end

return M
