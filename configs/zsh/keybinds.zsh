# Force standard emacs keymap (prevents EDITOR=vim/nvim from hijacking zle into vi-mode)
bindkey -e

# Stop word jumps/deletions at path separators (/, -, ., _) like Bash and code editors
WORDCHARS='*?[]~=&;!#$%^(){}<>'

# Ctrl+Left / Ctrl+Right (xterm/VTE/Windows Terminal + application cursor modes)
bindkey '^[[1;5D' backward-word
bindkey '^[[1;5C' forward-word
bindkey '^[Od'    backward-word
bindkey '^[Oc'    forward-word

# Ctrl+Backspace (GNOME Console/Terminal & Windows Terminal send ^H; CSI-u terminals send ^[[127;5u)
bindkey '^H'        backward-kill-word
bindkey '^[[127;5u' backward-kill-word

# Ctrl+Delete (forward word deletion) + Home/End
bindkey '^[[3;5~' kill-word
bindkey '^[[H'    beginning-of-line
bindkey '^[[F'    end-of-line

# Ctrl+Alt+V: paste clipboard flattened onto a single line (fixes TUI soft-wrap line breaks)
_rig_paste_flat() {
    local clip=""
    if command -v wl-paste >/dev/null 2>&1; then
        clip="$(wl-paste --no-newline 2>/dev/null)"
    elif command -v pbpaste >/dev/null 2>&1; then
        clip="$(pbpaste 2>/dev/null)"
    elif command -v powershell.exe >/dev/null 2>&1; then
        clip="$(powershell.exe -NoProfile -Command Get-Clipboard 2>/dev/null)"
    fi
    [ -n "$clip" ] || return 0
    clip="$(printf '%s' "$clip" | tr '\r\n' '  ' | sed -E 's/[[:space:]]*\\[[:space:]]+/ /g; s/[[:space:]]+/ /g; s/^ //; s/ $//')"
    LBUFFER+="$clip"
}
zle -N _rig_paste_flat
bindkey '^[^V'      _rig_paste_flat
bindkey '^[[118;7u' _rig_paste_flat
bindkey '^Xv'       _rig_paste_flat
