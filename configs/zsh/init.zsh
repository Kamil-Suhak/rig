# Shared Zsh entrypoint (sourced by ~/.zshrc managed loader)

if [ -n "${ZSH_VERSION:-}" ]; then
    eval '_rig_init_file="${(%):-%x}"'
else
    _rig_init_file="${BASH_SOURCE[0]:-$0}"
fi
export RIG_ROOT
RIG_ROOT="$(cd "$(dirname "$_rig_init_file")/../.." && pwd)"
unset _rig_init_file

# Prevent Python virtualenv activate scripts from altering the prompt directly (Starship handles it)
export VIRTUAL_ENV_DISABLE_PROMPT=1

if [ -f "$HOME/.config/environment.d/rig.conf" ]; then
    set -a
    . "$HOME/.config/environment.d/rig.conf"
    set +a
fi

_rig_find_python() {
    if [ -n "${RIG_PYTHON:-}" ] && command -v "$RIG_PYTHON" >/dev/null 2>&1; then
        printf '%s' "$RIG_PYTHON"
        return 0
    fi
    local cand
    for cand in python3 python; do
        if command -v "$cand" >/dev/null 2>&1; then
            if "$cand" --version >/dev/null 2>&1; then
                printf '%s' "$cand"
                return 0
            fi
        fi
    done
    return 1
}

export RIG_PYTHON
if [ -n "${RIG_PYTHON:-}" ] && command -v "$RIG_PYTHON" >/dev/null 2>&1; then
    :
elif command -v python3 >/dev/null 2>&1; then
    RIG_PYTHON="python3"
else
    RIG_PYTHON="$(_rig_find_python || printf 'python3')"
fi

_rig_default_state_home="${RIG_STATE_HOME:-${XDG_STATE_HOME:-$HOME/.local/state}/rig}"
_rig_env_cache="$_rig_default_state_home/env.zsh"

# Zero-fork fast path when env.zsh was pre-generated and no test/env overrides are active
if [ -f "$_rig_env_cache" ] && [ -z "${RIG_WORKSPACE:-}" ] && [ -z "${RIG_PROJECT_ROOTS:-}" ] && [ -z "${RIG_STATE_HOME:-}" ]; then
    . "$_rig_env_cache"
else
    # Resolve machine-local XDG state paths (respecting env overrides for sandbox/tests)
    _rig_state_json="$("$RIG_PYTHON" "$RIG_ROOT/scripts/local_state.py" --checkout "$RIG_ROOT" --migrate --json 2>/dev/null || true)"
    if [ -n "$_rig_state_json" ]; then
        eval "$("$RIG_PYTHON" - "$_rig_state_json" <<'PY'
import json
import os
import shlex
import sys
from pathlib import Path

data = json.loads(sys.argv[1])
state_home = os.environ.get("RIG_STATE_HOME") or data["root"]
roots_file = os.environ.get("RIG_PROJECT_ROOTS") or data["project_roots"]
local_prof = data["local_profile"]
ws_file = data["workspace"]

ws = os.environ.get("RIG_WORKSPACE", "").strip()
if not ws and Path(ws_file).is_file():
    ws = Path(ws_file).read_text(encoding="utf-8", errors="replace").strip()
if not ws:
    ws = "personal"

print(f"export RIG_STATE_HOME={shlex.quote(state_home)}")
print(f"export RIG_PROJECT_ROOTS={shlex.quote(roots_file)}")
print(f"export RIG_LOCAL_PROFILE={shlex.quote(local_prof)}")
print(f"export RIG_WORKSPACE={shlex.quote(ws)}")
PY
)"
    fi
    unset _rig_state_json
fi
unset _rig_default_state_home _rig_env_cache

