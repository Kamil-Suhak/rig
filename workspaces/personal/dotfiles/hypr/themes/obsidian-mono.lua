-- Theme: Obsidian Mono (brutalist monochrome ink & bone — zero-radius, sharp shadows, taut motion)
hl.config({
    general = {
        gaps_in     = 3,
        gaps_out    = 6,
        border_size = 1,
        col = {
            active_border   = { colors = { "rgba(e8e8e8ee)", "rgba(8a8a93ee)" }, angle = 0 },
            inactive_border = "rgba(2f2f35aa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 0,
        rounding_power   = 2,
        active_opacity   = 1.0,
        inactive_opacity = 0.98,
        dim_inactive     = true,
        dim_strength     = 0.10,
        dim_special      = 0.35,

        shadow = {
            enabled      = true,
            range        = 2,
            render_power = 4,
            sharp        = true,
            offset       = { 3, 3 },
            color        = 0xdd050507,
        },

        glow = {
            enabled = false,
        },

        blur = {
            enabled      = true,
            variant      = 0, -- kawase
            size         = 2,
            passes       = 1,
            proportional = false,
            vibrancy     = 0.05,
            contrast     = 1.0,
            brightness   = 0.96,
            noise        = 0.015,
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

hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("snap",   { type = "bezier", points = { { 0.1, 0.95 }, { 0.2, 1 } } })

-- Taut, mechanical, near-instant transitions
hl.animation({ leaf = "global",        enabled = true, speed = 5,   bezier = "snap" })
hl.animation({ leaf = "border",        enabled = true, speed = 2.5, bezier = "snap" })
hl.animation({ leaf = "windows",       enabled = true, speed = 1.8, bezier = "snap" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 1.8, bezier = "snap",   style = "popin 96%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.0, bezier = "linear", style = "popin 96%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.0, bezier = "linear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.0, bezier = "linear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 1.5, bezier = "snap" })
hl.animation({ leaf = "layers",        enabled = true, speed = 2.0, bezier = "snap" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 2.0, bezier = "snap",   style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.0, bezier = "linear", style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.0, bezier = "linear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.0, bezier = "linear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.2, bezier = "snap",   style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.0, bezier = "snap",   style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.2, bezier = "snap",   style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 4.0, bezier = "snap" })
