-- Theme: Amethyst Dusk (dreamy twilight synth-minimal, iridescent haze & soft wobble)
hl.config({
    general = {
        gaps_in     = 12,
        gaps_out    = 22,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(bb9af7ee)", "rgba(ff79c6ee)" }, angle = 135 },
            inactive_border = "rgba(3b3259aa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 14,
        rounding_power   = 3,
        active_opacity   = 0.97,
        inactive_opacity = 0.93,
        dim_inactive     = false,
        dim_strength     = 0.08,
        dim_special      = 0.36,

        shadow = {
            enabled      = true,
            range        = 14,
            render_power = 3,
            sharp        = false,
            offset       = { 0, 3 },
            color        = 0xcc140b24,
        },

        glow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            color        = { colors = { "rgba(bb9af799)", "rgba(ff79c688)" }, angle = 135 },
        },

        blur = {
            enabled      = true,
            variant      = 10, -- haze
            size         = 6,
            passes       = 2,
            proportional = true,
            vibrancy     = 0.28,
            contrast     = 0.90,
            brightness   = 1.0,
            noise        = 0.015,
            xray         = false,
            haze = {
                intensity   = 0.24,
                iridescence = 0.50,
            },
        },

        wobble = {
            enabled   = true,
            mesh      = 12,
            stiffness = 210,
            damping   = 16,
            mass      = 1.0,
            intensity = 0.12,
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("duskSpring",   { type = "spring", mass = 1.05, stiffness = 200, damping = 20 })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "easeOutQuint" })
hl.animation({ leaf = "border",        enabled = true, speed = 6.0, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 5.0, spring = "duskSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.6, spring = "duskSpring", style = "popin 84%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.8, bezier = "linear",     style = "popin 86%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.7, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.2, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4.2, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4.4, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.7, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.6, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.3, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.5, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.1, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7.0, bezier = "quick" })