export RIG_STATE_HOME="${RIG_STATE_HOME:-${XDG_STATE_HOME:-$HOME/.local/state}/rig}"
export RIG_PROJECT_ROOTS="${RIG_PROJECT_ROOTS:-$RIG_STATE_HOME/project-roots}"
export RIG_LOCAL_PROFILE="${RIG_LOCAL_PROFILE:-$RIG_STATE_HOME/profile.local.zsh}"
export RIG_WORKSPACE="${RIG_WORKSPACE:-personal}"

_rig_prepend_path() {
    local dir="$1"
    if [ -d "$dir" ]; then
        case ":$PATH:" in
            *":$dir:"*) ;;
            *) export PATH="$dir:$PATH" ;;
        esac
    fi
}

_rig_prepend_path "$HOME/.local/bin"
_rig_prepend_path "$RIG_ROOT"
_rig_prepend_path "$RIG_ROOT/configs/bin"

if [ -z "${RIG_WORKSPACE_CHAIN:-}" ]; then
    RIG_WORKSPACE_CHAIN="$("$RIG_PYTHON" - "$RIG_ROOT" "$RIG_WORKSPACE" <<'PY' 2>/dev/null || printf '%s\n' "$RIG_WORKSPACE"
import sys
from pathlib import Path

sys.path.insert(0, str(Path(sys.argv[1]) / "configs" / "bin"))
from _rig_common import resolve_workspace_chain

for ws in resolve_workspace_chain(sys.argv[1], sys.argv[2]):
    print(ws)
PY
)"
fi

while IFS= read -r _rig_ws; do
    [ -n "$_rig_ws" ] && _rig_prepend_path "$RIG_ROOT/workspaces/$_rig_ws/bin"
done <<EOF
$RIG_WORKSPACE_CHAIN
EOF
unset _rig_ws

# Source shared command groups
for _rig_group in git navigation search ai worksets; do
    if [ -f "$RIG_ROOT/configs/zsh/${_rig_group}.zsh" ]; then
        . "$RIG_ROOT/configs/zsh/${_rig_group}.zsh"
    fi
done
unset _rig_group

# --- Core System & Development Commands ---

# @cmd: venv — Activate an existing Python virtualenv (default: .venv) or create one first
venv() {
    if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
        cat <<'EOF'
Usage: venv [<dir>]

Activate Python virtual environment <dir> (default: .venv), creating it if missing.
EOF
        return 0
    fi

    local env_dir="${1:-.venv}"
    if [ ! -d "$env_dir" ]; then
        printf "Creating virtual environment in '%s' with uv...\n" "$env_dir"
        uv venv "$env_dir" || return 1
    fi

    if [ -f "$env_dir/bin/activate" ]; then
        . "$env_dir/bin/activate"
    elif [ -f "$env_dir/Scripts/activate" ]; then
        . "$env_dir/Scripts/activate"
    else
        printf '✖ venv: Activation script not found in %s.\n' "$env_dir" >&2
        return 1
    fi
    printf 'Activated %s (%s)\n' "$env_dir" "$("$RIG_PYTHON" --version 2>&1)"
}

# @cmd: jwt — Decode JWT header, payload, and expiration from arg, stdin, or clipboard
jwt() {
    "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/jwt" "$@"
}

# @cmd: note — Workspace-aware Obsidian wiki/raw project note helper (pipes to stdout when redirected)
note() {
    "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/note" "$@"
}

# @cmd: rig — Run Rig manager (status, apply, diff, workspace, fonts, apps)
rig() {
    "${RIG_PYTHON:-python3}" "$RIG_ROOT/rig" "$@"
}

# @cmd: try — Temporarily install and run an Arch/AUR package, then keep, add to rig, or remove
try() {
    "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/try" "$@"
}

# @cmd: hx — Alias for 'helix'
alias hx='helix'

# @cmd: rigedit — Open local, workspace, or shared Zsh profile in $EDITOR
rigedit() {
    local editor="${VISUAL:-${EDITOR:-micro}}"
    local target=""
    local arg="${1:-local}"
    case "$arg" in
        -h|--help)
            cat <<'EOF'
