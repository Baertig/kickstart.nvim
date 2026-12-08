local M = {}

local MAX_PREVIEW_CHARS = 40
local MAX_PREVIEW_SCAN_LINES = 20

---@param bufnr integer
---@param start_row integer
---@param end_row integer
---@return string?
local function first_inner_preview(bufnr, start_row, end_row)
  local scan_end = math.min(end_row + 1, start_row + 1 + MAX_PREVIEW_SCAN_LINES)
  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row + 1, scan_end, false)
  for _, line in ipairs(lines) do
    local trimmed = line:gsub('\t', ' '):match '^%s*(.-)%s*$'
    if trimmed and trimmed ~= '' then
      if vim.fn.strchars(trimmed) > MAX_PREVIEW_CHARS then
        return vim.fn.strcharpart(trimmed, 0, MAX_PREVIEW_CHARS) .. '…'
      end
      return trimmed
    end
  end
  return nil
end

---@param bufnr integer
---@param row integer
---@param line string
---@return table[]
local function highlight_line(bufnr, row, line)
  if line == '' then
    return { { '', 'Folded' } }
  end

  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok or not parser then
    return { { line, 'Folded' } }
  end

  local lang_tree = parser:language_for_range { row, 0, row, #line }
  local lang = lang_tree:lang()
  local query = vim.treesitter.query.get(lang, 'highlights')
  if not query then
    return { { line, 'Folded' } }
  end

  local tree = lang_tree:tree_for_range({ row, 0, row, #line }, { ignore_injections = false })
  if not tree then
    tree = (lang_tree:parse { row, row + 1 } or {})[1]
  end
  if not tree then
    return { { line, 'Folded' } }
  end

  local hls = {}
  local prios = {}
  for id, node, metadata in query:iter_captures(tree:root(), bufnr, row, row + 1) do
    local name = query.captures[id]
    if name and name:sub(1, 1) ~= '_' and name ~= 'spell' and name ~= 'nospell' then
      local sr, sc, er, ec = node:range()
      local c1 = sr < row and 0 or sc
      local c2 = er > row and #line or ec
      local prio = tonumber(metadata and (metadata[id] and metadata[id].priority or metadata.priority)) or 100
      local hl = '@' .. name .. '.' .. lang
      for col = c1 + 1, math.min(c2, #line) do
        if not prios[col] or prio >= prios[col] then
          hls[col] = hl
          prios[col] = prio
        end
      end
    end
  end

  local chunks = {}
  local i = 1
  local len = #line
  while i <= len do
    local hl = hls[i]
    local j = i + 1
    while j <= len and hls[j] == hl do
      j = j + 1
    end
    chunks[#chunks + 1] = { line:sub(i, j - 1), hl and { 'Folded', hl } or 'Folded' }
    i = j
  end
  return chunks
end

function M.foldtext()
  local bufnr = vim.api.nvim_get_current_buf()
  local start_row = vim.v.foldstart - 1
  local end_row = vim.v.foldend - 1
  local line = vim.api.nvim_buf_get_lines(bufnr, start_row, start_row + 1, false)[1] or ''

  local chunks = highlight_line(bufnr, start_row, line)
  local count = vim.v.foldend - vim.v.foldstart + 1
  local icon = vim.g.have_nerd_font and '󰁂 ' or '... '
  local preview = first_inner_preview(bufnr, start_row, end_row)

  chunks[#chunks + 1] = { ('  %s%d lines'):format(icon, count), 'Folded' }
  if preview then
    chunks[#chunks + 1] = { ' · ' .. preview, 'FoldPreview' }
  end
  return chunks
end

return M
