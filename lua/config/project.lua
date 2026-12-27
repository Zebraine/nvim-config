-- Automatic project root detection and working directory synchronization
-- Supports standard VCS/build markers plus ~/(项目|Projects)/(remote/)?<Language>/<Project>

local M = {}

local home = vim.fs.normalize(vim.env.HOME or vim.fn.expand '~')

local ignored_prefixes = {
  '/usr/',
  '/lib/',
  '/etc/',
  '/proc/',
  '/sys/',
  home .. '/.cargo/registry/',
  home .. '/.rustup/',
  home .. '/.local/share/nvim/',
}

local vcs_markers = { '.git', '.jj' }
local build_markers = { 'Cargo.toml', 'jacket.toml', 'compile_commands.json', 'Makefile', 'CMakeLists.txt', 'pyproject.toml' }

---@param path string
---@return boolean
local function is_ignored(path)
  for _, prefix in ipairs(ignored_prefixes) do
    if vim.startswith(path, prefix) then return true end
  end
  return false
end

---@param dir string
---@return string?
local function match_convention_root(dir)
  for _, base_name in ipairs { '项目', 'Projects' } do
    local base = home .. '/' .. base_name
    local prefix = base .. '/'
    if vim.startswith(dir, prefix) then
      local rel = dir:sub(#prefix + 1)
      local parts = vim.split(rel, '/', { plain = true, trimempty = true })
      if parts[1] == 'remote' then
        if #parts >= 3 then return base .. '/remote/' .. parts[2] .. '/' .. parts[3] end
        return dir
      elseif #parts >= 2 then
        return base .. '/' .. parts[1] .. '/' .. parts[2]
      end
      return dir
    end
  end
  return nil
end

---Resolve the project root for a file or directory path.
---@param path string
---@return string?
function M.resolve_root(path)
  if not path or path == '' then return nil end

  local norm = vim.fs.normalize(vim.fn.fnamemodify(path, ':p'))
  local dir = vim.fn.isdirectory(norm) == 1 and norm or vim.fs.normalize(vim.fn.fnamemodify(norm, ':h'))
  if vim.fn.isdirectory(dir) ~= 1 then return nil end

  -- 1. Prefer VCS root (.git / .jj), avoiding $HOME or filesystem root
  local vcs_root = vim.fs.root(dir, vcs_markers)
  if vcs_root and vcs_root ~= home and vcs_root ~= '/' then return vcs_root end

  -- 2. Next check user convention: ~/(项目|Projects)/(remote/)?<Language>/<Project>
  local conv_root = match_convention_root(dir)
  if conv_root and vim.fn.isdirectory(conv_root) == 1 then return conv_root end

  -- 3. Next check language/build root markers
  local build_root = vim.fs.root(dir, build_markers)
  if build_root and build_root ~= home and build_root ~= '/' then return build_root end

  -- 4. Fallback to the directory itself
  return dir
end

---Sync global working directory to the resolved root of `buf`.
---@param buf integer
function M.sync_to_buf(buf)
  if not vim.api.nvim_buf_is_valid(buf) or vim.bo[buf].buftype ~= '' then return end
  if vim.api.nvim_win_get_config(0).relative ~= '' then return end

  local name = vim.api.nvim_buf_get_name(buf)
  if name == '' then return end

  local norm = vim.fs.normalize(vim.fn.fnamemodify(name, ':p'))
  if is_ignored(norm) then return end

  local target = M.resolve_root(norm)
  if target and vim.fn.getcwd() ~= target then vim.cmd('silent cd ' .. vim.fn.fnameescape(target)) end
end

-- Automatically sync working directory whenever entering a normal file buffer
vim.api.nvim_create_autocmd('BufEnter', {
  desc = 'Auto-sync working directory to current file project root',
  group = vim.api.nvim_create_augroup('config-project-root', { clear = true }),
  callback = function(ev) M.sync_to_buf(ev.buf) end,
})

return M
