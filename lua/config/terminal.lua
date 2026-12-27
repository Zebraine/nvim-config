-- Persistent toggleable right-side terminal

local term_buf = nil
local term_win = nil

local function open_right_split()
  vim.cmd 'botright vsplit'
  local width = math.max(40, math.floor(vim.o.columns * 0.4))
  vim.api.nvim_win_set_width(0, width)
end

local function toggle_right_terminal()
  -- If the terminal window is open, hide it while keeping the shell alive
  if term_win and vim.api.nvim_win_is_valid(term_win) then
    vim.api.nvim_win_close(term_win, true)
    term_win = nil
    return
  end

  open_right_split()
  term_win = vim.api.nvim_get_current_win()

  if term_buf and vim.api.nvim_buf_is_valid(term_buf) then
    vim.api.nvim_win_set_buf(term_win, term_buf)
  else
    vim.cmd.terminal()
    term_buf = vim.api.nvim_get_current_buf()
  end

  vim.cmd.startinsert()
end

local function new_right_terminal()
  open_right_split()
  vim.cmd.terminal()
  vim.cmd.startinsert()
end

-- Clean UI for terminal buffers
vim.api.nvim_create_autocmd('TermOpen', {
  desc = 'Configure terminal window UI',
  group = vim.api.nvim_create_augroup('config-terminal', { clear = true }),
  callback = function()
    vim.opt_local.number = false
    vim.opt_local.relativenumber = false
    vim.opt_local.signcolumn = 'no'
    vim.opt_local.list = false
  end,
})

vim.keymap.set('n', '<leader>tt', toggle_right_terminal, { desc = '[T]oggle right [T]erminal' })
vim.keymap.set('n', '<leader>tT', new_right_terminal, { desc = 'Open new right [T]erminal' })
