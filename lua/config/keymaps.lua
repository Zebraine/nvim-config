-- Core keymaps (preserving Kickstart defaults)

-- Clear search highlight on <Esc>
vim.keymap.set('n', '<Esc>', '<cmd>nohlsearch<CR>', { desc = 'Clear search highlight' })

-- Diagnostics
vim.keymap.set('n', '<leader>q', vim.diagnostic.setloclist, { desc = 'Open diagnostic [Q]uickfix list' })

-- Exit terminal mode easily
vim.keymap.set('t', '<Esc><Esc>', '<C-\\><C-n>', { desc = 'Exit terminal mode' })

-- Window navigation with Ctrl + hjkl
vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

-- Sync working directory when jumping across buffers with <C-o> / <C-i>
local function sync_cwd_to_buf(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then return end
  local dir = vim.fn.fnamemodify(name, ':p:h')
  if vim.fn.isdirectory(dir) ~= 1 then return end

  local target = vim.fs.root(buf, { '.git', 'Cargo.toml', 'jacket.toml', 'compile_commands.json', 'Makefile' }) or dir
  if vim.fn.getcwd() ~= target then vim.cmd('silent cd ' .. vim.fn.fnameescape(target)) end
end

local function jump_and_sync_dir(key)
  local count = vim.v.count > 0 and tostring(vim.v.count) or ''
  local keys = vim.api.nvim_replace_termcodes(count .. key, true, false, true)
  vim.api.nvim_feedkeys(keys, 'nt', false)
  vim.schedule(function() sync_cwd_to_buf(vim.api.nvim_get_current_buf()) end)
end

vim.keymap.set('n', '<C-o>', function() jump_and_sync_dir '<C-o>' end, { desc = 'Jump back and sync working directory' })
vim.keymap.set('n', '<C-i>', function() jump_and_sync_dir '<C-i>' end, { desc = 'Jump forward and sync working directory' })
