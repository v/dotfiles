-- Using built-in Neovim LSP (no lsp-zero or other LSP plugins)

local data_dir = vim.fn.stdpath('data') .. '/site'
if vim.fn.empty(vim.fn.glob(data_dir .. '/autoload/plug.vim')) == 1 then
  vim.fn.system('curl -fLo ' .. data_dir .. '/autoload/plug.vim --create-dirs https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim')
  vim.api.nvim_create_autocmd('VimEnter', {
    command = 'PlugInstall --sync | source $MYVIMRC'
  })
end

-- Plugin installation
local Plug = vim.fn['plug#']

vim.call('plug#begin')
Plug('nvim-lua/plenary.nvim')
Plug('nvim-telescope/telescope.nvim', { ['tag'] = '0.1.8' })

-- Then plugins that depend on them
Plug(vim.fn.expand('~/code/octo.nvim'), {
    requires = {
        'nvim-lua/plenary.nvim',
        'nvim-tree/nvim-web-devicons',
        'nvim-telescope/telescope.nvim',
    }
})

Plug('tpope/vim-rhubarb')
vim.call('plug#end')

-- Telescope setup (only if plugin is installed)
local ok, telescope = pcall(require, "telescope")
if ok then
  telescope.setup {}

  local builtin = require('telescope.builtin')
  vim.keymap.set('n', '<C-p>', builtin.find_files, { desc = 'Find files' })
  vim.keymap.set('n', '<leader>b', builtin.buffers, { desc = 'Find buffers' })
  vim.keymap.set('n', '<C-h>', function()
    builtin.live_grep({ default_text = vim.fn.expand('<cword>') })
  end, { desc = 'Live grep word under cursor' })
end

-- Detect default branch (main or master)
local function default_branch()
  local ref = vim.fn.system('git symbolic-ref refs/remotes/origin/HEAD'):gsub('%s+', '')
  return ref:match('refs/remotes/origin/(.+)') or 'main'
end
local _default_branch = default_branch()

-- Get default branch GitHub link (normal: current line, visual: selected range)
vim.keymap.set('n', '<leader>gh', function()
  vim.cmd('.GBrowse! origin/' .. _default_branch .. ':%')
end, { desc = 'Copy default branch GitHub link' })
vim.keymap.set('v', '<leader>gh', function()
  vim.cmd("'<,'>GBrowse! origin/" .. _default_branch .. ':%')
end, { desc = 'Copy default branch GitHub link (range)' })

-- TypeScript 7 ships the Go language server as `tsc --lsp`. Prefer the
-- project's pinned `tsc`, so the server matches the repo's compiler version.
vim.lsp.config('tsgo', {
  cmd = function(dispatchers, config)
    local root = config.root_dir
    local tsc = root and vim.fs.find('node_modules/.bin/tsc', { path = root, upward = true })[1]
    local cmd = (tsc and vim.fn.executable(tsc) == 1) and { tsc, '--lsp', '--stdio' }
      or { 'tsgo', '--lsp', '--stdio' }
    return vim.lsp.rpc.start(cmd, dispatchers, { cwd = root })
  end,
  filetypes = {
    'javascript',
    'javascriptreact',
    'javascript.jsx',
    'typescript',
    'typescriptreact',
    'typescript.tsx',
  },
  -- A lockfile marks the workspace root, so one server serves every package of a monorepo.
  root_markers = {
    { 'pnpm-lock.yaml', 'package-lock.json', 'yarn.lock', 'bun.lock', 'bun.lockb' },
    { 'tsconfig.json', 'jsconfig.json', 'package.json', 'tsconfig.base.json' },
    '.git',
  },
})

-- Enable tsgo for TypeScript/JavaScript (after plugins are loaded)
vim.lsp.enable('tsgo')

vim.keymap.set('n', '<leader>to', function()
  local filename = vim.api.nvim_buf_get_name(0)
  if filename == '' then
    return
  end
  local cursor = vim.api.nvim_win_get_cursor(0)
  if filename:match('^octo://') then
    local props = vim.b.octo_diff_props
    if type(props) ~= 'table' or type(props.path) ~= 'string' then
      vim.notify('This Octo buffer has no local file path', vim.log.levels.WARN)
      return
    end
    local root = vim.fn.systemlist({ 'git', 'rev-parse', '--show-toplevel' })
    if vim.v.shell_error ~= 0 or not root[1] then
      vim.notify('Cannot find the local Git repository', vim.log.levels.ERROR)
      return
    end
    filename = root[1] .. '/' .. props.path
    if vim.fn.filereadable(filename) ~= 1 then
      vim.notify('The file does not exist in the local checkout: ' .. props.path, vim.log.levels.WARN)
      return
    end
  end
  vim.cmd('tabnew ' .. vim.fn.fnameescape(filename))
  local line = math.min(cursor[1], vim.api.nvim_buf_line_count(0))
  local text = vim.api.nvim_buf_get_lines(0, line - 1, line, false)[1] or ''
  vim.api.nvim_win_set_cursor(0, { line, math.min(cursor[2], #text) })
end, { desc = 'Open the local file in a new tab' })

-- Configure octo.nvim (guarded so first-run before PlugInstall doesn't error)
local octo_ok, octo = pcall(require, 'octo')
if octo_ok then octo.setup({
    enable_builtin = true,
    mappings = {
        pull_request = {
            add_comment = { lhs = "<leader>ca", desc = "add comment" },
            next_comment = { lhs = "]c", desc = "go to next comment" },
            prev_comment = { lhs = "[c", desc = "go to previous comment" },
            review_start = { lhs = "<leader>vs", desc = "start a review for the current PR" },
            review_resume = { lhs = "<leader>vr", desc = "resume a pending review for the current PR" },
        },

        review_diff = {
          submit_review = { lhs = "<leader>vs", desc = "submit review" },
          discard_review = { lhs = "<leader>vd", desc = "discard review" },
          add_review_comment = { lhs = "<leader>ca", desc = "add a new review comment" },
          next_thread = { lhs = "]t", desc = "move to next thread" },
          prev_thread = { lhs = "[t", desc = "move to previous thread" },
          select_next_entry = { lhs = "]q", desc = "move to next changed file" },
          select_prev_entry = { lhs = "[q", desc = "move to previous changed file" },
          select_first_entry = { lhs = "[Q", desc = "move to first changed file" },
          select_last_entry = { lhs = "]Q", desc = "move to last changed file" },
          close_review_tab = { lhs = "<C-c>", desc = "close review tab" },
          toggle_viewed = { lhs = "<leader><space>", desc = "toggle viewer viewed state" },
          goto_file = { lhs = "gf", desc = "go to file" },
        },
    }
}) end

