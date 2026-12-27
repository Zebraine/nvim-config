-- GitHub Copilot inline ghost text suggestions (coordinated with blink.cmp)

vim.pack.add { 'https://github.com/zbirenbaum/copilot.lua' }

require('copilot').setup {
  panel = { enabled = false },
  suggestion = {
    enabled = true,
    auto_trigger = true,
    hide_during_completion = true,
    debounce = 75,
    keymap = {
      accept = '<M-l>',
      accept_word = '<M-w>',
      accept_line = '<M-j>',
      next = '<M-]>',
      prev = '<M-[>',
      dismiss = '<C-]>',
    },
  },
  filetypes = {
    markdown = true,
    yaml = true,
    gitcommit = true,
  },
}

-- Hide Copilot ghost text while blink.cmp completion menu is visible
local copilot_group = vim.api.nvim_create_augroup('config-copilot-blink', { clear = true })
vim.api.nvim_create_autocmd('User', {
  pattern = 'BlinkCmpMenuOpen',
  group = copilot_group,
  callback = function() vim.b.copilot_suggestion_hidden = true end,
})
vim.api.nvim_create_autocmd('User', {
  pattern = 'BlinkCmpMenuClose',
  group = copilot_group,
  callback = function() vim.b.copilot_suggestion_hidden = false end,
})

vim.keymap.set('n', '<leader>tc', '<cmd>Copilot toggle<CR>', { desc = '[T]oggle [C]opilot' })
