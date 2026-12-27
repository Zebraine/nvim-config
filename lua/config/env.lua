-- Load local environment variables from `<config>/.env` (gitignored)
-- Useful for GUI launchers like Neovide that don't inherit shell rc files

local env_file = vim.fs.joinpath(vim.fn.stdpath 'config', '.env')
if vim.fn.filereadable(env_file) ~= 1 then return end

for _, raw_line in ipairs(vim.fn.readfile(env_file)) do
  local line = vim.trim(raw_line)
  if line ~= '' and not vim.startswith(line, '#') then
    line = line:gsub('^export%s+', '')
    local key, val = line:match '^([%w_]+)%s*=%s*(.*)$'
    if key and val then
      val = vim.trim(val)
      local quote = val:sub(1, 1)
      if (quote == '"' or quote == "'") and val:sub(-1) == quote and #val >= 2 then val = val:sub(2, -2) end
      if val ~= '' and (not vim.env[key] or vim.env[key] == '') then vim.env[key] = val end
    end
  end
end
