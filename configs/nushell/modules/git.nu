# Git workflow commands with structured Nushell outputs where they shine (sourced by config.nu)

# Structured git status: returns a record { branch, upstream, ahead, behind, stashes, files }
# Pipeable! e.g. `st | get files | where staged == "M"`
export def st [--raw (-r)] {
    if $raw {
        ^python3 ($env.RIG_ROOT | path join "configs" "bin" "st")
        return
    }

    let check = (^git rev-parse --is-inside-work-tree | complete)
    if $check.exit_code != 0 {
        error make { msg: "st: not inside a git repository" }
    }

    let lines = (^git status --porcelain=v2 --branch | lines)
    mut branch = "(detached)"
    mut upstream = ""
    mut ahead = 0
    mut behind = 0
    mut files = []

    for l in $lines {
        if ($l | str starts-with "# branch.head ") {
            $branch = ($l | str replace "# branch.head " "")
        } else if ($l | str starts-with "# branch.upstream ") {
            $upstream = ($l | str replace "# branch.upstream " "")
        } else if ($l | str starts-with "# branch.ab ") {
            let ab = ($l | str replace "# branch.ab " "" | split row " ")
            $ahead = ($ab.0 | str replace "+" "" | into int)
            $behind = ($ab.1 | str replace "-" "" | into int)
        } else if ($l | str starts-with "1 ") or ($l | str starts-with "2 ") {
            let parts = ($l | split row " ")
            let xy = $parts.1
            let path = if ($l | str starts-with "2 ") {
                ($parts | skip 9 | str join " ")
            } else {
                ($parts | skip 8 | str join " ")
            }
            $files = ($files | append {
                staged: ($xy | str substring 0..1)
                unstaged: ($xy | str substring 1..2)
                path: $path
            })
        } else if ($l | str starts-with "? ") {
            $files = ($files | append {
                staged: "?"
                unstaged: "?"
                path: ($l | str substring 2..)
            })
        } else if ($l | str starts-with "u ") {
            let parts = ($l | split row " ")
            $files = ($files | append {
                staged: "U"
                unstaged: "U"
                path: ($parts | skip 10 | str join " ")
            })
        }
    }

    let stash_count = (^git stash list | lines | length)

    {
        branch: $branch
        upstream: (if ($upstream | is-empty) { "-" } else { $upstream })
        ahead: $ahead
        behind: $behind
        stashes: $stash_count
        clean: ($files | is-empty)
        files: $files
    }
}

# Scan repos or project roots for unpushed commits and dirty trees
export def --wrapped unpushed [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "unpushed") ...$args
}

# Context-aware git diff viewer (unstaged, staged, all, up, pr <branch>, last)
export def --wrapped gdiff [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "git-rig-diff") ...$args
}

# Switch git branches (direct or interactive fzf picker)
export def b [branch?: string] {
    let check = (^git rev-parse --is-inside-work-tree | complete)
    if $check.exit_code != 0 {
        error make { msg: "b: not inside a git repository" }
    }

    if ($branch | is-not-empty) {
        let local = (^git show-ref --verify --quiet $"refs/heads/($branch)" | complete)
        if $local.exit_code == 0 {
            ^git switch $branch
        } else {
            let track = (^git switch --track $"origin/($branch)" | complete)
            if $track.exit_code != 0 {
                ^git switch $branch
            }
        }
        return
    }

    let branches = (
        ^git branch --all --format=%(refname:short)
        | lines
        | where { |x| not ($x | str ends-with "/HEAD") }
        | uniq
        | sort
    )
    let choice = ($branches | str join "\n" | ^fzf --height 40% --reverse --prompt="branch> " | str trim)
    if ($choice | is-empty) { return }

    if ($choice | str starts-with "origin/") {
        let local_name = ($choice | str replace "origin/" "")
        let local = (^git show-ref --verify --quiet $"refs/heads/($local_name)" | complete)
        if $local.exit_code == 0 {
            ^git switch $local_name
        } else {
            ^git switch --track $choice
        }
    } else {
        ^git switch $choice
    }
}

# Create and switch to a new branch (optionally from a base branch)
export def nb [new_branch: string, base?: string] {
    if ($base | is-not-empty) {
        ^git switch -c $new_branch $base
    } else {
        ^git switch -c $new_branch
    }
}

# Structured git log table (default 20 commits). Use --graph (-g) for classic ASCII graph.
export def lg [
    count: int = 20
    --graph (-g)   # Show classic colored git --graph instead of Nu table
] {
    if $graph {
        ^git log --graph --decorate --oneline -n $count
        return
    }

    let sep = (char unit_sep)
    ^git log -n $count $"--format=%h($sep)%ad($sep)%an($sep)%D($sep)%s" --date=short
    | lines
    | each { |l|
        let p = ($l | split row $sep)
        {
            hash: ($p.0? | default "")
            date: ($p.1? | default "")
            author: ($p.2? | default "")
            refs: ($p.3? | default "")
            subject: ($p.4? | default "")
        }
    }
}

# Stage all changes and create a temporary bypass-hooks WIP commit
export def wip [...note: string] {
    let check = (^git rev-parse --is-inside-work-tree | complete)
    if $check.exit_code != 0 {
        error make { msg: "wip: not inside a git repository" }
    }
    if (^git status --porcelain | str trim | is-empty) {
        print "Working tree is clean; nothing to wip."
        return
    }
    let msg = if ($note | is-empty) {
        "chore: wip"
    } else {
        $"chore: wip - ($note | str join ' ')"
    }
    ^git add -A
    ^git commit --no-verify -m $msg
}

# Undo latest commit back to working tree only if it is a WIP commit
export def unwip [] {
    let subject = (^git log -1 --pretty=%s | str trim)
    if ($subject | str starts-with "chore: wip") or ($subject | str lowercase | str starts-with "wip") {
        ^git reset HEAD~1
    } else {
        error make { msg: $"unwip: latest commit '($subject)' is not a WIP commit" }
    }
}

# Browse/apply git stashes interactively (--list returns structured Nu table)
export def stashes [--list (-l)] {
    let raw = (^git stash list | lines)
    if ($raw | is-empty) {
        return (if $list { [] } else { print "No stashes." })
    }

    if $list {
        return ($raw | each { |l|
            let parts = ($l | split row ": " -n 3)
            {
                ref: ($parts.0? | default "")
                branch: ($parts.1? | default "")
                message: ($parts.2? | default "")
            }
        })
    }

    let selected = ($raw | str join "\n" | ^fzf --height 50% --reverse --delimiter=: --preview="git stash show -p {1}" --prompt="stash> " | str trim)
    if ($selected | is-empty) { return }
    let ref = ($selected | split row ":" | first)
    if ($ref | is-not-empty) {
        ^git stash apply $ref
    }
}

# Change directory to the top-level root of the current git repository
export def --env groot [] {
    let res = (^git rev-parse --show-toplevel | complete)
    if $res.exit_code != 0 {
        error make { msg: "groot: not inside a git repository" }
    }
    cd ($res.stdout | str trim)
}
