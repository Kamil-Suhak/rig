# Shared issue file sets ('worksets') shell integration for Nushell (sourced by config.nu)

export def --wrapped workset [...args: string] {
    ^python3 ($env.RIG_ROOT | path join "configs" "bin" "workset") ...$args
}
