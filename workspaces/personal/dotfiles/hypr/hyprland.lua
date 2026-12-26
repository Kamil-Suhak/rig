-- Hyprland 0.57+ modular Lua configuration.
-- Edit modules under ~/.config/hypr/modules/, keybinds.lua, or theme presets in rig/configs/theme/.

local hypr_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr"

dofile(hypr_dir .. "/modules/monitors.lua")
dofile(hypr_dir .. "/modules/env.lua")
dofile(hypr_dir .. "/modules/autostart.lua")
dofile(hypr_dir .. "/modules/input.lua")
dofile(hypr_dir .. "/modules/rules.lua")
dofile(hypr_dir .. "/theme.lua")
dofile(hypr_dir .. "/keybinds.lua")
