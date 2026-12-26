-- Theme: Forest Moss (rain-soaked woodland cedar & lichen — cozy late-night reading)
hl.config({
    general = {
        gaps_in     = 10,
        gaps_out    = 20,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(8fb97bee)", "rgba(d4b46eee)" }, angle = 110 },
            inactive_border = "rgba(2f3d2eaa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 3,
        active_opacity   = 0.99,
        inactive_opacity = 0.95,
        dim_inactive     = true,
        dim_strength     = 0.08,
        dim_special      = 0.30,

        shadow = {
            enabled      = true,
            range        = 11,
            render_power = 3,
            sharp        = false,
            offset       = { 0, 3 },
            color        = 0xdd0b100b,
        },

        glow = {
            enabled      = true,
            range        = 6,
            render_power = 4,
            color        = { colors = { "rgba(8fb97b66)", "rgba(d4b46e55)" }, angle = 110 },
        },

        blur = {
            enabled      = true,
            variant      = 0, -- kawase (static; drops shader was heavy on iGPU)
            size         = 4,
            passes       = 1,
            proportional = false,
            vibrancy     = 0.18,
            contrast     = 0.90,
            brightness   = 0.96,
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

hl.curve("mossEase",     { type = "bezier", points = { { 0.22, 0.88 }, { 0.36, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.18, 0 }, { 0.12, 1 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "mossEase" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.5, bezier = "mossEase" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.8, bezier = "mossEase" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.5, bezier = "mossEase", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 2.0, bezier = "linear",   style = "popin 90%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.1, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.8, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.2, bezier = "mossEase" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4.0, bezier = "mossEase" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4.0, bezier = "mossEase", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.8, bezier = "linear",   style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.6, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.4, bezier = "mossEase", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.8, bezier = "mossEase", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.2, bezier = "mossEase", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7.0, bezier = "quick" })
