-- Core UI & editing UX plugins

local function gh(repo) return 'https://github.com/' .. repo end

vim.pack.add {
  gh 'NMAC427/guess-indent.nvim',
  gh 'folke/which-key.nvim',
  gh 'folke/todo-comments.nvim',
  gh 'j-hui/fidget.nvim',
  gh 'nvim-mini/mini.nvim',
}

-- Automatic indentation detection
require('guess-indent').setup {}

-- Pending keybind popup
require('which-key').setup {
  delay = 0,
  icons = { mappings = vim.g.have_nerd_font },
  spec = {
    { '<leader>s', group = '[S]earch', mode = { 'n', 'v' } },
    { '<leader>t', group = '[T]oggle' },
    { '<leader>h', group = 'Git [H]unk', mode = { 'n', 'v' } },
    { 'gr', group = 'LSP Actions', mode = { 'n' } },
  },
}

-- Highlight TODO, NOTE, FIXME, etc. in comments
require('todo-comments').setup { signs = false }

-- LSP progress indicator
require('fidget').setup {
  notification = {
    window = {
      winblend = vim.g.neovide and 15 or 0,
    },
  },
}

-- mini.nvim modules
if vim.g.have_nerd_font then
  local icons = require 'mini.icons'
  icons.setup()
  icons.mock_nvim_web_devicons()
end

require('mini.ai').setup {
  -- Avoid conflicts with built-in incremental selection in Neovim >= 0.12
  mappings = {
    around_next = 'aa',
    inside_next = 'ii',
  },
  n_lines = 500,
}

require('mini.surround').setup()

local pairs = require 'mini.pairs'
pairs.setup()

-- Prevent single-quote auto-pairing on Rust lifetimes like &'a or <'a>
vim.api.nvim_create_autocmd('FileType', {
  pattern = 'rust',
  group = vim.api.nvim_create_augroup('config-rust-pairs', { clear = true }),
  callback = function(ev)
    pairs.map_buf(ev.buf, 'i', "'", {
      action = 'closeopen',
      pair = "''",
      neigh_pattern = '[^%a\\&<].',
      register = { cr = false },
    })
  end,
})

local statusline = require 'mini.statusline'
statusline.setup { use_icons = vim.g.have_nerd_font }
---@diagnostic disable-next-line: duplicate-set-field
statusline.section_location = function() return '%2l:%-2v' end
