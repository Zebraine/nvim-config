-- Neovim entry point: delegates to modular config and plugin files

vim.loader.enable()

require 'config.env'
require 'config.options'
require 'config.keymaps'
require 'config.autocmds'
require 'config.project'
require 'config.neovide'
require 'config.terminal'
require 'plugins'
require 'config.zoxide'
require 'config.lsp'
