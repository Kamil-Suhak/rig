local terminal = "ghostty"
local fileManager = "ghostty -e yazi"
local menu = "qs ipc call dock openCmd '#'"

---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Core window & session actions
hl.bind(mainMod .. " + Return", hl.dsp.window.fullscreen()) -- Toggle fullscreen
hl.bind(mainMod .. " + T",      hl.dsp.exec_cmd(terminal)) -- Open terminal (Ghostty)
local closeWindowBind = hl.bind(mainMod .. " + X", hl.dsp.window.close()) -- Close active window
-- closeWindowBind:set_enabled(false)
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd(fileManager)) -- Open file manager (Yazi)
hl.bind(mainMod .. " + V", hl.dsp.window.float({ action = "toggle" })) -- Toggle floating window
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd(menu)) -- App launcher in CommandDock (Quickshell)
hl.bind("XF86Search", hl.dsp.exec_cmd("qs ipc call dock toggle")) -- Bottom CommandDock (POP Icon Keys Fn+F5)
local metaSpaceDockBind = hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd("qs ipc call dock toggle")) -- Bottom CommandDock (built-in laptop keyboard only)
metaSpaceDockBind:set_enabled(_G.rig_builtin_kbd_enabled == true)
if _G.rig_on_builtin_kbd_change then
    table.insert(_G.rig_on_builtin_kbd_change, function (enabled)
        metaSpaceDockBind:set_enabled(enabled)
    end)
end
hl.bind(mainMod .. " + D", function ()
    local focused_mon_id = nil
    for _, m in ipairs(hl.get_monitors() or {}) do
        if m.focused then
            focused_mon_id = m.id
            break
        end
    end
    local used = {}
    local max_id = 0
    for _, ws in ipairs(hl.get_workspaces() or {}) do
        if not ws.special and ws.id and ws.id > 0 then
            used[ws.id] = true
            if (not focused_mon_id or (ws.monitor and ws.monitor.id == focused_mon_id)) and ws.id > max_id then
                max_id = ws.id
            end
        end
    end
    local next_id = max_id + 1
    while used[next_id] do
        next_id = next_id + 1
    end
    hl.dispatch(hl.dsp.focus({ workspace = next_id }))
end) -- Open next workspace (highest + 1 on focused monitor; POP Icon Keys Fn+F4)
hl.bind(mainMod .. " + slash", hl.dsp.exec_cmd("qs ipc call dock openCmd '/'")) -- CommandDock with '/' prefilled (Quickshell)
hl.bind(mainMod .. " + equal", hl.dsp.exec_cmd("qs ipc call math toggle")) -- Math doodle scratchpad (Quickshell)
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview next")) -- Workspace switcher next (Quickshell)
hl.bind(mainMod .. " + SHIFT + Tab", hl.dsp.exec_cmd("qs ipc call overview prev")) -- Workspace switcher prev (Quickshell)
hl.bind("ALT + Space", hl.dsp.exec_cmd("qs ipc call briefing toggle")) -- News briefing popover (Quickshell)
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("qs ipc call lock lock")) -- Lock screen (Quickshell)
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo()) -- Toggle pseudotile
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit")) -- Toggle split orientation (dwindle)

-- Apps & quick actions
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("ghostty -e agy agentview")) -- Open Antigravity CLI in Agent View
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd("~/code/projects/rig/configs/bin/smart-open --brave-primary --ttl 15")) -- Open Brave Origin (or selected URL within 15s)
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("code")) -- Open VS Code (default profile)
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd("obsidian")) -- Open Obsidian
local showSpotatuiOnOpen = false
hl.on("window.open", function (win)
    if not showSpotatuiOnOpen or not win or win.class ~= "com.spotatui.scratch" then return end
    showSpotatuiOnOpen = false
    local ws = hl.get_workspace("special:spotatui")
    if not ws or not ws.active then
        hl.dispatch(hl.dsp.workspace.toggle_special("spotatui"))
    end
end)
hl.bind(mainMod .. " + S", function ()
    local wins = hl.get_windows({ class = "com.spotatui.scratch" })
    if wins and #wins > 0 then
        hl.dispatch(hl.dsp.workspace.toggle_special("spotatui"))
    else
        showSpotatuiOnOpen = true
        hl.exec_cmd("ghostty --class=com.spotatui.scratch -e spotatui")
    end
end) -- Toggle Spotatui scratchpad (launch if not running)
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("~/.config/hypr/scripts/quick-note.sh")) -- Quick-save raw Obsidian note
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd("qs ipc call keybinds toggle")) -- Show keybinds cheat sheet (Quickshell)
hl.window_rule({ name = "spotatui-scratch", workspace = "special:spotatui", match = { class = "^(com\\.spotatui\\.scratch)$" } })

