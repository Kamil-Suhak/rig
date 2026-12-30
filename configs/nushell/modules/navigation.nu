# Navigation, safety guards, and project switcher for Nushell (sourced by config.nu)

# Create directory (with parents) and cd into it
export def --env mkcd [dir: string] {
    mkdir $dir
    cd $dir
}

# Copy absolute path of a file or directory (default: .) to clipboard and return it
export def cap [target: string = "."] {
    let resolved = ($target | path expand)
    $resolved | ^wl-copy
    $resolved
}

# Reveal path in system file manager (named `reveal` so Nu's built-in `open` stays untouched!)
export def reveal [target: string = "."] {
    ^xdg-open ($target | path expand) o+e> /dev/null
}

# Interactive safety guard for recursive rm on critical or large directories
export def --wrapped rm [...args: string] {
    mut recursive = false
    mut end_opts = false
    mut targets = []

    for a in $args {
        if not $end_opts {
            if $a == "--" {
                $end_opts = true
                continue
            } else if $a == "--recursive" {
                $recursive = true
                continue
            } else if ($a | str starts-with "--") {
                continue
            } else if ($a | str starts-with "-") {
                if ($a | str contains "r") or ($a | str contains "R") {
                    $recursive = true
                }
                continue
            }
        }
        $targets = ($targets | append $a)
    }

    if (not $recursive) or ($targets | is-empty) {
        ^rm ...$args
        return
    }

    let protected = [
        "/"
        $env.HOME
        ($env.HOME | path join ".config")
        ($env.HOME | path join ".local")
        ($env.HOME | path join ".ssh")
        ($env.HOME | path join ".gnupg")
        ($env.HOME | path join ".gemini")
        ($env.HOME | path join "notes")
        ($env.HOME | path join "work-notes")
        ($env.HOME | path join "code")
    ]

    mut big_targets = []
    for t in $targets {
        if not ($t | path exists) { continue }
        if (($t | path type) == "symlink") { continue }
        let resolved = ($t | path expand)
        if $resolved in $protected {
            error make { msg: $"rm guard: refusing recursive delete on protected path: ($resolved) — use '^rm' if you really mean it" }
        }
        if ($resolved | path type) == "dir" {
            let cnt = (^find $resolved -mindepth 1 -maxdepth 3 e> /dev/null | lines | first 26 | length)
            if $cnt >= 25 {
                $big_targets = ($big_targets | append $"($resolved) [($cnt)+ items]")
            }
        }
    }

    if ($big_targets | is-not-empty) {
        print -e "\n⚠ Recursive delete targets large directory(s):"
        for bt in $big_targets {
            print -e $"  • ($bt)"
        }
        let reply = (input "Proceed? [y/N]: " | str trim | str lowercase)
        if $reply not-in ["y", "yes"] {
            print -e "Aborted."
            return
        }
    }

    ^rm ...$args
}

def _project_roots [] {
    let f = $env.RIG_PROJECT_ROOTS
    if not ($f | path exists) { return [] }
    open --raw $f
    | lines
    | each { str trim }
    | where { |l| ($l | is-not-empty) and (not ($l | str starts-with "#")) and ($l | path exists) }
}

# Jump to a project under configured project roots (frecency + typo-tolerant via p-helper)
# `p --list` returns a structured Nu table of roots.
export def --env p [
    query?: string
    --list (-l)    # Return structured table of configured project roots
    --add (-a)     # Add directory (default: current directory) to project roots
    --remove (-r)  # Remove matching root by path, basename, or index
] {
    let roots_file = $env.RIG_PROJECT_ROOTS

    if $list {
        return (
            _project_roots
            | enumerate
            | each { |it|
                let proj_count = (ls $it.item | where type == dir | length)
                { index: ($it.index + 1), root: $it.item, projects: $proj_count }
            }
        )
    }

    if $add {
        let target = (if ($query | is-empty) { $env.PWD } else { $query } | path expand)
        if not ($target | path exists) {
            error make { msg: $"p: directory not found: ($target)" }
        }
        mkdir ($roots_file | path dirname)
        let existing = (_project_roots)
        if $target in $existing {
            print $"'($target)' is already in ($roots_file)"
            return
        }
        $"($target)\n" | save --append $roots_file
        print $"Added '($target)' to ($roots_file)"
        return
    }

    if $remove {
        if ($query | is-empty) {
            error make { msg: "p --remove requires a root path, basename, or index (see `p --list`)" }
        }
        let current = (_project_roots)
        let remaining = if ($query =~ '^[0-9]+$') {
            let idx = (($query | into int) - 1)
            $current | enumerate | where index != $idx | get item
        } else {
            let q_exp = (try { $query | path expand } catch { $query })
            $current | where { |r| $r != $query and $r != $q_exp and ($r | path basename) != $query }
        }
        if ($remaining | length) == ($current | length) {
            error make { msg: $"Root '($query)' not found in ($roots_file)" }
        }
        ($remaining | str join "\n") + "\n" | save -f $roots_file
        print $"Removed '($query)' from ($roots_file)"
        return
    }

    let roots = (_project_roots)
    if ($roots | is-empty) {
        error make { msg: $"p: no project roots configured in ($roots_file). Use `p --add <path>` first." }
    }

    let helper = ($env.RIG_ROOT | path join "configs" "bin" "p-helper")
    if ($query | is-empty) {
        let items = (^python3 $helper list ...$roots | lines)
        if ($items | is-empty) {
            print "No projects found."
            return
        }
        let picked = ($items | str join "\n" | ^fzf --height 50% --reverse --prompt="project> " | str trim)
        if ($picked | is-empty) { return }
        let dest = ($picked | split row "\t" | last)
        ^python3 $helper record $dest | ignore
        cd $dest
        return
    }

    let res = (^python3 $helper resolve $query ...$roots | complete)
    if $res.exit_code != 0 {
        error make { msg: ($res.stderr | str trim) }
    }
    let dest = ($res.stdout | str trim)
    if ($dest | is-not-empty) and ($dest | path exists) {
        ^python3 $helper record $dest | ignore
        cd $dest
    }
}
