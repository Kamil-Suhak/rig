-- Layouts, misc, render, layer, workspace, and window rules.
hl.config({
    dwindle = {
        preserve_split = true,
    },
    master = {
        new_status = "master",
    },
    scrolling = {
        fullscreen_on_one_column = true,
    },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        session_lock_xray       = true,
        key_press_enables_dpms  = true,
        mouse_move_enables_dpms = true,
    },
    render = {
        cm_auto_hdr    = 0,
        direct_scanout = 0,
    },
    layers = {
        allow_new_top_layers_over_existing_fullscreen = true,
    },
})

-- Workspace monitor assignments
hl.workspace_rule({ workspace = "1", monitor = "DP-1", default = true })
hl.workspace_rule({ workspace = "2", monitor = "DP-1" })
hl.workspace_rule({ workspace = "3", monitor = "DP-1" })
hl.workspace_rule({ workspace = "4", monitor = "DP-1" })
hl.workspace_rule({ workspace = "5", monitor = "DP-1" })
hl.workspace_rule({ workspace = "9", monitor = "eDP-1", default = true })

-- Ignore maximize requests from all apps
hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix dragging issues with XWayland
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Quickshell glass layer blur
hl.layer_rule({
    name         = "quickshell-blur",
    match        = { namespace = "^quickshell" },
    blur         = true,
    ignore_alpha = 0.2,
})

-- Hyprland-run
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move  = "20 monitor_h-120",
    float = true,
})

-- Bitwarden Brave extension popup
hl.window_rule({
    name   = "bitwarden-extension-float",
    match  = { class = "^brave-nngceckbapebfimnlniiiahkandclblb-.*$" },
    float  = true,
    center = true,
})

-- Aurora Slate palette picker GUI
hl.window_rule({
    name   = "aurora-picker-float",
    match  = { class = "^aurora-picker$" },
    float  = true,
    center = true,
    size   = "440 540",
})
