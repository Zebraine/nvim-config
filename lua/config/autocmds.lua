-- Core autocommands and vim.pack build hooks

-- Highlight text on yank
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('config-highlight-yank', { clear = true }),
  callback = function() (vim.hl.hl_op or vim.hl.on_yank)() end,
})

-- Do not automatically continue comments when pressing o/O
vim.api.nvim_create_autocmd('FileType', {
  desc = 'Disable automatic comment continuation on o/O',
  group = vim.api.nvim_create_augroup('config-formatoptions', { clear = true }),
  callback = function() vim.opt_local.formatoptions:remove 'o' end,
})

-- Auto-save modified file buffers after 1000ms of inactivity
do
  local autosave_delay_ms = 1000
  local timers = {}

  local function cancel_timer(buf)
    local timer = timers[buf]
    if timer then
      timer:stop()
      if not timer:is_closing() then timer:close() end
      timers[buf] = nil
    end
  end

  local function can_autosave(buf)
    if not vim.api.nvim_buf_is_valid(buf) then return false end
    if not vim.bo[buf].modified then return false end
    if vim.bo[buf].buftype ~= '' or not vim.bo[buf].modifiable or vim.bo[buf].readonly then return false end
    local name = vim.api.nvim_buf_get_name(buf)
    if name == '' then return false end
    return vim.fn.isdirectory(vim.fn.fnamemodify(name, ':h')) == 1
  end

  local function schedule_autosave(buf)
    cancel_timer(buf)
    if not can_autosave(buf) then return end

    local timer = vim.uv.new_timer()
    if not timer then return end
    timers[buf] = timer

    timer:start(
      autosave_delay_ms,
      0,
      vim.schedule_wrap(function()
        cancel_timer(buf)
        if not can_autosave(buf) then return end
        local mode = vim.api.nvim_get_mode().mode:sub(1, 1)
        if mode ~= 'n' and mode ~= 'i' then return end
        vim.api.nvim_buf_call(buf, function() vim.cmd 'silent! update' end)
      end)
    )
  end

  local autosave_group = vim.api.nvim_create_augroup('config-autosave', { clear = true })

  vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'InsertLeave' }, {
    desc = 'Auto-save buffer after 1000ms pause',
    group = autosave_group,
    callback = function(ev) schedule_autosave(ev.buf) end,
  })

  vim.api.nvim_create_autocmd({ 'BufWritePre', 'BufUnload', 'BufWipeout' }, {
    desc = 'Cancel pending auto-save timer',
    group = autosave_group,
    callback = function(ev) cancel_timer(ev.buf) end,
  })
end

-- Run build steps after vim.pack installs or updates plugins that need compilation
local function run_build(name, cmd, cwd)
  local result = vim.system(cmd, { cwd = cwd }):wait()
  if result.code ~= 0 then
    local stderr = result.stderr or ''
    local stdout = result.stdout or ''
    local output = stderr ~= '' and stderr or stdout
    if output == '' then output = 'No output from build command.' end
    vim.notify(('Build failed for %s:\n%s'):format(name, output), vim.log.levels.ERROR)
  end
end

vim.api.nvim_create_autocmd('PackChanged', {
  desc = 'Build plugins on install/update',
  group = vim.api.nvim_create_augroup('config-pack-build', { clear = true }),
  callback = function(ev)
    local name = ev.data.spec.name
    local kind = ev.data.kind
    if kind ~= 'install' and kind ~= 'update' then return end

    if name == 'telescope-fzf-native.nvim' and vim.fn.executable 'make' == 1 then
      run_build(name, { 'make' }, ev.data.path)
      return
    end

    if name == 'LuaSnip' then
      if vim.fn.has 'win32' ~= 1 and vim.fn.executable 'make' == 1 then run_build(name, { 'make', 'install_jsregexp' }, ev.data.path) end
      return
    end

    if name == 'nvim-treesitter' then
      if not ev.data.active then vim.cmd.packadd 'nvim-treesitter' end
      vim.cmd 'TSUpdate'
      return
    end
  end,
})
