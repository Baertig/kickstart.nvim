-- Run with `:checkhealth custom`.
-- Plugins that ship their own checks (opencode, nvim-treesitter, octo, mason)
-- are covered by `:checkhealth <name>`; this only covers what this config uses.

local M = {}

local uv = vim.uv or vim.loop

---@class custom.Tool
---@field bin string
---@field alt? string  accepted instead of `bin`
---@field why string
---@field hint string

---@type custom.Tool[]
local required = {
  { bin = 'git', why = 'lazy.nvim, gitsigns, octo', hint = 'xcode-select --install' },
  { bin = 'rg', why = 'Telescope find_files / live_grep', hint = 'brew install ripgrep' },
  { bin = 'opencode', why = 'opencode.nvim', hint = 'brew install sst/tap/opencode' },
  { bin = 'curl', why = 'opencode.nvim server requests, treesitter parser downloads', hint = 'brew install curl' },
  { bin = 'tar', why = 'nvim-treesitter parser installs, Mason', hint = 'brew install gnu-tar' },
  { bin = 'unzip', why = 'Mason', hint = 'brew install unzip' },
  { bin = 'make', why = 'telescope-fzf-native, LuaSnip jsregexp', hint = 'xcode-select --install' },
  { bin = 'cc', why = 'compiling treesitter parsers and native extensions', hint = 'xcode-select --install' },
  { bin = 'tree-sitter', why = 'nvim-treesitter (main branch) parser builds', hint = 'brew install tree-sitter-cli' },
  { bin = 'lazygit', why = 'toggle-term lazygit float', hint = 'brew install lazygit' },
  { bin = 'gh', why = 'octo.nvim, <leader>gn', hint = 'brew install gh' },
}

---@type custom.Tool[]
local optional = {
  { bin = 'npm', why = 'Mason installs ts_ls, cssls, html', hint = 'brew install node' },
  { bin = 'go', why = 'Mason installs gopls', hint = 'brew install go' },
  { bin = 'python3', why = 'Mason installs jedi_language_server', hint = 'brew install python' },
  { bin = 'stylua', why = 'Lua formatting (installed by Mason)', hint = ':MasonInstall stylua' },
  { bin = 'prettierd', alt = 'prettier', why = 'js/vue formatting; prettierd or prettier', hint = 'npm i -g @fsouza/prettierd' },
}

local NVIM_NAV_ID = 'nvim-nav.server'

local function nvim_nav_dir()
  return vim.fs.joinpath(vim.fn.stdpath 'config', 'opencode', 'nvim-nav')
end

---@param cmd string[]
---@return vim.SystemCompleted?
local function run(cmd)
  local ok, result = pcall(function()
    return vim.system(cmd, { text = true }):wait(5000)
  end)
  return ok and result or nil
end

local function check_neovim()
  vim.health.start 'custom: neovim'
  local version = tostring(vim.version())
  if vim.fn.has 'nvim-0.11' == 1 then
    vim.health.ok('Neovim ' .. version)
  else
    vim.health.error('Neovim ' .. version .. ' is too old', { 'This config needs Neovim >= 0.11' })
  end
end

local function has(tool)
  return vim.fn.executable(tool.bin) == 1 or (tool.alt ~= nil and vim.fn.executable(tool.alt) == 1)
end

local function check_tools()
  vim.health.start 'custom: cli tools'

  for _, tool in ipairs(required) do
    if has(tool) then
      vim.health.ok(('%s (%s)'):format(tool.bin, tool.why))
    else
      vim.health.error(('%s not found (%s)'):format(tool.bin, tool.why), { tool.hint })
    end
  end

  for _, tool in ipairs(optional) do
    if has(tool) then
      vim.health.ok(('%s (%s)'):format(tool.bin, tool.why))
    else
      vim.health.warn(('%s not found (optional: %s)'):format(tool.bin, tool.why), { tool.hint })
    end
  end

  if vim.fn.executable 'gh' == 1 then
    local result = run { 'gh', 'auth', 'status' }
    if result and result.code == 0 then
      vim.health.ok 'gh is authenticated'
    else
      vim.health.error('gh is not authenticated', { 'Run `gh auth login`' })
    end
  end
end

---Parse `opencode plugin list` into { id, source } rows.
---@param stdout string
local function parse_plugin_list(stdout)
  local rows = {}
  for line in vim.gsplit(stdout, '\n', { plain = true, trimempty = true }) do
    local id, source = line:match '^(%S+)%s+%S+%s+(.+)$'
    if id and id ~= 'ID' then
      table.insert(rows, { id = id, source = vim.trim(source) })
    end
  end
  return rows
end

local function check_nvim_nav()
  vim.health.start 'custom: opencode nvim-nav plugin'

  local dir = nvim_nav_dir()
  local expected = uv.fs_realpath(dir)
  if not expected then
    vim.health.error('Plugin source is missing: ' .. dir, { 'Restore `opencode/nvim-nav` from this repo' })
    return
  end
  vim.health.ok('Plugin source exists: ' .. dir)

  if vim.fn.executable 'opencode' ~= 1 then
    vim.health.error 'Cannot check whether OpenCode loaded the plugin: `opencode` not found'
    return
  end

  local result = run { 'opencode', 'plugin', 'list' }
  if not result or result.code ~= 0 then
    vim.health.error('`opencode plugin list` failed', { result and vim.trim(result.stderr or '') or 'could not run opencode' })
    return
  end

  local matches = vim.tbl_filter(function(row)
    return row.id == NVIM_NAV_ID
  end, parse_plugin_list(result.stdout or ''))

  local hint = {
    'Add to the global ~/.config/opencode/opencode.jsonc:',
    ('"plugins": [%s]'):format(vim.json.encode(dir)),
    'Remove any other copy under ~/.config/opencode/plugins/',
  }

  if #matches == 0 then
    vim.health.error(NVIM_NAV_ID .. ' is not loaded by OpenCode (session switching after sending a prompt will not work)', hint)
  elseif #matches > 1 then
    vim.health.warn(NVIM_NAV_ID .. ' is loaded more than once', hint)
  elseif uv.fs_realpath(matches[1].source) ~= expected then
    vim.health.error(('%s is loaded from %s, not from this config'):format(NVIM_NAV_ID, matches[1].source), hint)
  else
    vim.health.ok(NVIM_NAV_ID .. ' is loaded from this config')
  end
end

function M.check()
  vim.health.start 'custom'
  vim.health.info 'Plugin-owned checks: `:checkhealth opencode nvim-treesitter octo mason`'
  check_neovim()
  check_tools()
  check_nvim_nav()
end

return M
