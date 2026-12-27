-- Neovide GUI configuration (transparency, background blur, visual polish)
if not vim.g.neovide then return end

-- Window transparency
vim.g.neovide_opacity = 0.85
vim.g.neovide_normal_opacity = 0.85

-- Background & floating window blur
vim.g.neovide_window_blurred = true
vim.g.neovide_floating_blur_amount_x = 4.0
vim.g.neovide_floating_blur_amount_y = 4.0
vim.g.neovide_floating_shadow = true
vim.g.neovide_floating_z_height = 10
vim.g.neovide_light_angle_degrees = 45
vim.g.neovide_light_radius = 5

-- Enable slight translucency on floats/popups so Neovide floating blur takes effect
vim.o.winblend = 15
vim.o.pumblend = 15

-- Padding & UX polish
-- Keep padding at 0 and fill fractional bottom grid remainder so no blank gap appears below statusline/cmdline
vim.g.neovide_padding_top = 0
vim.g.neovide_padding_bottom = 0
vim.g.neovide_padding_right = 0
vim.g.neovide_padding_left = 0
vim.g.neovide_fill_bottom_background = true
vim.g.neovide_hide_mouse_when_typing = true
vim.g.neovide_remember_window_size = true
vim.g.neovide_scroll_animation_length = 0.2
vim.g.neovide_cursor_animation_length = 0.08
