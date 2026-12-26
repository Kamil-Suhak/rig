-- Theme: Crimson Velvet (dramatic obsidian, wine & burnished gold — warm air shimmer)
hl.config({
    general = {
        gaps_in     = 8,
        gaps_out    = 16,
        border_size = 2,
        col = {
            active_border   = { colors = { "rgba(e05263ee)", "rgba(e5b567ee)" }, angle = 30 },
            inactive_border = "rgba(42242baa)",
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 8,
        rounding_power   = 3,
        active_opacity   = 0.99,
        inactive_opacity = 0.94,
        dim_inactive     = true,
        dim_strength     = 0.08,
        dim_special      = 0.40,

        shadow = {
            enabled      = true,
            range        = 16,
            render_power = 3,
            sharp        = false,
            offset       = { 0, 4 },
            color        = 0xe60d0407,
        },

        glow = {
            enabled      = true,
            range        = 10,
            render_power = 3,
            color        = { colors = { "rgba(e0526388)", "rgba(e5b56777)" }, angle = 30 },
        },

        blur = {
            enabled      = true,
            variant      = 7, -- heat_shimmer
            size         = 4,
            passes       = 2,
            proportional = true,
            vibrancy     = 0.20,
            contrast     = 0.94,
            brightness   = 0.95,
            noise        = 0.015,
            xray         = false,
            heat_shimmer = {
                speed = 0.7,
            },
        },

        wobble = {
            enabled   = true,
            mesh      = 12,
            stiffness = 230,
            damping   = 18,
            mass      = 1.0,
            intensity = 0.10,
        },
    },

    animations = {
        enabled = true,
    },
})

hl.curve("velvetSpring", { type = "spring", mass = 1.1, stiffness = 210, damping = 22 })
hl.curve("easeOutQuint", { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("almostLinear", { type = "bezier", points = { { 0.5, 0.5 }, { 0.75, 1 } } })
hl.curve("linear",       { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("quick",        { type = "bezier", points = { { 0.15, 0 }, { 0.1, 1 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,  bezier = "easeOutQuint" })
hl.animation({ leaf = "border",        enabled = true, speed = 6.0, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.8, spring = "velvetSpring" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.4, spring = "velvetSpring", style = "popin 88%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.8, bezier = "linear",       style = "popin 88%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.7, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.2, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 4.2, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4.2, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.7, bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 2.0, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.6, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 2.4, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.6, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 2.2, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7.0, bezier = "quick" })
