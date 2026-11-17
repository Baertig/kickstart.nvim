local function mapping(lhs, desc, mode)
  return { lhs = lhs, desc = desc, mode = mode }
end

local function open_jira_ticket()
  local function open_branch_ticket(branch)
    local ticket = branch:match '^[^/]+/([A-Z][A-Z0-9]*%-%d+)%-'
    if not ticket then
      vim.notify('No Jira ticket found in branch: ' .. branch, vim.log.levels.WARN)
      return
    end

    local _, err = vim.ui.open('https://leanix.atlassian.net/browse/' .. ticket)
    if err then
      vim.notify('Could not open Jira: ' .. err, vim.log.levels.ERROR)
    end
  end

  -- Browsing another PR must use its source branch, not the local checkout.
  local buffer = require('octo.utils').get_current_buffer()
  if buffer and buffer:isPullRequest() then
    open_branch_ticket(buffer:pullRequest().headRefName)
    return
  end

  local review = require('octo.reviews').get_current_review()
  if review then
    open_branch_ticket(review.pull_request.head_ref_name)
    return
  end

  vim.system({ 'git', 'branch', '--show-current' }, { text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        vim.notify('Could not determine the current Git branch', vim.log.levels.WARN)
        return
      end
      local branch = vim.trim(result.stdout)
      if branch == '' then
        vim.notify('No current Git branch (detached HEAD)', vim.log.levels.WARN)
        return
      end
      open_branch_ticket(branch)
    end)
  end)
end

local discussion = {
  add_comment = mapping('<leader>ga', 'GitHub: add comment'),
  add_reply = mapping('<leader>gr', 'GitHub: reply to comment'),
  next_comment = mapping(']t', 'GitHub: next comment'),
  prev_comment = mapping('[t', 'GitHub: previous comment'),
}

local files = {
  select_next_entry = mapping(']f', 'GitHub: next changed file'),
  select_prev_entry = mapping('[f', 'GitHub: previous changed file'),
  toggle_files = mapping('<leader>gf', 'GitHub: toggle changed files'),
  close_review_tab = mapping('<leader>gq', 'GitHub: close review'),
  submit_review = mapping('<leader>gs', 'GitHub: finish review'),
}

return {
  'pwntester/octo.nvim',
  cmd = 'Octo',
  dependencies = {
    'nvim-lua/plenary.nvim',
    'nvim-telescope/telescope.nvim',
    'nvim-telescope/telescope-ui-select.nvim',
    'nvim-tree/nvim-web-devicons',
  },
  keys = {
    { '<leader>gj', open_jira_ticket, desc = 'GitHub: open Jira ticket' },
    { '<leader>gp', '<cmd>Octo pr<CR>', desc = 'GitHub: open branch PR' },
    { '<leader>gl', '<cmd>Octo pr list<CR>', desc = 'GitHub: select PR' },
    { '<leader>gn', '<cmd>!gh pr create --web<CR>', desc = 'GitHub: create PR in browser' },
    { '<leader>gd', '<cmd>Octo review browse<CR>', desc = 'GitHub: browse PR diffs and threads' },
    { '<leader>ge', '<cmd>Octo review<CR>', desc = 'GitHub: enter/resume review' },
    { '<leader>gc', '<cmd>Octo pr checks<CR>', desc = 'GitHub: checks (in PR buffer)' },
    { '<leader>gw', '<cmd>Octo pr runs<CR>', desc = 'GitHub: list workflow runs (in PR buffer)' },
    { '<leader>gW', '<cmd>Octo run list<CR>', desc = 'GitHub: list repository workflow runs' },
  },
  opts = {
    -- Existing telescope-ui-select renders these pickers. Unlike Octo's native
    -- Telescope provider, this provider adds no checkout/merge/rerun shortcuts.
    picker = 'default',
    enable_builtin = false,
    use_local_fs = true, -- Use local PR files; Octo asks before checking out another branch.
    mappings_disable_default = true,
    mappings = {
      issue = {},
      discussion = {},
      notification = {},
      repo = {},
      release = {},
      -- Octo's own summary dialog. These keys submit directly; no custom picker.
      submit_win = {
        approve_review = mapping('<leader>gA', 'GitHub: submit review as Approve'),
        comment_review = mapping('<leader>gs', 'GitHub: submit review as Comment'),
        request_changes = mapping('<leader>gC', 'GitHub: submit review as Request changes'),
        close_review_tab = mapping('<leader>gq', 'GitHub: close review'),
      },
      pull_request = vim.tbl_extend('force', discussion, {
        review = mapping('<leader>ge', 'GitHub: enter/resume review'),
        submit_review = mapping('<leader>gs', 'GitHub: finish review'),
        reload = mapping('<leader>gR', 'GitHub: refresh PR'),
        open_in_browser = mapping('<leader>gb', 'GitHub: open PR in browser'),
        copy_url = mapping('<leader>gu', 'GitHub: copy PR URL'),
      }),
      review_thread = vim.tbl_extend('force', discussion, files),
      review_diff = vim.tbl_extend('force', files, {
        add_review_comment = mapping('<leader>ga', 'GitHub: add inline comment', { 'n', 'x' }),
        next_thread = mapping(']t', 'GitHub: next review thread'),
        prev_thread = mapping('[t', 'GitHub: previous review thread'),
        goto_file = mapping('gf', 'GitHub: open local file'),
      }),
      file_panel = vim.tbl_extend('force', files, {
        next_entry = mapping('j', 'GitHub: next file'),
        prev_entry = mapping('k', 'GitHub: previous file'),
        select_entry = mapping('<CR>', 'GitHub: show file diff'),
        toggle_viewed = mapping('<leader>gv', 'GitHub: toggle file viewed/unviewed (syncs immediately)'),
        refresh_files = mapping('<leader>gR', 'GitHub: refresh files'),
      }),
      runs = {
        expand_step = mapping('<CR>', 'GitHub: expand workflow step/logs'),
        next_step = mapping(']s', 'GitHub: next workflow step'),
        prev_step = mapping('[s', 'GitHub: previous workflow step'),
        next_job = mapping(']j', 'GitHub: next workflow job'),
        prev_job = mapping('[j', 'GitHub: previous workflow job'),
        open_in_browser = mapping('<leader>gb', 'GitHub: open workflow in browser'),
        refresh = mapping('<leader>gR', 'GitHub: refresh workflow'),
        copy_url = mapping('<leader>gu', 'GitHub: copy workflow URL'),
        -- Octo's viewer/checks code expects these entries, but skips empty keys.
        rerun = mapping('', 'Disabled: rerun workflow'),
        rerun_failed = mapping('', 'Disabled: rerun failed jobs'),
        cancel = mapping('', 'Disabled: cancel workflow'),
      },
    },
  },
}
