-- Theme: Arctic Sage (calm Nordic minimalism, airy squircles, frosted glass)
hl.config({
    general = {
        gaps_in     = 14,
        gaps_out    = 26,
        border_size = 1,
        col = {
            active_border   = { colors = { "rgba(4fd1c5ee)", "rgba(8ce99aee)" }, angle = 90 },
            inactive_border = "rgba(2d454099)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 16,
        rounding_power   = 4, -- smooth squircle
        active_opacity   = 0.98,
        inactive_opacity = 0.94,
        dim_inactive     = true,
        dim_strength     = 0.05,
        dim_special      = 0.25,

        shadow = {
            enabled      = true,
            range        = 14,
            render_power = 2,
            sharp        = false,
            offset       = { 0, 4 },
            color        = 0xbb0a1412,
        },

        glow = {
            enabled = false,
        },

        blur = {
            enabled      = true,
            variant      = 1, -- frost
            size         = 6,
            passes       = 2,
            proportional = true,
            vibrancy     = 0.22,
            contrast     = 0.90,
            brightness   = 1.02,
            noise        = 0.02,
            xray         = false,
        },

        wobble = {
            enabled = false,
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("nordicEase",   { type = "bezier", points = { { 0.25, 0.9 }, { 0.35, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.18, 0 }, { 0.12, 1 } } })

-- Unhurried, serene glide
hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "nordicEase" })
hl.animation({ leaf = "border",        enabled = true, speed = 6.0, bezier = "nordicEase" })
hl.animation({ leaf = "windows",       enabled = true, speed = 5.4, bezier = "nordicEase" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 5.2, bezier = "nordicEase", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.4, bezier = "linear",     style = "popin 92%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.4, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.5, bezier = "nordicEase" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4.6, bezier = "nordicEase" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4.6, bezier = "nordicEase", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2.0, bezier = "linear",     style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 2.2, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.8, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.8, bezier = "nordicEase", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 2.0, bezier = "nordicEase", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.4, bezier = "nordicEase", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7.0, bezier = "quick" })
