-- Yazi-style project navigator sorted by zoxide frecency + `:Z <query>` smart cd
-- Starts at ~/Projects (fallback ~/项目 -> cwd). Falls back to alphabetical sort if zoxide is unavailable.

local project = require 'config.project'

local home = vim.fs.normalize(vim.env.HOME or vim.fn.expand '~')

---@param path string
---@return string
local function canon_path(path) return vim.uv.fs_realpath(path) or vim.fs.normalize(path) end

---@param path string
---@return string
local function display_path(path)
  local norm = vim.fs.normalize(path)
  if norm == home then return '~' end
  if vim.startswith(norm, home .. '/') then return '~' .. norm:sub(#home + 1) end
  return norm
end

---@return string
local function default_start_dir()
  for _, candidate in ipairs { home .. '/Projects', home .. '/项目' } do
    if vim.fn.isdirectory(candidate) == 1 then return candidate end
  end
  return vim.fn.getcwd()
end

---Load zoxide scores keyed by canonical realpath (combines symlink aliases like ~/Projects and ~/项目).
---@return table<string, number>
local function load_zoxide_scores()
  local scores = {}
  if vim.fn.executable 'zoxide' == 0 then return scores end

  local res = vim.system({ 'zoxide', 'query', '-ls' }, { text = true }):wait()
  if res.code ~= 0 or not res.stdout then return scores end

  for _, line in ipairs(vim.split(res.stdout, '\n', { plain = true, trimempty = true })) do
    local score_str, dir = line:match '^%s*([%d%.]+)%s+(.+)$'
    local score = score_str and tonumber(score_str)
    if score and dir and dir ~= '' then
      local key = canon_path(dir)
      scores[key] = (scores[key] or 0) + score
    end
  end
  return scores
end

---@param dir string
---@param depth? integer
---@return boolean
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

---@param dir string
---@param open_files boolean
---@param snap_root? boolean
local function cd_to(dir, open_files, snap_root)
  if not dir or dir == '' then return end
  if vim.fn.isdirectory(dir) ~= 1 then
    vim.notify('Directory not found: ' .. dir, vim.log.levels.WARN)
    return
  end

  local target = snap_root and (project.resolve_root(dir) or dir) or vim.fs.normalize(dir)
  vim.cmd('silent cd ' .. vim.fn.fnameescape(target))

  if open_files then
    if has_files(target) then
      vim.notify('cd -> ' .. display_path(target), vim.log.levels.INFO)
      local ok, builtin = pcall(require, 'telescope.builtin')
      if ok then builtin.find_files { cwd = target } end
    else
      vim.notify('cd -> ' .. display_path(target) .. ' (目录暂无文件)', vim.log.levels.INFO)
    end
    return
  end

  vim.notify('cd -> ' .. display_path(target), vim.log.levels.INFO)
end

---@class NavEntry
---@field name string
---@field path string
---@field is_dir boolean
---@field score number

---@param dir string
---@param scores table<string, number>
---@param show_hidden boolean
---@return NavEntry[]
local function list_entries(dir, scores, show_hidden)
  local dirs, files = {}, {}
  local ok_iter, iter, iter_state = pcall(vim.fs.dir, dir)
  if not ok_iter or not iter then return {} end

  for name, kind in iter, iter_state do
    if show_hidden or not vim.startswith(name, '.') then
      local full = vim.fs.joinpath(dir, name)
      local is_dir = kind == 'directory' or (kind == 'link' and vim.fn.isdirectory(full) == 1)
      if is_dir then
        local score = scores[canon_path(full)] or 0
        table.insert(dirs, { name = name, path = full, is_dir = true, score = score })
      else
        table.insert(files, { name = name, path = full, is_dir = false, score = 0 })
      end
    end
  end

  table.sort(dirs, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    local al, bl = a.name:lower(), b.name:lower()
    if al ~= bl then return al < bl end
    return a.name < b.name
  end)

  table.sort(files, function(a, b)
    local al, bl = a.name:lower(), b.name:lower()
    if al ~= bl then return al < bl end
    return a.name < b.name
  end)

  vim.list_extend(dirs, files)
  return dirs
end

---@param path string
---@param max_lines integer
---@return string[] lines, boolean is_binary
local function read_file_preview(path, max_lines)
  local fd = vim.uv.fs_open(path, 'r', 438)
  if not fd then return { '[Cannot read file]' }, true end
  local chunk = vim.uv.fs_read(fd, 8192, 0)
  vim.uv.fs_close(fd)
  if not chunk or chunk == '' then return { '[Empty file]' }, true end
  if chunk:find('\0', 1, true) then return { '[Binary file]' }, true end

  local lines = vim.split(chunk, '\n', { plain = true })
  if #lines > max_lines then lines = vim.list_slice(lines, 1, max_lines) end
  return lines, false
end

local nav_ns = vim.api.nvim_create_namespace 'config-zoxide-navigator'

---@param entry NavEntry
---@return string icon, string? hl
local function entry_icon(entry)
  if not vim.g.have_nerd_font then return entry.is_dir and '▸ ' or '  ', entry.is_dir and 'Directory' or nil end
  local ok, icons = pcall(require, 'mini.icons')
  if not ok then return entry.is_dir and '▸ ' or '  ', entry.is_dir and 'Directory' or nil end
  local icon, hl = icons.get(entry.is_dir and 'directory' or 'file', entry.name)
  return (icon or '') .. ' ', hl
end

---@param start_dir? string
local function open_navigator(start_dir)
  local scores = load_zoxide_scores()
  local cur_dir = vim.fs.normalize(start_dir or default_start_dir())
  if vim.fn.isdirectory(cur_dir) ~= 1 then cur_dir = vim.fn.getcwd() end

  local show_hidden = false
  local history = {} ---@type table<string, string>
  local cur_entries = {} ---@type NavEntry[]
  local prev_win = vim.api.nvim_get_current_win()

  local total_w = math.max(60, math.floor(vim.o.columns * 0.84))
  local total_h = math.max(14, math.floor((vim.o.lines - vim.o.cmdheight - 2) * 0.8))
  local row = math.max(1, math.floor((vim.o.lines - total_h) / 2) - 1)
  local col = math.max(0, math.floor((vim.o.columns - total_w) / 2))

  -- 3-column Yazi layout: parent | current | preview
  local gap = 2 -- rounded border takes 2 columns per pane
  local inner_w = total_w - gap * 3
  local parent_w = math.max(16, math.floor(inner_w * 0.22))
  local curr_w = math.max(24, math.floor(inner_w * 0.42))
  local preview_w = math.max(18, inner_w - parent_w - curr_w)

  local function make_buf()
    local b = vim.api.nvim_create_buf(false, true)
    vim.bo[b].buftype = 'nofile'
    vim.bo[b].bufhidden = 'wipe'
    vim.bo[b].swapfile = false
    vim.bo[b].modifiable = false
    return b
  end

  local parent_buf = make_buf()
  local curr_buf = make_buf()
  local preview_buf = make_buf()

  local parent_win = vim.api.nvim_open_win(parent_buf, false, {
    relative = 'editor',
    row = row,
    col = col,
    width = parent_w,
    height = total_h,
    style = 'minimal',
    border = 'rounded',
    title = ' Parent ',
    title_pos = 'center',
    focusable = false,
  })

  local curr_win = vim.api.nvim_open_win(curr_buf, true, {
    relative = 'editor',
    row = row,
    col = col + parent_w + gap,
    width = curr_w,
    height = total_h,
    style = 'minimal',
    border = 'rounded',
    title = ' ' .. display_path(cur_dir) .. ' ',
    title_pos = 'left',
    footer = ' h/l:nav  <CR>:open/cd  c:cd  /:find  .:hidden  q:quit ',
    footer_pos = 'center',
  })

  local preview_win = vim.api.nvim_open_win(preview_buf, false, {
    relative = 'editor',
    row = row,
    col = col + parent_w + gap + curr_w + gap,
    width = preview_w,
    height = total_h,
    style = 'minimal',
    border = 'rounded',
    title = ' Preview ',
    title_pos = 'center',
    focusable = false,
  })

  for _, w in ipairs { parent_win, curr_win, preview_win } do
    vim.wo[w].wrap = false
    vim.wo[w].number = false
    vim.wo[w].relativenumber = false
    vim.wo[w].signcolumn = 'no'
  end
  vim.wo[curr_win].cursorline = true

  local closed = false
  local function close()
    if closed then return end
    closed = true
    for _, w in ipairs { parent_win, curr_win, preview_win } do
      if vim.api.nvim_win_is_valid(w) then vim.api.nvim_win_close(w, true) end
    end
    if vim.api.nvim_win_is_valid(prev_win) then vim.api.nvim_set_current_win(prev_win) end
  end

  ---@param buf integer
  ---@param entries NavEntry[]
  ---@param highlight_name? string
  ---@param show_scores boolean
  local function render_list(buf, entries, highlight_name, show_scores)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local lines = {}
    local marks = {}
    local active_line = nil

    if #entries == 0 then
      lines = { '  (empty)' }
    else
      for i, entry in ipairs(entries) do
        local icon, icon_hl = entry_icon(entry)
        local suffix = entry.is_dir and '/' or ''
        local text = ' ' .. icon .. entry.name .. suffix
        table.insert(lines, text)
        table.insert(marks, {
          row = i - 1,
          icon_end = 1 + #icon,
          icon_hl = icon_hl,
          is_dir = entry.is_dir,
          score = show_scores and entry.score or 0,
        })
        if highlight_name and entry.name == highlight_name then active_line = i end
      end
    end

    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false

    vim.api.nvim_buf_clear_namespace(buf, nav_ns, 0, -1)
    for _, m in ipairs(marks) do
      if m.icon_hl then vim.api.nvim_buf_set_extmark(buf, nav_ns, m.row, 1, {
        end_col = m.icon_end,
        hl_group = m.icon_hl,
      }) end
      if m.is_dir then
        vim.api.nvim_buf_set_extmark(buf, nav_ns, m.row, m.icon_end, {
          end_col = #lines[m.row + 1],
          hl_group = 'Directory',
        })
      end
      if m.score > 0 then
        local badge = m.score >= 10 and string.format(' %.0f', m.score) or string.format(' %.1f', m.score)
        vim.api.nvim_buf_set_extmark(buf, nav_ns, m.row, 0, {
          virt_text = { { badge, 'Comment' } },
          virt_text_pos = 'right_align',
        })
      end
    end

    if active_line then vim.api.nvim_buf_set_extmark(buf, nav_ns, active_line - 1, 0, {
      line_hl_group = 'Visual',
    }) end

    return active_line
  end

  local function current_entry()
    if #cur_entries == 0 or not vim.api.nvim_win_is_valid(curr_win) then return nil end
    local lnum = vim.api.nvim_win_get_cursor(curr_win)[1]
    return cur_entries[lnum]
  end

  local function render_preview()
    if not vim.api.nvim_buf_is_valid(preview_buf) or not vim.api.nvim_win_is_valid(preview_win) then return end
    local entry = current_entry()
    vim.api.nvim_buf_clear_namespace(preview_buf, nav_ns, 0, -1)
    pcall(vim.treesitter.stop, preview_buf)
    vim.bo[preview_buf].syntax = ''

    if not entry then
      vim.bo[preview_buf].modifiable = true
      vim.api.nvim_buf_set_lines(preview_buf, 0, -1, false, { '  (empty)' })
      vim.bo[preview_buf].modifiable = false
      vim.api.nvim_win_set_config(preview_win, { title = ' Preview ', title_pos = 'center' })
      return
    end

    if entry.is_dir then
      local sub = list_entries(entry.path, scores, show_hidden)
      render_list(preview_buf, sub, nil, true)
      vim.api.nvim_win_set_config(preview_win, { title = ' ' .. entry.name .. '/ ', title_pos = 'left' })
    else
      local lines, is_binary = read_file_preview(entry.path, total_h)
      vim.bo[preview_buf].modifiable = true
      vim.api.nvim_buf_set_lines(preview_buf, 0, -1, false, lines)
      vim.bo[preview_buf].modifiable = false
      vim.api.nvim_win_set_config(preview_win, { title = ' ' .. entry.name .. ' ', title_pos = 'left' })

      if not is_binary then
        local ft = vim.filetype.match { filename = entry.path, buf = preview_buf }
        if ft then
          local lang = vim.treesitter.language.get_lang(ft)
          if not (lang and pcall(vim.treesitter.start, preview_buf, lang)) then pcall(function() vim.bo[preview_buf].syntax = ft end) end
        end
      end
    end
  end

  local function render_all(select_name)
    -- Parent pane
    local parent_dir = vim.fs.dirname(cur_dir)
    if parent_dir and parent_dir ~= cur_dir then
      local base = vim.fs.basename(cur_dir)
      local parent_entries = list_entries(parent_dir, scores, show_hidden)
      local parent_line = render_list(parent_buf, parent_entries, base, false)
      vim.api.nvim_win_set_config(parent_win, { title = ' ' .. display_path(parent_dir) .. ' ', title_pos = 'left' })
      if parent_line and vim.api.nvim_win_is_valid(parent_win) then pcall(vim.api.nvim_win_set_cursor, parent_win, { parent_line, 0 }) end
    else
      vim.bo[parent_buf].modifiable = true
      vim.api.nvim_buf_set_lines(parent_buf, 0, -1, false, { '  /' })
      vim.bo[parent_buf].modifiable = false
      vim.api.nvim_win_set_config(parent_win, { title = ' / ', title_pos = 'center' })
    end

    -- Current pane
    cur_entries = list_entries(cur_dir, scores, show_hidden)
    render_list(curr_buf, cur_entries, nil, true)
    vim.api.nvim_win_set_config(curr_win, { title = ' ' .. display_path(cur_dir) .. ' ', title_pos = 'left' })

    local target_name = select_name or history[cur_dir]
    local target_line = 1
    if target_name then
      for i, e in ipairs(cur_entries) do
        if e.name == target_name then
          target_line = i
          break
        end
      end
    end
    if vim.api.nvim_win_is_valid(curr_win) then pcall(vim.api.nvim_win_set_cursor, curr_win, { target_line, 0 }) end

    render_preview()
  end

  local function remember_cursor()
    local e = current_entry()
    if e then history[cur_dir] = e.name end
  end

  local function go_parent()
    local parent_dir = vim.fs.dirname(cur_dir)
    if not parent_dir or parent_dir == cur_dir then return end
    remember_cursor()
    local child_name = vim.fs.basename(cur_dir)
    cur_dir = parent_dir
    render_all(child_name)
  end

  local function enter_selected()
    local e = current_entry()
    if not e then return end
    if e.is_dir then
      remember_cursor()
      cur_dir = e.path
      render_all()
    else
      local path = e.path
      close()
      vim.cmd.edit(vim.fn.fnameescape(path))
    end
  end

  local function confirm_selected(open_files)
    local e = current_entry()
    if e and not e.is_dir then
      local path = e.path
      close()
      vim.cmd.edit(vim.fn.fnameescape(path))
      return
    end
    local target = (e and e.is_dir) and e.path or cur_dir
    close()
    cd_to(target, open_files, false)
  end

  local function map(lhs, rhs, desc) vim.keymap.set('n', lhs, rhs, { buffer = curr_buf, silent = true, nowait = true, desc = desc }) end

  map('h', go_parent, 'Parent directory')
  map('<Left>', go_parent, 'Parent directory')
  map('<BS>', go_parent, 'Parent directory')
  map('l', enter_selected, 'Enter directory / open file')
  map('<Right>', enter_selected, 'Enter directory / open file')
  map('<CR>', function() confirm_selected(true) end, 'Open file or cd + find files')
  map('c', function() confirm_selected(false) end, 'cd into selected directory')
  map('<C-o>', function() confirm_selected(false) end, 'cd into selected directory')
  map('.', function()
    remember_cursor()
    show_hidden = not show_hidden
    render_all()
  end, 'Toggle hidden files')
  map('~', function()
    remember_cursor()
    cur_dir = home
    render_all()
  end, 'Jump to home directory')
  map('p', function()
    remember_cursor()
    cur_dir = default_start_dir()
    render_all()
  end, 'Jump to ~/Projects')
  map('/', function()
    local dir = cur_dir
    close()
    local ok, builtin = pcall(require, 'telescope.builtin')
    if ok then builtin.find_files { cwd = dir } end
  end, 'Fuzzy find files in current directory')
  map('q', close, 'Close project navigator')
  map('<Esc>', close, 'Close project navigator')

  local group = vim.api.nvim_create_augroup('config-zoxide-nav', { clear = true })
  vim.api.nvim_create_autocmd('CursorMoved', {
    buffer = curr_buf,
    group = group,
    callback = function()
      remember_cursor()
      render_preview()
    end,
  })
  vim.api.nvim_create_autocmd({ 'WinLeave', 'BufLeave' }, {
    buffer = curr_buf,
    group = group,
    once = true,
    callback = close,
  })

  render_all()
end

-- :Z [keywords...] — smart cd via zoxide (no args opens Yazi-style project navigator)
vim.api.nvim_create_user_command('Z', function(opts)
  if #opts.fargs == 0 then
    open_navigator()
    return
  end

  if vim.fn.executable 'zoxide' == 0 then
    vim.notify('zoxide is not installed', vim.log.levels.WARN)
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
  cd_to(target, false, true)
end, {
  nargs = '*',
  desc = 'Smart cd via zoxide (or open Yazi-style project navigator)',
  complete = function(arg_lead)
    if vim.fn.executable 'zoxide' == 0 then return {} end
    local cmd = arg_lead ~= '' and { 'zoxide', 'query', '-l', '--', arg_lead } or { 'zoxide', 'query', '-l' }
    local res = vim.system(cmd, { text = true }):wait()
    if res.code ~= 0 then return {} end
    return vim.split(res.stdout or '', '\n', { trimempty = true })
  end,
})

-- Sync regular :cd changes back into zoxide frecency database
if vim.fn.executable 'zoxide' == 1 then
  vim.api.nvim_create_autocmd('DirChanged', {
    desc = 'Record directory changes in zoxide',
    group = vim.api.nvim_create_augroup('config-zoxide-add', { clear = true }),
    callback = function(ev)
      if ev.match ~= 'global' then return end
      local cwd = vim.fn.getcwd()
      if cwd ~= '' and vim.fn.isdirectory(cwd) == 1 then vim.system { 'zoxide', 'add', cwd } end
    end,
  })
end

vim.keymap.set('n', '<leader>sp', function() open_navigator() end, { desc = '[S]earch [P]rojects (Yazi + zoxide)' })
