-- Code formatting via conform.nvim (C, Lua, Rust)

vim.pack.add { 'https://github.com/stevearc/conform.nvim' }

require('conform').setup {
  notify_on_error = false,
  format_on_save = function(bufnr)
    -- Avoid cursor jumps or broken syntax formatting while auto-saving in insert mode
    if vim.api.nvim_get_mode().mode:sub(1, 1) == 'i' then return nil end

    local enabled_filetypes = {
      c = true,
      cpp = true,
      jai = true,
      lua = true,
      rust = true,
    }
    if enabled_filetypes[vim.bo[bufnr].filetype] then return { timeout_ms = 500, lsp_format = 'fallback' } end
    return nil
  end,
  default_format_opts = {
    lsp_format = 'fallback',
  },
  formatters = {
    jaifmt = {
      command = 'jaifmt',
      args = { '--stdin' },
      stdin = true,
    },
  },
  formatters_by_ft = {
    c = { 'clang-format' },
    cpp = { 'clang-format' },
    jai = { 'jaifmt' },
    lua = { 'stylua' },
    rust = { 'rustfmt', lsp_format = 'fallback' },
  },
}

vim.keymap.set({ 'n', 'v' }, '<leader>f', function() require('conform').format { async = true } end, { desc = '[F]ormat buffer' })
