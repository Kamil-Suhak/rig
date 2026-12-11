# AI utilities, terminal capture, and rerun workflow (sourced by init.zsh)

_rig_last_history_command() {
    if [ -n "${RIG_LAST_COMMAND:-}" ]; then
        printf '%s' "$RIG_LAST_COMMAND"
        return 0
    fi
    if [ -n "${RIG_SHELL_HISTORY_FILE:-}" ] && [ -f "$RIG_SHELL_HISTORY_FILE" ]; then
        tail -n 1 "$RIG_SHELL_HISTORY_FILE" 2>/dev/null || true
        return 0
    fi
    fc -ln -1 -1 2>/dev/null | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' || true
}

# @cmd: lst — Extract output from recent completed command block(s) via pty-ring (e.g. lst, lst @2, lst -c, lst -i, lst -o, lst -p)
lst() {
    case "${1:-}" in
        -h|--help|-Help)
            cat <<'EOF'
Usage: lst [<selector>] [-i|--input] [-o|--output] [-c|--copy] [-p|--pick]

Print (or copy) command and output of recent completed command(s) recorded by pty-ring.
Selectors:
  1 / @1       Last completed command (default)
  N            Last N commands in chronological order
  @N           Nth-most-recent command (quoted '~N' also works)
  A..B         Chronological slice between offsets A and B (e.g. 3..2)

Options:
  -i, --input             Print only the command line(s) without output
  -o, --output            Omit '$ <command>' header and print output only
  -c, --copy              Copy result to clipboard
  -p, --pick              Interactively pick block(s) with fzf
  -h, --help              Show this help
EOF
            return 0
            ;;
    esac

    "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/ask-helper" lst "$@"
}

# @cmd: ask — Ask AI CLI (agy or copilot via RIG_ASK_ENGINE) in isolated ask-home (--ctx, --high, --local, --vault-cleanup, -r, -c)
ask() {
    case "${1:-}" in
        -h|--help|-Help)
            cat <<EOF
Usage: ask [--ctx [<sel>]] [--high] [--local] [--preview] [--confirm] [--vault-cleanup] [-r|--reply] [-c|--continue] [--keep-history] [<question>]

Query the active AI CLI (${RIG_ASK_ENGINE:-agy}) in an isolated ask-home with streamed response.
When run with no arguments on a TTY, prompts interactively for your question.
Accepts piped input (e.g. 'lst | ask "why did this fail?"').
Options:
  --ctx              Include terminal command/output slice (default @1; pass 2, @2, or 3..2 before question)
  --high             Use high-reasoning model (agy only)
  --local            Run in current working directory and inject active workset context
  --preview          Print the assembled prompt/context without sending
  --confirm          Preview the assembled prompt/context and confirm before sending (-y/--yes skips prompt)
  --vault-cleanup    Run '/vault-cleanup' in the active workspace's Obsidian vault directory
  -r, --reply        Send a follow-up prompt to the most recent ask conversation (inherits its cwd)
  -c, --continue     Open interactive session on the most recent ask conversation (inherits its cwd)
  --keep-history     Save conversation in main CLI state instead of ask-home (agy only)
  -h, --help         Show this help
EOF
            return 0
            ;;
    esac

    local engine="${RIG_ASK_ENGINE:-agy}"
    local last_cmd=""
    if command -v _rig_last_history_command >/dev/null 2>&1; then
        last_cmd="$(_rig_last_history_command)"
    fi

    if [ -n "$last_cmd" ]; then
        "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/ask-helper" run --engine "$engine" --fallback-command "$last_cmd" "$@"
    else
        "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/ask-helper" run --engine "$engine" "$@"
    fi
}

# @cmd: rerun — Re-run recent shell commands selected by N, @N, or A..B (-y to skip confirmation, -a <name> for ephemeral alias)
rerun() {
    if [ "${__RIG_IN_RERUN:-0}" = "1" ]; then
        printf '✖ rerun: Nested rerun invocation blocked.\n' >&2
        return 1
    fi

    local selector="@1"
    local assume_yes=0
    local got_selector=0
    local alias_name=""

    while [ "$#" -gt 0 ]; do
        case "$1" in
            -h|--help|-Help)
                cat <<'EOF'
Usage: rerun [<selector>] [-y|--yes] [-a|--alias <name>]
Alias: rr

Inspect and re-execute prior shell commands (skips 'rerun'/'rr' entries).

Selectors:
  @1           Last command (default)
  N            Last N commands in chronological order
  @N           Nth-most-recent command
  A..B         Chronological slice between offsets A and B (e.g. 3..2)

Options:
  -y, --yes             Skip confirmation prompt and execute immediately
  -a, --alias <name>    Save selected command(s) as an ephemeral shell alias for this session
  -h, --help            Show this help

Examples:
  rr                    Preview and re-run last command
  rr @2 -y              Immediately re-run 2nd-most-recent command
  rr 3..2 -a fix        Create ephemeral alias 'fix' chaining those commands
