-- Theme: Cobalt Glass (translucent sapphire-ice liquid glass, clean engineering OS)
hl.config({
    general = {
        gaps_in     = 10,
        gaps_out    = 18,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(5ca8ffee)", "rgba(89ddffee)" }, angle = 60 },
            inactive_border = "rgba(253a5caa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 12,
        rounding_power   = 4, -- smooth squircle
        active_opacity   = 0.98,
        inactive_opacity = 0.94,
        dim_inactive     = false,
        dim_strength     = 0.05,
        dim_special      = 0.28,

        shadow = {
            enabled      = true,
            range        = 12,
            render_power = 3,
            sharp        = false,
            offset       = { 0, 3 },
            color        = 0xcc071124,
        },

        glow = {
            enabled      = true,
            range        = 7,
            render_power = 3,
            color        = { colors = { "rgba(5ca8ff88)", "rgba(89ddff77)" }, angle = 60 },
        },

        blur = {
            enabled      = true,
            variant      = 8, -- acrylic (liquid glass)
            size         = 5,
            passes       = 2,
            proportional = true,
            vibrancy     = 0.24,
            contrast     = 0.92,
            brightness   = 1.02,
            noise        = 0.0117,
            xray         = false,
            acrylic = {
                refraction = 18,
                bulb       = 48,
                clarity    = 0.86,
                aberration = 0.02,
                tint       = "rgba(2868b81f)",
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

hl.curve("glassSpring",  { type = "spring", mass = 0.95, stiffness = 260, damping = 26 })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 9,   bezier = "easeOutQuint" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.0, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.2, spring = "glassSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 3.8, spring = "glassSpring", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.5, bezier = "linear",      style = "popin 88%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.6, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.4, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 2.8, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.6, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3.8, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.4, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.7, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.3, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.8, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.3, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.8, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 6.5, bezier = "quick" })
