-- Smart cd powered by zoxide: `:Z <query>` command + Telescope project picker (`<leader>sp`)

if vim.fn.executable 'zoxide' == 0 then return end

local project = require 'config.project'

local function has_files(dir, depth)
  depth = depth or 0
  if depth > 4 then return false end
  for name, kind in vim.fs.dir(dir) do
    if name ~= '.git' then
      if kind == 'file' or kind == 'link' then return true end
      if kind == 'directory' and has_files(vim.fs.joinpath(dir, name), depth + 1) then return true end
    end
  end
  return false
end

local function cd_to(dir, open_files)
  if not dir or dir == '' then return end
  if vim.fn.isdirectory(dir) ~= 1 then
    vim.notify('Directory not found: ' .. dir, vim.log.levels.WARN)
    return
  end

  local target = project.resolve_root(dir) or dir
  vim.cmd('silent cd ' .. vim.fn.fnameescape(target))

  if open_files then
    if has_files(target) then
      vim.notify('cd -> ' .. target, vim.log.levels.INFO)
      local ok, builtin = pcall(require, 'telescope.builtin')
      if ok then builtin.find_files { cwd = target } end
    else
      vim.notify('cd -> ' .. target .. ' (目录暂无文件)', vim.log.levels.INFO)
    end
    return
  end

  vim.notify('cd -> ' .. target, vim.log.levels.INFO)
end

local function pick_zoxide()
  local res = vim.system({ 'zoxide', 'query', '-l' }, { text = true }):wait()
  if res.code ~= 0 then
    vim.notify('zoxide query failed: ' .. (res.stderr or ''), vim.log.levels.ERROR)
    return
  end

  local dirs = vim.split(res.stdout or '', '\n', { trimempty = true })
  if #dirs == 0 then
    vim.notify('zoxide has no recorded directories yet', vim.log.levels.INFO)
    return
  end

  local pickers = require 'telescope.pickers'
  local finders = require 'telescope.finders'
  local conf = require('telescope.config').values
  local actions = require 'telescope.actions'
  local action_state = require 'telescope.actions.state'

  pickers
    .new({}, {
      prompt_title = 'Zoxide Projects (<CR>: cd + files, <C-o>: cd only)',
      finder = finders.new_table { results = dirs },
      sorter = conf.generic_sorter {},
      attach_mappings = function(prompt_bufnr, map)
        local function select_dir(open_files)
          local selection = action_state.get_selected_entry()
          actions.close(prompt_bufnr)
          if selection and selection[1] then cd_to(selection[1], open_files) end
        end

        actions.select_default:replace(function() select_dir(true) end)
        map({ 'i', 'n' }, '<C-o>', function() select_dir(false) end)
        return true
      end,
    })
    :find()
end

-- :Z [keywords...] — smart cd via zoxide (no args opens Telescope picker)
vim.api.nvim_create_user_command('Z', function(opts)
  if #opts.fargs == 0 then
    pick_zoxide()
    return
  end

  local cmd = { 'zoxide', 'query', '--' }
  vim.list_extend(cmd, opts.fargs)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then
    vim.notify('zoxide: no match for "' .. opts.args .. '"', vim.log.levels.WARN)
    return
  end

  local target = vim.trim(res.stdout or '')
  cd_to(target, false)
end, {
  nargs = '*',
  desc = 'Smart cd via zoxide',
  complete = function(arg_lead)
    local cmd = arg_lead ~= '' and { 'zoxide', 'query', '-l', '--', arg_lead } or { 'zoxide', 'query', '-l' }
    local res = vim.system(cmd, { text = true }):wait()
    if res.code ~= 0 then return {} end
    return vim.split(res.stdout or '', '\n', { trimempty = true })
  end,
})

-- Sync regular :cd changes back into zoxide frecency database
vim.api.nvim_create_autocmd('DirChanged', {
  desc = 'Record directory changes in zoxide',
  group = vim.api.nvim_create_augroup('config-zoxide-add', { clear = true }),
  callback = function(ev)
    if ev.match ~= 'global' then return end
    local cwd = vim.fn.getcwd()
    if cwd ~= '' and vim.fn.isdirectory(cwd) == 1 then vim.system { 'zoxide', 'add', cwd } end
  end,
})

vim.keymap.set('n', '<leader>sp', pick_zoxide, { desc = '[S]earch [P]rojects (zoxide)' })