EOF
                return 0
                ;;
            -y|--yes|-Yes)
                assume_yes=1
                shift
                ;;
            -a|--alias)
                if [ "$#" -lt 2 ] || [ -z "${2:-}" ]; then
                    printf "✖ rerun: %s requires an alias name\n" "$1" >&2
                    return 2
                fi
                case "$2" in
                    -*|*=*|*[[:space:]]*)
                        printf "✖ rerun: Invalid alias name '%s'\n" "$2" >&2
                        return 2
                        ;;
                esac
                alias_name="$2"
                shift 2
                ;;
            *)
                if [ "$got_selector" -eq 0 ]; then
                    selector="$1"
                    got_selector=1
                    shift
                else
                    printf "✖ rerun: Unexpected argument '%s'\n" "$1" >&2
                    return 2
                fi
                ;;
        esac
    done

    local hist_dump=""
    if [ -n "${RIG_TEST_RERUN_HISTORY_FILE:-}" ] && [ -f "$RIG_TEST_RERUN_HISTORY_FILE" ]; then
        hist_dump="$(cat "$RIG_TEST_RERUN_HISTORY_FILE")"
    elif [ -n "${RIG_SHELL_HISTORY_FILE:-}" ] && [ -f "$RIG_SHELL_HISTORY_FILE" ]; then
        hist_dump="$(cat "$RIG_SHELL_HISTORY_FILE")"
    else
        hist_dump="$(fc -ln -200 -1 2>/dev/null | sed 's/^[[:space:]]*//' || true)"
    fi

    local selected_lines
    selected_lines="$("${RIG_PYTHON:-python3}" - "$RIG_ROOT" "$selector" "$hist_dump" <<'PY'
import importlib.machinery
import importlib.util
import shlex
import sys
from pathlib import Path

rig_root = Path(sys.argv[1])
selector = sys.argv[2]
hist_raw = sys.argv[3]

loader = importlib.machinery.SourceFileLoader("ask_helper", str(rig_root / "configs" / "bin" / "ask-helper"))
spec = importlib.util.spec_from_loader("ask_helper", loader)
ask_helper = importlib.util.module_from_spec(spec)
loader.exec_module(ask_helper)

def invokes_rerun(cmd: str) -> bool:
    # Check command verbs across ;, &&, ||, | boundaries while keeping 'echo rerun'
    try:
        lexer = shlex.shlex(cmd, posix=True, punctuation_chars=";|&")
        lexer.whitespace_split = True
        tokens = list(lexer)
    except ValueError:
        tokens = cmd.split()
    at_cmd_pos = True
    for tok in tokens:
        if tok in (";", "&&", "||", "|", "&"):
            at_cmd_pos = True
            continue
        if at_cmd_pos:
            if "=" in tok and not tok.startswith("="):
                continue
            if tok in ("rerun", "rr"):
                return True
            at_cmd_pos = False
    return False

candidates = [ln.strip() for ln in hist_raw.splitlines() if ln.strip() and not invokes_rerun(ln.strip())]
if not candidates:
    blocks = ask_helper.read_pty_ring_blocks()
    candidates = [b["command"] for b in blocks if b.get("command") and not invokes_rerun(b["command"])]

if not candidates:
    print("No prior commands found to re-run.", file=sys.stderr)
    sys.exit(1)

try:
    indices = ask_helper.resolve_block_indices(selector, len(candidates))
except ValueError as exc:
    print(str(exc), file=sys.stderr)
    sys.exit(1)

if not indices:
    print(f"Selector '{selector}' matched none of the {len(candidates)} recorded command(s).", file=sys.stderr)
    sys.exit(1)

for idx in indices:
    print(candidates[idx])
PY
)" || return $?

    local cmds=()
    local line
    while IFS= read -r line; do
        [ -n "$line" ] && cmds+=("$line")
    done <<<"$selected_lines"

    if [ "${#cmds[@]}" -eq 0 ]; then
        printf 'No matching commands selected for rerun.\n' >&2
        return 1
    fi

    if [ -n "$alias_name" ]; then
        local joined=""
        for line in "${cmds[@]}"; do
            if [ -n "$joined" ]; then
                joined="$joined && $line"
            else
                joined="$line"
            fi
        done
        alias "$alias_name=$joined"
        printf "✓ Created ephemeral alias '%s' -> %s\n" "$alias_name" "$joined"
        return 0
    fi

    printf '\nCommands to execute:\n'
    for line in "${cmds[@]}"; do
        printf '  > %s\n' "$line"
    done

    if [ "$assume_yes" -eq 0 ]; then
        local reply=""
        printf 'Proceed? [y/N]: '
        IFS= read -r reply || reply=""
        case "$reply" in
            y|Y|yes|YES|Yes) ;;
            *)
                printf 'Aborted.\n'
                return 0
                ;;
        esac
    fi

    export __RIG_IN_RERUN=1
    local rc=0
    for line in "${cmds[@]}"; do
        eval "$line"
        rc=$?
        if [ "$rc" -ne 0 ]; then
            printf '✖ Command exited with code %s: %s\n' "$rc" "$line" >&2
            export __RIG_IN_RERUN=0
            return "$rc"
        fi
    done
    export __RIG_IN_RERUN=0
    return 0
}

