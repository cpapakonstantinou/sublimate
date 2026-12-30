-- Word count for the selection, or for the whole file.
local M = {}
local api = vim.api

-- LaTeX commands whose argument is not prose.
local silent = {}
for w in ([[label ref eqref pageref autoref cref Cref nameref cite citep citet citeauthor citeyear parencite textcite autocite footcite
  nocite includegraphics input include usepackage documentclass bibliography bibliographystyle addbibresource url hspace vspace
  setlength setcounter addtocounter newcommand renewcommand providecommand DeclareMathOperator newtheorem graphicspath hypersetup
  pagestyle thispagestyle geometry color definecolor rule index input lstinputlisting]]):gmatch('%S+') do silent[w] = true end
local maths = {}
for w in ([[equation align gather multline eqnarray displaymath math alignat flalign tikzpicture verbatim lstlisting minted]]):gmatch('%S+') do
  maths[w], maths[w .. '*'] = true, true
end

local function latex(s)
  s = s:gsub('\\\\', ' '):gsub('\\%%', ' percent '):gsub('\\%$', ' ')
  s = s:gsub('%%[^\n]*', '')
  for _, l in ipairs({ 'ss', 'ae', 'AE', 'oe', 'OE', 'aa', 'AA', 'i', 'j', 'o', 'O', 'l', 'L' }) do
    s = s:gsub('{\\' .. l .. '%s*}', l):gsub('\\' .. l .. '{}', l):gsub('\\' .. l .. '%f[%A] ?', l)
  end
  s = s:gsub('^.*\\begin%s*{document}', ''):gsub('\\end%s*{document}.*$', '')
  s = s:gsub('\\begin%s*{([%a]+%*?)}(.-)\\end%s*{%1}', function(env) if maths[env] then return ' ' end end)
  s = s:gsub('%$%$.-%$%$', ' '):gsub('%$[^$]*%$', ' '):gsub('\\%[.-\\%]', ' '):gsub('\\%(.-\\%)', ' ')
  s = s:gsub('\\begin%s*(%b{})(%b[])', ' '):gsub('\\begin%s*{tabular[%a*]*}%s*%b{}', ' '):gsub('\\begin%s*%b{}', ' '):gsub('\\end%s*%b{}', ' ')
  local out, i = {}, 1
  while i <= #s do
    local a, b, name = s:find('\\(%a+)%*?', i)
    if not a then out[#out + 1] = s:sub(i); break end
    out[#out + 1] = s:sub(i, a - 1)
    i = b + 1
    while true do -- options in [brackets], and arguments that are not prose
      local _, e = s:find('^%s*%b[]', i)
      if not e and silent[name] then _, e = s:find('^%s*%b{}', i) end
      if not e then break end
      i = e + 1
    end
    -- \emph{word} joins onto its neighbours, \item does not
    if not s:find('^%s*{', i) then out[#out + 1] = ' ' end
  end
  return (table.concat(out):gsub("\\[\"'`^~=.]", ''):gsub('\\.', ' '):gsub('[{}]', ''):gsub('~', ' '))
end

local function count(text, ft)
  if ft == 'tex' or ft == 'plaintex' then text = latex(text) end
  local n = 0
  for w in text:gmatch('%S+') do
    if w:find('[%w\128-\255]') and w:find('[^\226\128\147\148%p]') then n = n + 1 end
  end
  return n
end
M.count = count

local function lines_text(r)
  if r then return table.concat(api.nvim_buf_get_text(0, r[1], r[2], r[3], r[4], {}), '\n') end
  return table.concat(api.nvim_buf_get_lines(0, 0, -1, false), '\n')
end

local prose = { tex = true, plaintex = true, markdown = true, text = true, [''] = true }

-- For the status line: always for a selection, and for the file when it is prose.
local seen = {}
function M.status()
  local r = require('sublimate.edit').selected()
  local buf, tick = api.nvim_get_current_buf(), api.nvim_buf_get_changedtick(0)
  if not r and not prose[vim.bo.filetype] then return '' end
  local key = table.concat({ buf, tick, r and table.concat(r, ',') or 'all' }, ':')
  if seen.key ~= key then
    if not r and seen.buf == buf and seen.all and vim.uv.now() - seen.at < 1000 then return seen.text end
    local text = lines_text(r)
    if #text > 2e6 then return '' end
    local n = count(text, vim.bo.filetype)
    seen = { key = key, buf = buf, all = not r, at = vim.uv.now(),
      text = n .. (n == 1 and ' word' or ' words') .. (r and ' selected' or '') .. '    ' }
  end
  return seen.text
end

function M.show()
  local r = require('sublimate.edit').range()
  local text = lines_text(r)
  local _, breaks = text:gsub('\n', '')
  local tex = vim.bo.filetype == 'tex' or vim.bo.filetype == 'plaintex'
  vim.notify(('%s: %d words, %d characters, %d line%s%s'):format(r and 'selection' or 'file', count(text, vim.bo.filetype),
    vim.fn.strchars(text), breaks + 1, breaks == 0 and '' or 's', tex and ' (commands, equations, comments excluded)' or ''), nil, { timeout = 6000 })
  if r then require('sublimate.edit').select(r) end
end

return M
