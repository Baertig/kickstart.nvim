local M = {}

local MAX_PREVIEW_CHARS = 40
local MAX_PREVIEW_SCAN_LINES = 20

---@param bufnr integer
---@param start_row integer
---@param end_row integer
---@return { row: integer, line: string, col_start: integer, col_end: integer, truncated: boolean }?
local function first_inner_preview(bufnr, start_row, end_row)
  local scan_end = math.min(end_row + 1, start_row + 1 + MAX_PREVIEW_SCAN_LINES)
  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row + 1, scan_end, false)
  for idx, line in ipairs(lines) do
    local col_start = line:find '%S'
    if col_start then
      local col_end = (line:find '%s*$') - 1
      local slice = line:sub(col_start, col_end)
      local truncated = vim.fn.strchars(slice) > MAX_PREVIEW_CHARS
      if truncated then
        col_end = col_start + #vim.fn.strcharpart(slice, 0, MAX_PREVIEW_CHARS) - 1
      end
      return {
        row = start_row + idx,
        line = line,
        col_start = col_start,
        col_end = col_end,
        truncated = truncated,
      }
    end
  end
  return nil
end

---@param bufnr integer
---@param row integer
---@param line string
---@param col_start? integer
---@param col_end? integer
---@param fallback_hl? string
---@return table[]
local function highlight_line(bufnr, row, line, col_start, col_end, fallback_hl)
  local from = col_start or 1
  local to = col_end or #line
  local base_hl = fallback_hl or 'Folded'
  local slice = line:sub(from, to)
  if col_start then
    slice = slice:gsub('\t', ' ')
  end
  if slice == '' then
    return { { '', base_hl } }
  end

  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok or not parser then
    return { { slice, base_hl } }
  end

  local lang_tree = parser:language_for_range { row, 0, row, #line }
  local lang = lang_tree:lang()
  local query = vim.treesitter.query.get(lang, 'highlights')
  if not query then
    return { { slice, base_hl } }
  end

  local tree = lang_tree:tree_for_range({ row, 0, row, #line }, { ignore_injections = false })
  if not tree then
    tree = (lang_tree:parse { row, row + 1 } or {})[1]
  end
  if not tree then
    return { { slice, base_hl } }
  end

  local hls = {}
  local prios = {}
  for id, node, metadata in query:iter_captures(tree:root(), bufnr, row, row + 1) do
    local name = query.captures[id]
    if name and name:sub(1, 1) ~= '_' and name ~= 'spell' and name ~= 'nospell' then
      local sr, sc, er, ec = node:range()
      local c1 = math.max(sr < row and 0 or sc, from - 1)
      local c2 = math.min(er > row and #line or ec, to)
      local prio = tonumber(metadata and (metadata[id] and metadata[id].priority or metadata.priority)) or 100
      local hl = '@' .. name .. '.' .. lang
      for col = c1 + 1, c2 do
        if not prios[col] or prio >= prios[col] then
          hls[col] = hl
          prios[col] = prio
        end
      end
    end
  end

  local chunks = {}
  local i = from
  while i <= to do
    local hl = hls[i]
    local j = i + 1
    while j <= to and hls[j] == hl do
      j = j + 1
    end
    local text = line:sub(i, j - 1)
    if col_start then
      text = text:gsub('\t', ' ')
    end
    chunks[#chunks + 1] = { text, hl and { 'Folded', hl } or base_hl }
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
    chunks[#chunks + 1] = { ' · ', 'FoldPreview' }
    vim.list_extend(chunks, highlight_line(bufnr, preview.row, preview.line, preview.col_start, preview.col_end, 'FoldPreview'))
    if preview.truncated then
      chunks[#chunks + 1] = { '…', 'FoldPreview' }
    end
  end
  return chunks
end

return M