Usage: rigedit [local|ws|workspace|shared|init|<module>]

Open a Zsh profile in $VISUAL/$EDITOR:
  local (default)    Local machine override ($RIG_LOCAL_PROFILE)
  ws, workspace      Active workspace profile (workspaces/$RIG_WORKSPACE/zsh/profile.zsh)
  shared, init       Shared entry point (configs/zsh/init.zsh)
  <module>           Shared module (e.g. ai, git, navigation, search, keybinds, worksets)
EOF
            return 0
            ;;
        local)
            target="${RIG_LOCAL_PROFILE:-$HOME/.local/state/rig/profile.local.zsh}"
            mkdir -p "$(dirname "$target")"
            ;;
        ws|workspace)
            local ws="${RIG_WORKSPACE:-personal}"
            target="$RIG_ROOT/workspaces/$ws/zsh/profile.zsh"
            ;;
        shared|init)
            target="$RIG_ROOT/configs/zsh/init.zsh"
            ;;
        *)
            local candidate="$RIG_ROOT/configs/zsh/${arg%.zsh}.zsh"
            if [ -f "$candidate" ]; then
                target="$candidate"
            else
                printf "✖ rigedit: Unknown profile '%s' (try: local, ws, shared, ai, git, navigation, search, keybinds)\n" "$arg" >&2
                return 1
            fi
            ;;
    esac
    eval "$editor \"\$target\""
}

# --- Prompt Context Variables & Interactive Zsh Configuration ---

_rig_update_prompt_vars() {
    local top
    top="$(git rev-parse --show-toplevel 2>/dev/null || true)"
    if [ -n "$top" ]; then
        export gr="$top"
        local branch
        branch="$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null || true)"
        export cb="$branch"
        if [ -n "$branch" ]; then
            local badge_cache="${RIG_STATE_HOME:-${XDG_STATE_HOME:-$HOME/.local/state}/rig}/workset-badges.tsv"
            if [ ! -f "$badge_cache" ] && command -v workset >/dev/null 2>&1; then
                command workset --refresh-badge-cache >/dev/null 2>&1 || true
            fi
            local found_badge="" w_root w_branch w_badge
            if [ -f "$badge_cache" ]; then
                while IFS=$'\t' read -r w_root w_branch w_badge; do
                    if [ "$w_root" = "$top" ] && [ "$w_branch" = "$branch" ]; then
                        found_badge="$w_badge"
                        break
                    fi
                done < "$badge_cache"
            fi
            if [ -n "$found_badge" ]; then
                export cw="$found_badge"
            else
                unset cw 2>/dev/null || true
            fi
        else
            unset cw 2>/dev/null || true
        fi
    else
        unset gr cb cw 2>/dev/null || true
    fi
}