-- Power menu
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("~/.config/hypr/scripts/powermenu.sh")) -- Power menu (Lock/Suspend/Logout/Reboot/Shutdown)

-- Screenshots & clipboard
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh")) -- Area screenshot (save + copy path & image)
hl.bind(mainMod .. " + CTRL + SHIFT + S", hl.dsp.exec_cmd("mkdir -p ~/Pictures/Screenshots && grim -g \"$(slurp)\" - | satty -f - --output-filename ~/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png")) -- Area screenshot + annotate in Satty
hl.window_rule({ name = "float-satty", float = true, match = { class = "^(com\\.gabm\\.satty)$" } })
hl.bind(mainMod .. " + SHIFT + V", hl.dsp.exec_cmd("qs ipc call dock openCmd '/clipboard'")) -- Clipboard history in CommandDock (Quickshell)
hl.window_rule({ name = "float-pavucontrol", float = true, size = "780 520", center = true, match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol)$" } })
hl.window_rule({ name = "float-audio-tui", float = true, size = "780 500", center = true, match = { class = "^(com\\.audio\\.tui)$" } })

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" })) -- Focus window left
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" })) -- Focus window right
hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" })) -- Focus window up
hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" })) -- Focus window down

-- Swap two windows in active workspace
hl.bind(mainMod .. " + SHIFT + left",  hl.dsp.window.swap({ direction = "left" })) -- Swap window left
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.swap({ direction = "right" })) -- Swap window right
hl.bind(mainMod .. " + SHIFT + up",    hl.dsp.window.swap({ direction = "up" })) -- Swap window up
hl.bind(mainMod .. " + SHIFT + down",  hl.dsp.window.swap({ direction = "down" })) -- Swap window down

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Special workspace (background jobs) & laptop workspace
hl.bind(mainMod .. " + grave",        hl.dsp.workspace.toggle_special("background_jobs")) -- Toggle background jobs scratchpad
hl.bind(mainMod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:background_jobs", follow = false })) -- Silently send window to background jobs
hl.bind(mainMod .. " + CTRL + grave",  hl.dsp.focus({ workspace = 9 })) -- Focus laptop workspace (eDP-1)

-- Scroll through existing workspaces with mainMod + scroll or <> (comma/period)
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" })) -- Next workspace
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" })) -- Previous workspace
hl.bind(mainMod .. " + period",     hl.dsp.exec_cmd("qs ipc call overview cycleNext")) -- Next workspace (numeric, wraps)
hl.bind(mainMod .. " + comma",      hl.dsp.exec_cmd("qs ipc call overview cyclePrev")) -- Previous workspace (numeric, wraps)

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true }) -- Drag window (LMB)
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true }) -- Resize window (RMB)

-- Floating TUI windows
hl.window_rule({ name = "float-bluetui", float = true, match = { class = "^(com\\.bluetui\\.float)$" } })

-- Laptop multimedia keys for volume and LCD brightness (with Quickshell OSD)
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true }) -- Volume up
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),        { locked = true, repeating = true }) -- Volume down
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),       { locked = true, repeating = true }) -- Mute audio
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),     { locked = true, repeating = true }) -- Mute microphone
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+ && qs ipc call osd brightness"),   { locked = true, repeating = true }) -- Brightness up
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%- && qs ipc call osd brightness"),   { locked = true, repeating = true }) -- Brightness down
hl.bind("XF86KbdLightOnOff",     hl.dsp.exec_cmd("qs ipc call osd kbdBrightness"),                                       { locked = true }) -- Keyboard backlight cycle OSD

-- Clamshell / lid switch handling
hl.bind("switch:on:Lid Switch",  hl.dsp.exec_cmd("~/.config/hypr/scripts/lid-switch.sh close"), { locked = true })
hl.bind("switch:off:Lid Switch", hl.dsp.exec_cmd("~/.config/hypr/scripts/lid-switch.sh open"),  { locked = true })

-- Media playback
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next && qs ipc call osd media next"),         { locked = true }) -- Next track
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause && qs ipc call osd media toggle"), { locked = true }) -- Play/pause media
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause && qs ipc call osd media toggle"), { locked = true }) -- Play/pause media
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous && qs ipc call osd media prev"),     { locked = true }) -- Previous track
