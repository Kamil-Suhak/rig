-- Theme: Aurora Slate (signature crisp dark glass, northern-lights aura)
hl.config({
    general = {
        gaps_in     = 8,
        gaps_out    = 16,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(33ccffee)", "rgba(00ff99ee)" }, angle = 45 },
            inactive_border = "rgba(2b3b4eaa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 10,
        rounding_power   = 3,
        active_opacity   = 1.0,
        inactive_opacity = 0.96,
        dim_inactive     = false,
        dim_strength     = 0.05,
        dim_special      = 0.28,

        shadow = {
            enabled      = true,
            range        = 10,
            render_power = 3,
            sharp        = false,
            offset       = { 0, 2 },
            color        = 0xdd090d15,
        },

        glow = {
            enabled      = true,
            range        = 8,
            render_power = 3,
            color        = { colors = { "rgba(33ccff99)", "rgba(00ff9988)" }, angle = 45 },
        },

        blur = {
            enabled      = true,
            variant      = 9, -- aurora
            size         = 4,
            passes       = 1,
            proportional = true,
            vibrancy     = 0.20,
            contrast     = 0.92,
            brightness   = 1.0,
            noise        = 0.0117,
            xray         = false,
            aurora = {
                speed     = 0.8,
                intensity = 0.26,
                color1    = "rgba(00ff99ff)",
                color2    = "rgba(33ccffff)",
            },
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
hl.curve("auroraSpring", { type = "spring", mass = 1.0, stiffness = 240, damping = 24 })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.4,  bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.6,  spring = "auroraSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  spring = "auroraSpring", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.6,  bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.7,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.5,  bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.0,  bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.8,  bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4.0,  bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.8,  bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.4,  bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.9,  bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.2,  bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.9,  bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7.0,  bezier = "quick" })
