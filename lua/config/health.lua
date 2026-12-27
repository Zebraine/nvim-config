-- Custom :checkhealth config module for C, Lua, and Rust development

local function check_version()
  local verstr = tostring(vim.version())
  if not vim.version.ge then
    vim.health.error(string.format("Neovim out of date: '%s'. Upgrade to latest stable or nightly", verstr))
    return
  end

  if vim.version.ge(vim.version(), '0.12') then
    vim.health.ok(string.format("Neovim version is '%s'", verstr))
  else
    vim.health.error(string.format("Neovim out of date: '%s'. Requires >= 0.12", verstr))
  end
end

local function check_executables(title, exes)
  vim.health.start(title)
  for _, exe in ipairs(exes) do
    if vim.fn.executable(exe) == 1 then
      vim.health.ok(string.format("Found executable: '%s' (%s)", exe, vim.fn.exepath(exe)))
    else
      vim.health.warn(string.format("Missing executable: '%s'", exe))
    end
  end
end

return {
  check = function()
    vim.health.start 'config: core'
    check_version()

    check_executables('config: general CLI tools', { 'git', 'make', 'unzip', 'rg', 'fd', 'zoxide', 'tree-sitter' })
    check_executables('config: C toolchain', { 'clangd', 'clang-format', 'gcc' })
    check_executables('config: Lua toolchain', { 'lua-language-server', 'stylua' })
    check_executables('config: Rust toolchain', { 'rust-analyzer', 'rustfmt', 'cargo', 'rustc' })
  end,
}
