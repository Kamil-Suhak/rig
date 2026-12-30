# Core system & development commands for Nushell (sourced by config.nu)

export alias hx = ^helix

# Run Rig manager (status, apply, diff, sync, workspace, fonts, apps)
export def --wrapped rig [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "rig") ...$args
}

# Decode JWT header, payload, and expiration from arg, stdin, or clipboard
export def --wrapped jwt [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "jwt") ...$args
}

# Workspace-aware Obsidian wiki/raw project note helper
export def --wrapped note [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "note-helper") ...$args
}

# Temporarily install and run an Arch/AUR package, then keep, add to rig, or remove
export def --wrapped try-pkg [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "try-helper") ...$args
}

# --- Custom `config <target>` subcommands (extends built-in `config nu` / `config env`) ---

def _hypr_targets [] {
    let hypr = ($env.HOME | path join ".config" "hypr")
    let base = ["hyprland", "keybinds", "hypridle", "hyprpaper", "monitors"]
    let mods = (try { ls ($hypr | path join "modules") | get name | each { path parse | get stem } } catch { [] })
    let themes = (try { ls ($hypr | path join "themes") | get name | each { path parse | get stem } } catch { [] })
    $base | append $mods | append $themes | uniq | sort
}

# Edit Hyprland config (default: hyprland.lua; pass module, theme, or keybinds)
export def "config hyprland" [target?: string@_hypr_targets] {
    let hypr = ($env.HOME | path join ".config" "hypr")
    let file = if ($target | is-empty) or $target == "hyprland" {
        $hypr | path join "hyprland.lua"
    } else if ($hypr | path join $"($target).lua" | path exists) {
        $hypr | path join $"($target).lua"
    } else if ($hypr | path join $"($target).conf" | path exists) {
        $hypr | path join $"($target).conf"
    } else if ($hypr | path join "modules" $"($target).lua" | path exists) {
        $hypr | path join "modules" $"($target).lua"
    } else if ($hypr | path join "themes" $"($target).lua" | path exists) {
        $hypr | path join "themes" $"($target).lua"
    } else {
        error make { msg: $"config hyprland: unknown target '($target)'" }
    }
    ^$env.EDITOR $file
}

def _rig_targets [] {
    ["dotfiles", "apps", "theme", "git", "agents", "starship", "helix", "ghostty"]
}

# Edit Rig manifests and core configs (default: rig.dotfiles.json)
export def "config rig" [target: string@_rig_targets = "dotfiles"] {
    let file = match $target {
        "dotfiles" => ($env.RIG_ROOT | path join "rig.dotfiles.json")
        "apps" => ($env.RIG_ROOT | path join "rig.apps.json")
        "theme" => ($env.RIG_ROOT | path join "configs" "theme" "palette.json")
        "git" => ($env.RIG_ROOT | path join "configs" "git" ".gitconfig.shared")
        "agents" => ($env.RIG_ROOT | path join "configs" "gemini" "AGENTS.md")
        "starship" => ($env.RIG_ROOT | path join "configs" "starship" "starship.toml")
        "helix" => ($env.RIG_ROOT | path join "configs" "helix" "config.toml")
        "ghostty" => ($env.RIG_ROOT | path join "workspaces" "personal" "dotfiles" "ghostty" "config")
        _ => { error make { msg: $"config rig: unknown target '($target)'" } }
    }
    ^$env.EDITOR $file
}

# Edit Ghostty config
export def "config ghostty" [] {
    ^$env.EDITOR ($env.HOME | path join ".config" "ghostty" "config")
}

# Edit Helix config
export def "config helix" [] {
    ^$env.EDITOR ($env.HOME | path join ".config" "helix" "config.toml")
}

# Edit Starship config
export def "config starship" [] {
    ^$env.EDITOR ($env.HOME | path join ".config" "starship.toml")
}

# Edit Quickshell config (default: shell.qml)
export def "config quickshell" [file: string = "shell.qml"] {
    ^$env.EDITOR ($env.HOME | path join ".config" "quickshell" $file)
}

# Open Nushell config or module in $EDITOR (default: config.nu)
export def rigedit [module?: string] {
    let nu_dir = ($env.RIG_ROOT | path join "configs" "nushell")
    let target = if ($module | is-empty) {
        $nu_dir | path join "config.nu"
    } else if ($module == "env") {
        $nu_dir | path join "env.nu"
    } else if ($nu_dir | path join "modules" $"($module).nu" | path exists) {
        $nu_dir | path join "modules" $"($module).nu"
    } else {
        $nu_dir | path join $"($module).nu"
    }
    ^$env.EDITOR $target
}

# Create a Python virtualenv via uv (if missing) and print the Nu overlay command to activate it.
# (Nushell overlays are parse-time, so `venv` creates the env and stages `overlay use ...` on your prompt.)
export def venv [dir: string = ".venv"] {
    let env_dir = ($dir | path expand)
    if not ($env_dir | path exists) {
        print $"Creating virtualenv at ($env_dir) with uv..."
        ^uv venv $env_dir
    }
    let act = ($env_dir | path join "bin" "activate.nu")
    if ($act | path exists) {
        commandline edit --replace $"overlay use ($act)"
        print $"Staged activation on prompt -> overlay use ($act)  — press Enter"
    } else {
        error make { msg: $"activate.nu not found in ($env_dir)/bin" }
    }
}
