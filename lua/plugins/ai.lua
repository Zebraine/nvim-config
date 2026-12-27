-- AI inline code completion via minuet-ai.nvim (DeepSeek FIM)

vim.pack.add { 'https://github.com/milanglacier/minuet-ai.nvim' }

require('minuet').setup {
  provider = 'openai_fim_compatible',
  n_completions = 1,
  context_window = 16000,
  throttle = 1000,
  debounce = 400,
  request_timeout = 5,
  notify = 'warn',
  virtualtext = {
    auto_trigger_ft = { '*' },
    auto_trigger_ignore_ft = { 'TelescopePrompt', 'help', 'qf', 'checkhealth', 'gitcommit' },
    show_on_completion_menu = false,
    keymap = {
      accept = '<M-l>',
      accept_word = '<M-w>',
      accept_line = '<M-j>',
      accept_n_lines = '<M-z>',
      next = '<M-]>',
      prev = '<M-[>',
      dismiss = '<C-]>',
    },
  },
  provider_options = {
    openai_fim_compatible = {
      api_key = 'DEEPSEEK_API_KEY',
      name = 'DeepSeek',
      end_point = 'https://api.deepseek.com/beta/completions',
      model = 'deepseek-flash',
      stream = true,
      optional = {
        max_tokens = 256,
        top_p = 0.9,
      },
    },
  },
}

vim.keymap.set('n', '<leader>ta', '<cmd>Minuet virtualtext toggle<CR>', { desc = '[T]oggle [A]I completion (Minuet)' })
