# AI utilities, pty-ring lst, paste-clean (pc), and rerun/rr macros for Nushell (sourced by config.nu)

# Extract output from recent completed command block(s) via pty-ring.
# Use --table (-t) to get a structured Nu table <index, command, exit_code, cwd, output>!
export def --wrapped lst [
    --table (-t)  # Return structured Nu table of recent pty-ring blocks
    ...args: string
] {
    if $table {
        return (^python3 ($env.RIG_ROOT | path join "configs" "bin" "ask-helper") lst --json ...$args | from json)
    }
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "ask-helper") lst ...$args
}

# Ask AI CLI (agy or copilot via RIG_ASK_ENGINE) in isolated ask-home
export def --wrapped ask [...args: string] {
    let engine = ($env.RIG_ASK_ENGINE? | default "agy")
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "ask-helper") run --engine $engine ...$args
}

# Resolve (or auto-create) a local Antigravity project ID for the current repo/folder.
# Returns "" when the directory should fall back to default-cli-project (e.g. $HOME, /tmp).
def _agy_resolve_project [
    --create  # Auto-create a project JSON if eligible and no match exists
] {
    let git = (do -i { ^git rev-parse --show-toplevel } | complete)
    let is_git = ($git.exit_code == 0)
    let target = if $is_git {
        $git.stdout | str trim | path expand
    } else {
        $env.PWD | path expand
    }

    let home = ($env.HOME | path expand)
    if ($target == $home) or ($target == "/") or ($target == "/tmp") or ($target | str starts-with "/tmp/") {
        return ""
    }

    let target_uri = $"file://($target | str replace --all ' ' '%20')"
    let projects_dir = ($home | path join ".gemini" "config" "projects")

    if ($projects_dir | path exists) {
        let files = (try { glob ($projects_dir | path join "*.json") } catch { [] })
        for f in $files {
            let proj = (try { open $f } catch { null })
            if ($proj | is-empty) { continue }
            let id = ($proj.id? | default "")
            if ($id | is-empty) or ($id == "default-cli-project") { continue }
            let resources = ($proj.projectResources?.resources? | default [])
            for r in $resources {
                let uri = (($r.folderUri? | default ($r.gitFolder?.folderUri? | default "")) | str trim --right --char '/')
                if $uri == $target_uri {
                    return $id
                }
            }
        }
    }

    if not $create {
        return ""
    }

    # Only auto-create for git repos, ~/notes, or direct children of configured rig project roots
    let roots_file = ($env.RIG_PROJECT_ROOTS? | default (($env.RIG_STATE_HOME? | default ($home | path join ".local" "state" "rig")) | path join "project-roots"))
    let roots = if ($roots_file | path exists) {
        open --raw $roots_file
        | lines
        | each { |l| $l | str trim }
        | where { |l| ($l | is-not-empty) and (not ($l | str starts-with "#")) }
        | each { |l| $l | path expand }
    } else {
        []
    }

    let parent = ($target | path dirname)
    let eligible = $is_git or ($target == ($home | path join "notes")) or ($parent in $roots)
    if not $eligible {
        return ""
    }

    let new_id = (random uuid)
    let record = {
        id: $new_id
        name: ($target | path basename)
        projectResources: {
            resources: [
                { folderUri: $target_uri }
            ]
        }
        backendType: "BACKEND_TYPE_LOCAL"
    }
    mkdir $projects_dir
    $record | to json --indent 2 | save --force ($projects_dir | path join $"($new_id).json")
    $new_id
}

# Launch Antigravity CLI bound to the current repo/project so Remote Control & /resume stay aligned
export def --wrapped agy [...args: string] {
    let subcommands = [
        "acp" "agent" "agents" "agentview" "changelog" "conversations"
        "help" "install" "login" "logout" "mcp" "mic-serve" "models"
        "plugin" "plugins" "remote-control" "server" "update" "usage"
    ]
    let passthrough_flags = [
        "--project" "--new-project" "--remote-agent"
        "-r" "--resume" "--conversation"
        "-c" "--continue"
        "-p" "--print" "--prompt"
        "-h" "--help" "-v" "--version"
    ]

    mut passthrough = false
    if ($args | is-not-empty) {
        if ($args.0 in $subcommands) {
            $passthrough = true
        } else {
            for a in $args {
                let flag = ($a | split row "=" | first)
                if ($flag in $passthrough_flags) {
                    $passthrough = true
                    break
                }
            }
        }
    }

    if $passthrough {
        ^agy ...$args
    } else {
        let project_id = (_agy_resolve_project --create)
        if ($project_id | is-not-empty) {
            ^agy --project $project_id ...$args
        } else {
            ^agy ...$args
        }
    }
}

# Evaluate a scenario or piped input using the Gemini Decisions API
export def --wrapped decide [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "decide") ...$args
}
export alias decision = decide

