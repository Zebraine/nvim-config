-- Neovim entry point: delegates to modular config and plugin files

vim.loader.enable()

require 'config.options'
require 'config.keymaps'
require 'config.autocmds'
require 'config.neovide'
require 'plugins'
require 'config.lsp'
