-- Jai language support via matteopolak/jacket.nvim (jailsp, syntax, indent, :Jai commands)

vim.pack.add { 'https://github.com/matteopolak/jacket.nvim' }

require('jai').setup {
  -- Formatting on save is handled by conform.nvim (which skips insert-mode auto-save)
  format_on_save = false,
}
