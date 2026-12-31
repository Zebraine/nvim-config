-- AI inline code completion via minuet-ai.nvim (DeepSeek FIM)
-- Toggle state persists across restarts and syncs across concurrent Neovim instances

vim.pack.add { 'https://github.com/milanglacier/minuet-ai.nvim' }

local state_file = vim.fs.joinpath(vim.fn.stdpath 'state', 'minuet-enabled')
local cached_mtime = -1
local enabled = true

local function sync_state_from_disk()
  local stat = vim.uv.fs_stat(state_file)
  if not stat then return end
  local mtime = (stat.mtime.sec or 0) * 1e9 + (stat.mtime.nsec or 0)
  if mtime == cached_mtime then return end
  cached_mtime = mtime

  local ok, lines = pcall(vim.fn.readfile, state_file)
  if ok and lines[1] then
    local val = vim.trim(lines[1])
    if val == '0' or val == 'false' then
      enabled = false
    elseif val == '1' or val == 'true' then
      enabled = true
    end
  end
end

local function save_state_to_disk(val)
  vim.fn.mkdir(vim.fs.dirname(state_file), 'p')
  vim.fn.writefile({ val and '1' or '0' }, state_file)
  local stat = vim.uv.fs_stat(state_file)
  if stat then cached_mtime = (stat.mtime.sec or 0) * 1e9 + (stat.mtime.nsec or 0) end
end

sync_state_from_disk()

require('minuet').setup {
  provider = 'openai_fim_compatible',
  n_completions = 1,
  context_window = 16000,
  throttle = 1000,
  debounce = 400,
  request_timeout = 5,
  notify = 'warn',
  enable_predicates = {
    function()
      sync_state_from_disk()
      return enabled
    end,
  },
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

local function toggle_minuet()
  sync_state_from_disk()
  enabled = not enabled
  save_state_to_disk(enabled)
  if not enabled then pcall(function() require('minuet.virtualtext').action.dismiss() end) end
  vim.notify('Minuet AI 自动补全: ' .. (enabled and '已开启' or '已关闭') .. '（已持久化）', vim.log.levels.INFO)
end

-- Keep concurrent Neovim/Neovide instances in sync when switching focus
vim.api.nvim_create_autocmd({ 'FocusGained', 'InsertEnter' }, {
  desc = 'Sync Minuet AI enabled state across Neovim instances',
  group = vim.api.nvim_create_augroup('config-minuet-state-sync', { clear = true }),
  callback = sync_state_from_disk,
})

vim.keymap.set('n', '<leader>ta', toggle_minuet, { desc = '[T]oggle [A]I completion (persisted)' })
