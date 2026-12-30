# Unified filename & content search for Nushell (sourced by config.nu)

# Search filenames (default, via fd) or file contents (-s/--str, via rg).
# Returns structured table with --table (-t), or picks/copies path interactively.
export def seek [
    query?: string
    path: string = "."
    --str (-s)            # Search file contents instead of filenames
    --fixed (-F)          # Literal / multiline fixed-string search (rg -F -U)
    --pick (-p)           # Pick a matching file interactively (fzf) and copy path
    --open (-o)           # Pick a matching file and open in $EDITOR
    --files-only (-l)     # Print matching filenames only
    --case-sensitive (-c) # Case-sensitive matching
    --table (-t)          # Return structured Nu table instead of raw output
] {
    let q = if ($query | is-empty) {
        ^wl-paste --no-newline | str trim
    } else {
        $query
    }
    if ($q | is-empty) {
        error make { msg: "Usage: seek <query> [<path>] [-s] [-F] [-p] [-o] [-t]" }
    }

    if not $str and not $fixed {
        let matches = (^fd --hidden --exclude .git $q $path | lines)
        if ($matches | is-empty) {
            return (if $table { [] } else { print $"No files matching '($q)'." })
        }
        if $table {
            return ($matches | each { |m| { path: ($m | path expand), name: ($m | path basename) } })
        }
        let chosen = if ($matches | length) == 1 {
            $matches.0
        } else {
            $matches | str join "\n" | ^fzf --height 50% --reverse --prompt="seek> " --preview="bat --style=numbers --color=always --line-range :80 {}" | str trim
        }
        if ($chosen | is-empty) { return }
        let abs = ($chosen | path expand)
        $abs | ^wl-copy
        print $"Copied: ($abs)"
        if $open { ^$env.EDITOR $abs }
        return
    }

    mut rg_args = ["--no-heading", "--line-number", "--column"]
    if not $case_sensitive { $rg_args = ($rg_args | append "--smart-case") }
    if $fixed { $rg_args = ($rg_args | append ["-F", "-U"]) }
    if $files_only or $pick or $open { $rg_args = ($rg_args | append "-l") }

    if $table and not $files_only and not $pick and not $open {
        return (
            ^rg ...$rg_args --color=never $q $path
            | lines
            | each { |l|
                let p = ($l | split row ":" -n 4)
                {
                    file: ($p.0? | default "")
                    line: (($p.1? | default "0") | into int)
                    col: (($p.2? | default "0") | into int)
                    text: ($p.3? | default "" | str trim)
                }
            }
        )
    }

    if $pick or $open {
        let files = (^rg ...$rg_args $q $path | lines)
        if ($files | is-empty) {
            print $"No matches for '($q)'."
            return
        }
        let chosen = if ($files | length) == 1 {
            $files.0
        } else {
            $files | str join "\n" | ^fzf --height 50% --reverse --prompt="seek> " --preview="bat --style=numbers --color=always --line-range :80 {}" | str trim
        }
        if ($chosen | is-empty) { return }
        let abs = ($chosen | path expand)
        $abs | ^wl-copy
        print $"Copied: ($abs)"
        if $open { ^$env.EDITOR $abs }
        return
    }

    ^rg ...$rg_args $q $path
}
