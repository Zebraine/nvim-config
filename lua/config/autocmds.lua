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
-- Also flushes LSP diagnostics upon idle auto-save even while remaining in insert mode
do
  local autosave_delay_ms = 1000
  local timers = {}
  local saved_in_insert = {}

  local function cancel_timer(buf)
    local timer = timers[buf]
    if timer then
      timer:stop()
      if not timer:is_closing() then timer:close() end
      timers[buf] = nil
    end
  end

  local function show_diagnostics_in_insert(buf, ns)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    if ns then
      vim.diagnostic.show(ns, buf, nil, { update_in_insert = true })
    else
      vim.diagnostic.show(nil, buf, nil, { update_in_insert = true })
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
        if mode == 'i' then
          saved_in_insert[buf] = true
          show_diagnostics_in_insert(buf)
        end
      end)
    )
  end

  local autosave_group = vim.api.nvim_create_augroup('config-autosave', { clear = true })

  vim.api.nvim_create_autocmd({ 'TextChanged', 'TextChangedI', 'InsertLeave' }, {
    desc = 'Auto-save buffer after 1000ms pause',
    group = autosave_group,
    callback = function(ev)
      if ev.event == 'TextChangedI' or ev.event == 'InsertLeave' then saved_in_insert[ev.buf] = nil end
      schedule_autosave(ev.buf)
    end,
  })

  vim.api.nvim_create_autocmd('DiagnosticChanged', {
    desc = 'Show diagnostics arriving after idle auto-save in insert mode',
    group = autosave_group,
    callback = function(ev)
      if not saved_in_insert[ev.buf] then return end
      if vim.api.nvim_get_mode().mode:sub(1, 1) ~= 'i' then
        saved_in_insert[ev.buf] = nil
        return
      end
      show_diagnostics_in_insert(ev.buf, ev.data and ev.data.namespace)
    end,
  })

  vim.api.nvim_create_autocmd({ 'BufWritePre', 'BufUnload', 'BufWipeout' }, {
    desc = 'Cancel pending auto-save timer',
    group = autosave_group,
    callback = function(ev)
      cancel_timer(ev.buf)
      if ev.event ~= 'BufWritePre' then saved_in_insert[ev.buf] = nil end
    end,
  })
end

-- Proportionally scale all split windows when the outer Neovim/Neovide window resizes
do
  local last_cols = vim.o.columns
  local last_lines = vim.o.lines
  local ratios = {}
  local applying_resize = false

  local function avail_lines()
    local status_lines = vim.o.laststatus > 0 and 1 or 0
    local tab_lines = (vim.o.showtabline == 2 or (vim.o.showtabline == 1 and #vim.api.nvim_list_tabpages() > 1)) and 1 or 0
    return math.max(1, vim.o.lines - vim.o.cmdheight - status_lines - tab_lines)
  end

  local function normal_wins(tab)
    local wins = {}
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      if vim.api.nvim_win_get_config(win).relative == '' then table.insert(wins, win) end
    end
    return wins
  end

  local function snapshot_ratios()
    if applying_resize or vim.o.columns ~= last_cols or vim.o.lines ~= last_lines then return end

    local cols = math.max(1, vim.o.columns)
    local lines = avail_lines()
    local valid = {}

    for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
      for _, win in ipairs(normal_wins(tab)) do
        valid[win] = true
        local w = vim.api.nvim_win_get_width(win)
        local h = vim.api.nvim_win_get_height(win)
        ratios[win] = {
          w = w / cols,
          h = h / lines,
          split_v = w < cols,
          split_h = h < lines,
        }
      end
    end

    for win in pairs(ratios) do
      if not valid[win] then ratios[win] = nil end
    end
  end

  local function apply_proportional_resize()
    local new_cols = math.max(1, vim.o.columns)
    local new_lines = avail_lines()
    if new_cols == last_cols and new_lines == last_lines then return end

    applying_resize = true
    pcall(function()
      for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
        local wins = normal_wins(tab)
        if #wins > 1 then
          -- Apply widths left-to-right, skipping the rightmost window(s) which absorb the remainder
          table.sort(wins, function(a, b) return vim.api.nvim_win_get_position(a)[2] < vim.api.nvim_win_get_position(b)[2] end)
          for _, win in ipairs(wins) do
            local r = ratios[win]
            if r and r.split_v then vim.api.nvim_win_set_width(win, math.max(1, math.floor(r.w * new_cols + 0.5))) end
          end

          -- Apply heights top-to-bottom for horizontally split windows
          table.sort(wins, function(a, b) return vim.api.nvim_win_get_position(a)[1] < vim.api.nvim_win_get_position(b)[1] end)
          for _, win in ipairs(wins) do
            local r = ratios[win]
            if r and r.split_h then vim.api.nvim_win_set_height(win, math.max(1, math.floor(r.h * new_lines + 0.5))) end
          end
        end
      end
    end)

    last_cols = vim.o.columns
    last_lines = vim.o.lines
    vim.schedule(function() applying_resize = false end)
  end

  local resize_group = vim.api.nvim_create_augroup('config-proportional-resize', { clear = true })

  vim.api.nvim_create_autocmd({ 'VimEnter', 'WinNew', 'WinClosed', 'WinResized', 'TabEnter' }, {
    desc = 'Snapshot split window proportions',
    group = resize_group,
    callback = function() vim.schedule(snapshot_ratios) end,
  })

  vim.api.nvim_create_autocmd('VimResized', {
    desc = 'Scale split windows proportionally on outer window resize',
    group = resize_group,
    callback = apply_proportional_resize,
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