# Paste-clean: read clipboard via wl-paste, clean wraps/prompts, and stage on next prompt
export def pc [
    --flat (-1)    # Force-flatten non-heredoc lines onto a single line
    --print (-p)   # Print cleaned command to stdout instead of staging on prompt
    --ask (-a)     # Pipe clipboard to `ask` to explain the command
    --decide (-d)  # Pipe clipboard to `decide` to check if safe to run
] {
    let raw = (^wl-paste --no-newline)
    if ($raw | str trim | is-empty) {
        error make { msg: "pc: clipboard is empty" }
    }
    if $decide {
        $raw | decide "Is this shell command safe to run? Flag any destructive or risky parts."
        return
    }
    if $ask {
        $raw | ask "Briefly explain what this command does and any gotchas."
        return
    }

    let cleaned = if $flat {
        $raw | str replace --all --regex '\r?\n' ' ' | str replace --all --regex '\s*\\\s+' ' ' | str replace --all --regex '\s+' ' ' | str trim
    } else {
        $raw
        | lines
        | each { |l| $l | str replace --regex '^\s*[\$❯>]\s+' '' }
        | str join "\n"
        | str trim
    }

    if $print {
        $cleaned
    } else {
        commandline edit --replace $cleaned
    }
}

def _rr_macro_names [] {
    $env.RIG_RR_MACROS? | default {} | columns
}

# Run a session macro saved via `rr -a <name>` (or list saved macros with --list / no args)
export def r [
    name?: string@_rr_macro_names
    --list (-l)  # Show structured Nu table of saved session macros
] {
    let macros = ($env.RIG_RR_MACROS? | default {})
    if $list or ($name | is-empty) {
        return ($macros | transpose name command)
    }
    if not ($name in $macros) {
        let avail = ($macros | columns | str join ", ")
        error make { msg: $"r: unknown macro '($name)'. Available: ($avail)" }
    }
    let cmd = ($macros | get $name)
    print $"(ansi dark_gray)> ($cmd)(ansi reset)"
    ^nu -c $cmd
}

# Re-run recent shell commands selected by N, @N, or A..B.
# Alternatives to Zsh's runtime `rr -a`:
#   - `rr 3..2 -a fix`       -> saves to session macro store; run anytime with `r fix` (with tab-complete!)
#   - `rr 3..2 --def fix`    -> stages `def fix [] { ... }` on your prompt so 1 Enter creates a real Nu command!
export def --env rerun [
    selector: string = "@1"
    --yes (-y)             # Skip confirmation prompt and execute immediately
    --alias (-a): string   # Save selected command(s) as a session macro (run via `r <name>`)
    --def (-d): string     # Stage a native `def <name> [] { ... }` on your prompt (1 Enter = real command)
] {
    let hist = (
        history
        | get command
        | where { |c|
            let first = ($c | str trim | split row " " | first | default "")
            $first not-in ["rr", "rerun", "r"]
        }
        | last 200
    )

    if ($hist | is-empty) {
        error make { msg: "rerun: no prior commands found in history" }
    }

    let total = ($hist | length)
    let cmds = if ($selector =~ '^@[0-9]+$') {
        let offset = ($selector | str substring 1.. | into int)
        let idx = ($total - $offset)
        if $idx < 0 or $idx >= $total {
            error make { msg: $"rerun: selector '($selector)' out of range 1..($total)" }
        }
        [($hist | get $idx)]
    } else if ($selector =~ '^[0-9]+\.\.[0-9]+$') {
        let bounds = ($selector | split row ".." | each { into int })
        let hi = ([$bounds.0, $bounds.1] | math max)
        let lo = ([$bounds.0, $bounds.1] | math min)
        let start = ([0, ($total - $hi)] | math max)
        let stop = ($total - $lo)
        $hist | slice $start..$stop
    } else if ($selector =~ '^[0-9]+$') {
        let n = ($selector | into int)
        $hist | last $n
    } else {
        error make { msg: $"rerun: invalid selector '($selector)' — use @N, N, or A..B" }
    }

    let joined = ($cmds | str join "; ")

    if ($alias | is-not-empty) {
        $env.RIG_RR_MACROS = (($env.RIG_RR_MACROS? | default {}) | upsert $alias $joined)
        print $"✓ Saved session macro '($alias)' -> ($joined)  — run with: r ($alias)"
        return
    }

    if ($def | is-not-empty) {
        let snippet = $"def ($def) [] { ($joined) }"
        commandline edit --replace $snippet
        print $"✓ Staged native command definition on prompt — press Enter to register `($def)`."
        return
    }

    print "\nCommands to execute:"
    for c in $cmds {
        print $"  > ($c)"
    }
    if not $yes {
        let reply = (input "Proceed? [y/N]: " | str trim | str lowercase)
        if $reply not-in ["y", "yes"] {
            print "Aborted."
            return
        }
    }

    ^nu -c $joined
}

export alias rr = rerun
