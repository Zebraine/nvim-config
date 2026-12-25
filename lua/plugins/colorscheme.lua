-- Colorscheme: Rosé Pine (moon variant, Neovide & terminal transparency aware)

vim.pack.add {
  { src = 'https://github.com/rose-pine/neovim', name = 'rose-pine' },
}

require('rose-pine').setup {
  variant = 'moon', -- 'auto', 'main', 'moon', or 'dawn'
  dark_variant = 'moon',
  dim_inactive_windows = false,
  extend_background_behind_borders = true,
  styles = {
    bold = true,
    italic = false,
    -- Keep theme background tint in Neovide so neovide_opacity + window_blurred
    -- render a tinted translucent glass; clear background in terminal emulators.
    transparency = not vim.g.neovide,
  },
}

vim.cmd.colorscheme 'rose-pine'