if [ -n "${ZSH_VERSION:-}" ]; then
    # Only configure interactive Zsh plugins/prompt when running interactively
    if [[ -o interactive ]]; then
        if [ -z "${PTY_RING_SOCK:-}" ] && [ -z "${RIG_NO_PTY_RING_EXEC:-}" ] && \
           { [ -n "${WSL_DISTRO_NAME:-}" ] || [ -n "${WSL_INTEROP:-}" ]; } && \
           command -v pty-ring >/dev/null 2>&1; then
            _rig_zsh_bin="$(command -v zsh)"
            if [[ -o login ]]; then
                exec pty-ring "$_rig_zsh_bin" -l
            else
                exec pty-ring "$_rig_zsh_bin"
            fi
        fi
        HIST_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/zsh"
        CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
        mkdir -p "$HIST_DIR" "$CACHE_DIR"
        export HISTFILE="$HIST_DIR/history"
        export HISTSIZE=50000
        export SAVEHIST=50000

        setopt SHARE_HISTORY
        setopt HIST_IGNORE_ALL_DUPS
        setopt HIST_IGNORE_SPACE
        setopt HIST_REDUCE_BLANKS
        setopt AUTO_CD
        setopt INTERACTIVE_COMMENTS

        autoload -Uz compinit
        compinit -d "$CACHE_DIR/zcompdump"
        zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
        zstyle ':completion:*' menu select

        if command -v fzf >/dev/null 2>&1; then
            eval "$(fzf --zsh 2>/dev/null)" || {
                for _fzf_file in \
                    /usr/share/fzf/key-bindings.zsh \
                    /usr/share/fzf/completion.zsh \
                    /usr/share/doc/fzf/examples/key-bindings.zsh \
                    /usr/share/doc/fzf/examples/completion.zsh; do
                    [ -f "$_fzf_file" ] && . "$_fzf_file"
                done
                unset _fzf_file
            }
        fi

        for _autosug in \
            /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
            /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
            if [ -f "$_autosug" ]; then
                . "$_autosug"
                ZSH_AUTOSUGGEST_STRATEGY=(history completion)
                break
            fi
        done
        unset _autosug

        if [ -f "$RIG_ROOT/configs/zsh/keybinds.zsh" ]; then
            . "$RIG_ROOT/configs/zsh/keybinds.zsh"
        fi

        _rig_has_ghostty_osc133=0
        if [ -n "${GHOSTTY_RESOURCES_DIR:-}" ] && [ -f "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration" ]; then
            . "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
            _rig_has_ghostty_osc133=1
        fi

        _rig_pty_ring_zsh="${XDG_DATA_HOME:-$HOME/.local/share}/pty-ring/init.zsh"
        if [ -f "$_rig_pty_ring_zsh" ]; then
            . "$_rig_pty_ring_zsh"
        fi
        unset _rig_pty_ring_zsh
        if [ -n "${PTY_RING_SOCK:-}" ] && [ "$_rig_has_ghostty_osc133" -eq 0 ]; then
            _rig_pty_ring_precmd() {
                printf '\e]133;D;%s\a\e]133;A\a' "$?"
            }
            _rig_pty_ring_preexec_osc133() {
                local command_hex
                command_hex="$(printf '%s' "$1" | od -An -v -tx1 | tr -d '[:space:]')"
                printf '\e]777;pty-ring-cmd;%s\a' "$command_hex"
                printf '\e]133;C\a'
            }
            if [ -n "${precmd_functions+x}" ]; then
                precmd_functions=(_rig_pty_ring_precmd "${precmd_functions[@]}")
            else
                precmd_functions=(_rig_pty_ring_precmd)
            fi
            if [ -n "${preexec_functions+x}" ]; then
                preexec_functions+=(_rig_pty_ring_preexec_osc133)
            else
                preexec_functions=(_rig_pty_ring_preexec_osc133)
            fi
        fi

        if [ -n "${precmd_functions+x}" ]; then
            precmd_functions+=(_rig_update_prompt_vars)
        else
            precmd_functions=(_rig_update_prompt_vars)
        fi

        if command -v starship >/dev/null 2>&1; then
            eval "$(starship init zsh)"
        fi

        for _synhl in \
            /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
            /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
            if [ -f "$_synhl" ]; then
                . "$_synhl"
                break
            fi
        done
        unset _synhl
    fi
fi

# --- Workspace & Machine-Local Profile Layers ---

while IFS= read -r _rig_ws; do
    if [ -n "$_rig_ws" ] && [ -f "$RIG_ROOT/workspaces/$_rig_ws/zsh/profile.zsh" ]; then
        . "$RIG_ROOT/workspaces/$_rig_ws/zsh/profile.zsh"
    fi
done <<EOF
$RIG_WORKSPACE_CHAIN
EOF
unset _rig_ws

if [ -f "$RIG_LOCAL_PROFILE" ]; then
    . "$RIG_LOCAL_PROFILE"
fi
