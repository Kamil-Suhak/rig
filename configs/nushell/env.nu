# Shared Nushell environment setup (managed by rig -> ~/.config/nushell/env.nu)

$env.RIG_ROOT = ($nu.env-path | path expand | path dirname | path join ".." ".." | path expand)
$env.VIRTUAL_ENV_DISABLE_PROMPT = "1"
$env.EDITOR = "helix"
$env.VISUAL = "helix"
$env.CARAPACE_BRIDGES = "zsh,fish,bash,inshellisense"

# Load secrets/env from ~/.config/environment.d/rig.conf (KEY=VAL, no subshell)
let rig_conf = ($env.HOME | path join ".config" "environment.d" "rig.conf")
if ($rig_conf | path exists) {
    open --raw $rig_conf
    | lines
    | each { str trim }
    | where { |l| ($l | is-not-empty) and (not ($l | str starts-with "#")) }
    | each { |l|
        let clean = ($l | str replace --regex '^export\s+' '')
        let parts = ($clean | split row "=" -n 2)
        if ($parts | length) == 2 {
            let k = ($parts.0 | str trim)
            let v = ($parts.1 | str trim | str trim --char '"' | str trim --char "'")
            { key: $k, val: $v }
        }
    }
    | compact
    | reduce --fold {} { |it, acc| $acc | upsert $it.key $it.val }
    | load-env
}

# Resolve XDG state & active workspace
let xdg_state = ($env.XDG_STATE_HOME? | default ($env.HOME | path join ".local" "state"))
$env.RIG_STATE_HOME = ($env.RIG_STATE_HOME? | default ($xdg_state | path join "rig"))
$env.RIG_PROJECT_ROOTS = ($env.RIG_PROJECT_ROOTS? | default ($env.RIG_STATE_HOME | path join "project-roots"))

if ($env.RIG_WORKSPACE? | is-empty) {
    let state_json = (^python3 ($env.RIG_ROOT | path join "scripts" "local_state.py") --checkout $env.RIG_ROOT --json | complete)
    if $state_json.exit_code == 0 and ($state_json.stdout | str trim | is-not-empty) {
        let info = ($state_json.stdout | from json)
        let ws_file = ($info.workspace? | default "")
        if ($ws_file | is-not-empty) and ($ws_file | path exists) {
            $env.RIG_WORKSPACE = (open --raw $ws_file | str trim)
        }
    }
}
$env.RIG_WORKSPACE = ($env.RIG_WORKSPACE? | default "personal")

# Prepend rig & user bin directories to PATH
let extra_paths = [
    ($env.HOME | path join ".local" "bin")
    ($env.HOME | path join ".cargo" "bin")
    $env.RIG_ROOT
    ($env.RIG_ROOT | path join "configs" "bin")
    ($env.RIG_ROOT | path join "workspaces" $env.RIG_WORKSPACE "bin")
] | where { |p| $p | path exists }

$env.PATH = (
    $extra_paths
    | append ($env.PATH | split row (char esep))
    | uniq
)

# Pre-generate Starship & Carapace Nu init scripts into $nu.cache-dir
mkdir $nu.cache-dir
let starship_init = ($nu.cache-dir | path join "starship.nu")
if not ($starship_init | path exists) {
    ^starship init nu | save -f $starship_init
}

let carapace_init = ($nu.cache-dir | path join "carapace.nu")
if not ($carapace_init | path exists) {
    ^carapace _carapace nushell | save -f $carapace_init
}
