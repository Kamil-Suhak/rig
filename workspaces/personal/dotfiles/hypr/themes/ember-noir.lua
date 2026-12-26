-- Theme: Ember Noir (focused forge workstation — sharp, tight, distraction-free)
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(ff9e64ee)", "rgba(f7768eee)" }, angle = 20 },
            inactive_border = "rgba(453630aa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 4,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,
        dim_inactive     = true,
        dim_strength     = 0.06,
        dim_special      = 0.32,

        shadow = {
            enabled      = true,
            range        = 8,
            render_power = 4,
            sharp        = false,
            offset       = { 0, 2 },
            color        = 0xee0f0a09,
        },

        glow = {
            enabled = false,
        },

        blur = {
            enabled      = true,
            variant      = 0, -- kawase (crisp & light for maximum focus)
            size         = 2,
            passes       = 1,
            proportional = false,
            vibrancy     = 0.12,
            contrast     = 0.95,
            brightness   = 0.98,
            noise        = 0.0117,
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

hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

-- Crisp, zero-overshoot motion tuned for focused work
hl.animation({ leaf = "global",        enabled = true, speed = 8,    bezier = "easeOutQuint" })
hl.animation({ leaf = "border",        enabled = true, speed = 4.0,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 3.0,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 2.8,  bezier = "easeOutQuint", style = "popin 93%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.4,  bezier = "linear",       style = "popin 93%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.4,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.2,  bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 2.4,  bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.0,  bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3.0,  bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.2,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.4,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.1,  bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.5,  bezier = "quick",        style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.1,  bezier = "quick",        style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.5,  bezier = "quick",        style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 6.0,  bezier = "quick" })
