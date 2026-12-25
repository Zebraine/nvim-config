-- Core Neovim options and global settings
-- Must be loaded before plugins so leader keys take effect

vim.g.mapleader = ' '
vim.g.maplocalleader = ' '

-- Enable Nerd Font icons (matches Neovide JetBrainsMono Nerd Font)
vim.g.have_nerd_font = true

-- Treat .h header files as C instead of C++
vim.g.c_syntax_for_h = true

-- Line numbers
vim.o.number = true
-- vim.o.relativenumber = true

-- Interaction & UI
vim.o.mouse = 'a'
vim.o.showmode = false
vim.o.signcolumn = 'yes'
vim.o.cursorline = true
vim.o.winborder = 'rounded'
vim.o.confirm = true

-- Sync clipboard between OS and Neovim after UiEnter
vim.schedule(function() vim.o.clipboard = 'unnamedplus' end)

-- Indentation & scrolling
vim.o.breakindent = true
vim.o.smoothscroll = true
vim.o.scrolloff = 10

-- Splits
vim.o.splitright = true
vim.o.splitbelow = true

-- Search
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.inccommand = 'split'

-- Persistence & responsiveness
vim.o.undofile = true
vim.o.updatetime = 250
vim.o.timeoutlen = 300

-- Whitespace display
vim.o.list = true
vim.opt.listchars = { tab = '» ', trail = '·', nbsp = '␣' }

-- Disable unused legacy remote plugin providers
vim.g.loaded_node_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_python3_provider = 0
vim.g.loaded_ruby_provider = 0
