# Aurora Slate Theme System

Single-source-of-truth palette and generator for `rig`. Edit **`palette.json`** (or a preset under **`presets/`**) — never edit the generated app theme files directly.

## Architecture

```
configs/theme/presets/*.json   (saved presets)
        │  aurora-theme use <slug>
        ▼
configs/theme/palette.json     (active palette)
        │  configs/theme/build_theme.py [--check | --reload]
        ▼
Generated targets (all in sync from one file):
  ├── configs/theme/quickshell-theme.json                              (live-watched by Theme.qml; no shell reload)
  ├── workspaces/personal/dotfiles/quickshell/shaders/aurora.frag
  ├── workspaces/personal/dotfiles/quickshell/shaders/aurora.frag.qsb  (compiled via qsb --qt6)
  ├── configs/gemini/themes/aurora-slate.json                          (agy CLI theme)
  ├── configs/helix/themes/aurora_slate.toml                           ([palette] block)
  ├── configs/starship/starship.toml                                   ([palettes.aurora_slate] block)
  ├── workspaces/personal/dotfiles/yazi/theme.toml
  ├── workspaces/personal/dotfiles/zathura/zathurarc
  ├── workspaces/personal/dotfiles/hypr/theme.lua                      (generated loader -> hypr/themes/<slug>.lua)
  ├── workspaces/personal/dotfiles/hypr/scripts/powermenu.sh           (item accent hexes only)
  ├── workspaces/personal/dotfiles/hangar/theme.css                    (CSS custom properties override)
  └── workspaces/personal/dotfiles/ghostty/themes/aurora-theme         (ANSI palette + terminal colors)
```

`rig apply` (when `dotfiles` is included) runs `build_theme.py --reload` automatically (and `--check` under `--what-if`).

## CLI & GUI

- **`aurora-theme`** (`configs/bin/aurora-theme`, symlinked at `~/.local/bin/aurora-theme`)
  - `aurora-theme` — interactive preset picker with truecolor ANSI gradient swatches
  - `aurora-theme list [--json]` — list presets (`*` marks active; `--json` consumed by Quickshell `/theme`)
  - `aurora-theme use <slug> [--no-wallpaper]` — copy preset → `palette.json`, rebuild all targets, reload Hyprland, switch wallpaper folder
  - `aurora-theme next` — cycle immediately to the next preset
  - `aurora-theme cycle status|toggle|on|off|tick|interval [minutes] [--json]` — automatic theme cycling (off by default, 60m interval)
  - `aurora-theme wallpaper <slug> <folder>` — bind a wallpaper folder under `~/Pictures/wallpapers/` (or `all` / path / `""`) to a preset
  - `aurora-theme save <slug>` — snapshot current `palette.json` into `presets/<slug>.json`
  - `aurora-theme rm <slug>` — delete a preset (`aurora-slate` requires `--force`)
  - `aurora-theme gui` — launch the floating GTK4 color wheel (`configs/theme/picker.py`, Hyprland float rule `aurora-picker-float`)
  - `aurora-theme check` — verify generated files match `palette.json` (exits `1` on drift)

## Palette Schema (`palette.json`)

Every preset JSON must include `"name"` and `"colors"` with `#rrggbb` hex values:

| Group | Keys | Purpose |
| --- | --- | --- |
| **Surfaces** | `bg`, `bg_line`, `bg_elevated`, `bg_elevated_hi`, `bg_sel`, `bg_sel_primary`, `border` | Base backgrounds, elevated cards, selection highlights, hairlines |
| **Text** | `fg`, `fg_dim`, `muted` | Primary, secondary, and muted text |
| **Hyprland Border** | `aurora_start`, `aurora_end` | 45° `active_border` gradient in `hyprland.lua` |
| **Accents** | `cyan`, `mint`, `amber`, `coral`, `violet` | Core semantic accents across Quickshell, Helix, Starship, Yazi, Zathura, powermenu |
| **Lockscreen Shader** | `lock_bg_top`, `lock_bg_bot`, `lock_violet`, `lock_blue`, `lock_cyan`, `lock_mint` | Compiled into `aurora.frag` / `aurora.frag.qsb` (4-stop flowing gradient + base) |
| **`agy` Overrides** | `agy_accent`, `agy_border`, `agy_muted`, `agy_dim`, `agy_user`, `agy_link`, `agy_task`, `agy_string`, `agy_comment`, `agy_func`, `agy_atom`, `agy_builtin`, `agy_operator` | Tuned for readability over Ghostty's translucent blur (diff washes & hover tints are auto-derived in `build_theme.py`) |

Optional top-level `"hypr"` object (defaults to `aurora-slate` values if omitted): `gaps_in`, `gaps_out`, `border_size`, `border_angle`, `rounding`, `rounding_power`, `active_opacity`, `inactive_opacity`, `shadow_range`, `shadow_render_power`, `shadow_color`, `blur_size`, `blur_passes`, `blur_vibrancy`.

## Adding a New Preset

1. Copy an existing file in `configs/theme/presets/` (e.g. `aurora-slate.json`) to `presets/<slug>.json` (slug: lowercase `[a-z0-9][a-z0-9._-]*`).
2. Update `"name"` and `"colors"` (all `#rrggbb` lowercase hex).
3. Test with `aurora-theme use <slug>` and confirm `aurora-theme check` passes.

## Gotchas for Future Agents

1. **Never edit generated files directly** — edit `palette.json` or `presets/*.json`, then run `build_theme.py` (or `aurora-theme use`). `rig apply` will warn/overwrite manual edits.
2. **Never rename `configs/gemini/themes/aurora-slate.json` or its JSON `"name"` (`"aurora-theme"`)** — `agy` tracks the active theme by `"name"` and live-reloads that file via symlink (`~/.gemini/antigravity-cli/themes`). Keeping `"name": "aurora-theme"` fixed means switching presets updates `agy` immediately without ever re-picking in `/theme`.
3. **Never write directly to `~/.gemini/antigravity-cli/themes/`** — agent `write_file` is blocked by a hardcoded protection boundary there. Always write into `rig/configs/gemini/themes/` (or via `build_theme.py`).
4. **Always keep `"paintScreen": false` in `agy` theme JSON** — setting it to `true` paints an opaque background over Ghostty's `0.92` blur.
5. **No hardcoded hexes in Quickshell QML/JS** — use `Theme.*` tokens (`Theme.bgDeep`, `Theme.divider`, `Theme.bgHoverSubtle`, `Theme.cyanTintBg`, etc.) and `Theme.accent(name)` for dynamic JS accent lookups (e.g. `DockDetectors.js`).
6. **Shader recompilation** — `build_theme.py` recompiles `aurora.frag.qsb` with `/usr/lib/qt6/bin/qsb --qt6` whenever `aurora.frag` changes. Keep that tool available when modifying lockscreen colors.
7. **Hyprland float rule** — `picker.py` uses GTK `application_id = "aurora-picker"`, matched by `aurora-picker-float` in `hyprland.lua`. Do not change the `application_id` without updating the rule.