# @cmd: rr — Alias for 'rerun'
rr() {
    rerun "$@"
}

# @cmd: decide — Evaluate a scenario or piped input using the Gemini Decisions API
decide() {
    "${RIG_PYTHON:-python3}" "$RIG_ROOT/configs/bin/decide" "$@"
}

# @cmd: decision — Alias for 'decide'
decision() {
    decide "$@"
}

# @cmd: pc — Paste-clean clipboard into next prompt (print -z), or pipe to ask (-a) / decide (-d)
pc() {
    local mode="prompt"
    local flat=0

    while [ "$#" -gt 0 ]; do
        case "$1" in
            -h|--help)
                cat <<'EOF'
Usage: pc [-1|--flat] [-p|--print] [-a|--ask] [-d|--decide]

Paste-clean (pc): read clipboard via wl-paste, clean broken wraps/prompts while
preserving heredocs, pipes, chaining, and multi-command scripts.

Modes:
  (default)       Push cleaned command onto next prompt line via 'print -z' (does not execute)
  -p, --print     Print cleaned command to stdout (automatic when piped)
  -1, --flat      Force-flatten non-heredoc lines onto a single line
  -a, --ask       Pipe clipboard to 'ask' to explain the command and gotchas
  -d, --decide    Pipe clipboard to 'decide' to check if the command is safe to run
  -h, --help      Show this help
EOF
                return 0
                ;;
            -p|--print) mode="print"; shift ;;
            -1|--flat)  flat=1; shift ;;
            -a|--ask)   mode="ask"; shift ;;
            -d|--decide) mode="decide"; shift ;;
            *)
                printf "✖ pc: Unexpected argument '%s'\n" "$1" >&2
                return 2
                ;;
        esac
    done

    local raw
    raw="$(wl-paste --no-newline 2>/dev/null)" || {
        printf '✖ pc: Failed to read clipboard via wl-paste.\n' >&2
        return 1
    }
    if [ -z "$raw" ]; then
        printf '✖ pc: Clipboard is empty.\n' >&2
        return 1
    fi

    if [ "$mode" = "decide" ]; then
        printf '%s\n' "$raw" | decide "Is this shell command safe to run? Flag any destructive or risky parts."
        return $?
    fi
    if [ "$mode" = "ask" ]; then
        printf '%s\n' "$raw" | ask "Briefly explain what this command does and any gotchas."
        return $?
    fi

    local cleaned
    cleaned="$("${RIG_PYTHON:-python3}" - "$flat" <<'PY' <<< "$raw"
import re
import sys

flat = sys.argv[1] == "1"
text = sys.stdin.read().replace("\r\n", "\n").replace("\r", "\n")
lines = text.split("\n")

# Trim leading/trailing blank lines
while lines and not lines[0].strip():
    lines.pop(0)
while lines and not lines[-1].strip():
    lines.pop()

if not lines:
    sys.exit(0)

# Strip uniform TUI box-drawing margin (e.g. '│ ' or '┃ ')
non_empty = [ln for ln in lines if ln.strip()]
if non_empty and all(re.match(r"^[│┃]\s?", ln) for ln in non_empty):
    lines = [re.sub(r"^[│┃]\s?", "", ln) for ln in lines]

# Strip leading shell prompt prefix on first line (keep $VAR intact)
lines[0] = re.sub(r"^\s*(?:[$❯➜]\s+)", "", lines[0])

heredoc_re = re.compile(r"<<-?\s*['\"]?([A-Za-z_][A-Za-z0-9_]*)['\"]?")
out: list[str] = []
pending_delims: list[str] = []
in_heredoc = False

for ln in lines:
    if in_heredoc:
        out.append(ln)
        if ln.strip() == pending_delims[0]:
            pending_delims.pop(0)
            if not pending_delims:
                in_heredoc = False
        continue

    # Detect any heredocs started on this line
    found_delims = heredoc_re.findall(ln)

    if out:
        prev = out[-1]
        prev_r = prev.rstrip()
        cur_l = ln.lstrip()
        if prev_r.endswith("\\") and not prev_r.endswith("\\\\"):
            out[-1] = prev_r[:-1].rstrip() + (" " + cur_l if cur_l else "")
        elif flat and not found_delims:
            if cur_l:
                out[-1] = prev_r + " " + cur_l
        elif (
            prev_r.endswith(("|", "&&", "||"))
            or cur_l.startswith(("|", "&&", "||", "-"))
        ):
            out[-1] = prev_r + " " + cur_l
        else:
            out.append(ln)
    else:
        out.append(ln)

    if found_delims:
        pending_delims.extend(found_delims)
        in_heredoc = True

sys.stdout.write("\n".join(out))
PY
)" || return $?

    if [ "$mode" = "print" ] || [ ! -t 1 ]; then
        printf '%s\n' "$cleaned"
        return 0
    fi

    if [ -n "${ZSH_VERSION:-}" ]; then
        print -z -- "$cleaned"
    else
        printf '%s\n' "$cleaned"
    fi
}
