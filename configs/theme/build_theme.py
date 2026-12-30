#!/usr/bin/env python3
"""Single-source-of-truth Aurora Slate theme generator for rig."""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
from pathlib import Path

from build_cursor import build_hyprcursor_theme, cursor_theme_name, resolve_cursor_spec

RIG_ROOT = Path(__file__).resolve().parents[2]
PALETTE_PATH = Path(__file__).resolve().parent / "palette.json"
QSB_BIN = Path("/usr/lib/qt6/bin/qsb")


def _hex_to_rgb(hex_color: str) -> tuple[int, int, int]:
    h = hex_color.lstrip("#")
    if len(h) != 6:
        raise ValueError(f"Expected #rrggbb hex color, got: {hex_color!r}")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def _rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{max(0, min(255, r)):02x}{max(0, min(255, g)):02x}{max(0, min(255, b)):02x}"


def blend(base_hex: str, top_hex: str, alpha: float) -> str:
    br, bg, bb = _hex_to_rgb(base_hex)
    tr, tg, tb = _hex_to_rgb(top_hex)
    return _rgb_to_hex(
        round(br * (1.0 - alpha) + tr * alpha),
        round(bg * (1.0 - alpha) + tg * alpha),
        round(bb * (1.0 - alpha) + tb * alpha),
    )


def hex_to_vec3(hex_color: str) -> str:
    r, g, b = _hex_to_rgb(hex_color)
    return f"vec3({r / 255.0:.3f}, {g / 255.0:.3f}, {b / 255.0:.3f})"


def with_alpha_prefix(hex_color: str, alpha_hex: str) -> str:
    return f"#{alpha_hex.lower()}{hex_color.lstrip('#').lower()}"


def with_alpha_suffix(hex_color: str, alpha_hex: str) -> str:
    return f"{hex_color.lstrip('#').lower()}{alpha_hex.lower()}"


DEFAULT_HYPR: dict[str, int | float | str] = {
    "gaps_in": 10,
    "gaps_out": 20,
    "border_size": 2,
    "border_angle": 45,
    "rounding": 10,
    "rounding_power": 2,
    "active_opacity": 1.0,
    "inactive_opacity": 0.99,
    "shadow_range": 4,
    "shadow_render_power": 3,
    "shadow_color": "0xee1a1a1a",
    "blur_size": 3,
    "blur_passes": 1,
    "blur_vibrancy": 0.1696,
}


def resolve_active_slug(raw: dict, colors: dict[str, str]) -> str:
    explicit = str(raw.get("slug") or "").strip().lower()
    if explicit:
        return explicit
    presets_dir = Path(__file__).resolve().parent / "presets"
    if presets_dir.is_dir():
        for p in sorted(presets_dir.glob("*.json")):
            try:
                pdata = json.loads(p.read_text(encoding="utf-8"))
                pcolors = {k: v.lower() for k, v in pdata.get("colors", {}).items()}
                if pcolors == colors:
                    return p.stem
            except (OSError, json.JSONDecodeError):
                continue
    return ""


def load_palette(path: Path = PALETTE_PATH) -> tuple[str, str, dict[str, str], dict[str, int | float | str], dict]:
    raw = json.loads(path.read_text(encoding="utf-8"))
    name = raw.get("name", "Aurora Slate")
    colors = {k: v.lower() for k, v in raw["colors"].items()}
    slug = resolve_active_slug(raw, colors)
    hypr = {**DEFAULT_HYPR, **raw.get("hypr", {})}
    cursor = raw.get("cursor", {}) if isinstance(raw.get("cursor"), dict) else {}
    return slug, name, colors, hypr, cursor


def render_quickshell_theme_json(c: dict[str, str], h: dict[str, int | float | str]) -> str:
    radius_island = max(0, min(20, int(h["rounding"])))
    radius_pill = max(2, min(14, round(int(h["rounding"]) * 0.75)))
    data = {
        "bgDeep": c["bg"],
        "bgGlass": with_alpha_prefix(c["bg"], "c7"),
        "bgElevated": with_alpha_prefix(c["bg_elevated"], "e0"),
        "bgPill": with_alpha_prefix(c["bg_elevated"], "66"),
        "bgHover": with_alpha_prefix(c["cyan"], "26"),
        "bgHoverSubtle": with_alpha_prefix(c["cyan"], "14"),
        "borderSubtle": with_alpha_prefix(c["border"], "8c"),
        "borderHighlight": with_alpha_prefix(c["fg"], "26"),
        "divider": with_alpha_prefix(c["border"], "1f"),
        "auroraStart": c["aurora_start"],
        "auroraEnd": c["aurora_end"],
        "textPrimary": c["fg"],
        "textMuted": c["muted"],
        "cyan": c["cyan"],
        "mint": c["mint"],
        "amber": c["amber"],
        "coral": c["coral"],
        "violet": c["violet"],
        "lockBgTop": c["lock_bg_top"],
        "lockBgBot": c["lock_bg_bot"],
        "lockViolet": c["lock_violet"],
        "lockBlue": c["lock_blue"],
        "lockCyan": c["lock_cyan"],
        "lockMint": c["lock_mint"],
        "cyanTintBg": with_alpha_prefix(c["cyan"], "20"),
        "cyanTintBorder": with_alpha_prefix(c["cyan"], "55"),
        "violetTintBg": with_alpha_prefix(c["violet"], "22"),
        "violetTintBorder": with_alpha_prefix(c["violet"], "55"),
        "amberTintBg": with_alpha_prefix(c["amber"], "1a"),
        "amberTintBorder": with_alpha_prefix(c["amber"], "44"),
        "amberPillBg": with_alpha_prefix(c["amber"], "26"),
        "coralTintBg": with_alpha_prefix(c["coral"], "26"),
        "coralPillBg": with_alpha_prefix(c["coral"], "2e"),
        "radiusIsland": radius_island,
        "radiusPill": radius_pill,
    }
    return json.dumps(data, indent=2) + "\n"


def render_aurora_frag(_c: dict[str, str]) -> str:
    return """#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uAspect;
    vec4 uBgTop;
    vec4 uBgBot;
    vec4 uViolet;
    vec4 uBlue;
    vec4 uCyan;
    vec4 uMint;
};

// Interleaved gradient noise for banding-free 8-bit output
float ign(vec2 p) {
    return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

void main() {
    vec2 uv = qt_TexCoord0;
    float t = uTime;

    // Deep midnight base (driven live from Theme.lockBgTop / Theme.lockBgBot)
    vec3 bgTop = uBgTop.rgb;
    vec3 bgBot = uBgBot.rgb;
    vec3 col = mix(bgTop, bgBot, uv.y);

    // Organic flowing wave bounds (traveling left -> right)
    float x = uv.x * uAspect * 0.7;
    float topWave = 0.16
        + 0.065 * sin(x * 2.4 - t * 0.85 + 0.4)
        + 0.032 * sin(x * 4.5 - t * 1.40 - 0.8);
    float botWave = 0.84
        + 0.062 * sin(x * 2.6 - t * 0.78 + 2.2)
        + 0.030 * sin(x * 4.8 - t * 1.30 + 0.9);

    // Crisp anti-aliased curtain edge
    float bandMask = smoothstep(topWave - 0.012, topWave + 0.012, uv.y)
                   * (1.0 - smoothstep(botWave - 0.012, botWave + 0.012, uv.y));

    // Flowing gradient inside the curtain (driven live from Theme.lock* uniforms)
    float flow = uv.x * 1.15 - t * 0.12 + 0.14 * sin(uv.y * 3.2 + t * 0.45);
    float p = fract(flow);

    vec3 cViolet = uViolet.rgb;
    vec3 cBlue   = uBlue.rgb;
    vec3 cCyan   = uCyan.rgb;
    vec3 cMint   = uMint.rgb;

    vec3 waveCol;
    if (p < 0.25) {
        waveCol = mix(cViolet, cBlue, smoothstep(0.0, 0.25, p));
    } else if (p < 0.50) {
        waveCol = mix(cBlue, cCyan, smoothstep(0.25, 0.50, p));
    } else if (p < 0.75) {
        waveCol = mix(cCyan, cMint, smoothstep(0.50, 0.75, p));
    } else {
        waveCol = mix(cMint, cViolet, smoothstep(0.75, 1.0, p));
    }

    // Subtle secondary dark veil along top & bottom
    float topVeil = 1.0 - 0.36 * (1.0 - smoothstep(topWave, topWave + 0.08, uv.y));
    float botVeil = 1.0 - 0.42 * smoothstep(botWave - 0.08, botWave, uv.y);

    // Soft center luminance lift behind the Arch emblem
    vec2 centered = (uv - 0.5) * vec2(uAspect, 1.0);
    float centerGlow = exp(-dot(centered, centered) * 3.8) * 0.12;

    col = mix(col, waveCol * topVeil * botVeil + centerGlow * cCyan, bandMask);

    // Sub-LSB dither to eliminate 8-bit banding completely
    col += (ign(gl_FragCoord.xy) - 0.5) / 255.0;

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
"""


def render_agy_theme(name: str, c: dict[str, str]) -> str:
    payload = {
        "name": "aurora-theme",
        "base": "dark",
        "light": False,
        "paintScreen": False,
        "cursor": c["mint"],
        "colors": {
            "bg": c["bg"],
            "fg": c["fg"],
            "accent": c["agy_accent"],
            "border": c["agy_border"],
            "userFg": c["agy_user"],
            "agentFg": c["mint"],
            "addFg": c["mint"],
            "addBg": blend(c["bg"], c["mint"], 0.08),
            "addWordBg": blend(c["bg"], c["mint"], 0.18),
            "removeFg": c["coral"],
            "removeBg": blend(c["bg"], c["coral"], 0.12),
            "removeWordBg": blend(c["bg"], c["coral"], 0.24),
            "lineNumFg": blend(c["bg"], c["agy_muted"], 0.52),
            "toolFg": c["violet"],
            "taskFg": c["agy_task"],
            "errorFg": c["coral"],
            "warningFg": c["amber"],
            "linkFg": c["agy_link"],
            "mutedFg": c["agy_muted"],
            "dimFg": c["agy_dim"],
            "hoverBg": blend(c["bg"], c["agy_accent"], 0.10),
            "searchBg": blend(c["bg"], c["agy_accent"], 0.16),
            "searchActiveBg": blend(c["bg"], c["mint"], 0.22),
        },
        "code": {
            "keyword": c["violet"],
            "string": c["agy_string"],
            "comment": c["agy_comment"],
            "number": c["amber"],
            "type": c["amber"],
            "func": c["agy_func"],
            "atom": c["agy_atom"],
            "variable": c["fg"],
            "builtin": c["agy_builtin"],
            "operator": c["agy_operator"],
            "meta": c["coral"],
            "property": c["fg"],
            "tag": c["coral"],
        },
    }
    return json.dumps(payload, indent=2) + "\n"


def render_helix_theme(c: dict[str, str]) -> str:
    path = RIG_ROOT / "configs/helix/themes/aurora_slate.toml"
    text = path.read_text(encoding="utf-8")
    block = f"""[palette]
bg = "{c['bg']}"
bg_line = "{c['bg_line']}"
bg_elevated = "{c['bg_elevated']}"
bg_sel = "{c['bg_sel']}"
bg_sel_primary = "{c['bg_sel_primary']}"
border = "{c['border']}"
fg = "{c['fg']}"
fg_dim = "{c['fg_dim']}"
muted = "{c['muted']}"
cyan = "{c['cyan']}"
mint = "{c['mint']}"
amber = "{c['amber']}"
coral = "{c['coral']}"
violet = "{c['violet']}"
"""
    return re.sub(r"\[palette\][\s\S]*\Z", block, text)


def render_starship_toml(c: dict[str, str]) -> str:
    path = RIG_ROOT / "configs/starship/starship.toml"
    text = path.read_text(encoding="utf-8")
    block = f"""[palettes.aurora_slate]
bg_deep = "{c['bg']}"
bg_slate = "{c['bg_elevated']}"
bg_elevated = "{c['bg_elevated_hi']}"
fg_primary = "{c['fg']}"
fg_muted = "{c['muted']}"
cyan = "{c['cyan']}"
mint = "{c['mint']}"
violet = "{c['violet']}"
amber = "{c['amber']}"
coral = "{c['coral']}"
"""
    return re.sub(r"\[palettes\.aurora_slate\][\s\S]*?(?=\n\[)", block, text)


def render_yazi_theme(c: dict[str, str]) -> str:
    return f"""# Aurora Slate theme for Yazi (generated from configs/theme/palette.json)

[mgr]
cwd = {{ fg = "{c['cyan']}", bold = true }}

hovered         = {{ fg = "{c['bg']}", bg = "{c['cyan']}", bold = true }}
preview_hovered = {{ underline = true }}

find_keyword  = {{ fg = "{c['amber']}", bold = true, italic = true, underline = true }}
find_position = {{ fg = "{c['violet']}", bg = "reset", bold = true, italic = true }}

marker_copied   = {{ fg = "{c['mint']}", bg = "{c['mint']}" }}
marker_cut      = {{ fg = "{c['coral']}", bg = "{c['coral']}" }}
marker_marked   = {{ fg = "{c['cyan']}", bg = "{c['cyan']}" }}
marker_selected = {{ fg = "{c['amber']}", bg = "{c['amber']}" }}

tab_active   = {{ fg = "{c['bg']}", bg = "{c['cyan']}", bold = true }}
tab_inactive = {{ fg = "{c['fg']}", bg = "{c['bg_elevated']}" }}
tab_width    = 1

count_copied   = {{ fg = "{c['bg']}", bg = "{c['mint']}" }}
count_cut      = {{ fg = "{c['bg']}", bg = "{c['coral']}" }}
count_selected = {{ fg = "{c['bg']}", bg = "{c['amber']}" }}

border_symbol = "│"
border_style  = {{ fg = "{c['border']}" }}

[mode]
normal_main = {{ fg = "{c['bg']}", bg = "{c['cyan']}", bold = true }}
normal_alt  = {{ fg = "{c['cyan']}", bg = "{c['bg_elevated']}" }}
select_main = {{ fg = "{c['bg']}", bg = "{c['mint']}", bold = true }}
select_alt  = {{ fg = "{c['mint']}", bg = "{c['bg_elevated']}" }}
unset_main  = {{ fg = "{c['bg']}", bg = "{c['coral']}", bold = true }}
unset_alt   = {{ fg = "{c['coral']}", bg = "{c['bg_elevated']}" }}

[status]
overall   = {{ fg = "{c['fg']}", bg = "{c['bg']}" }}
sep_left  = {{ open = "", close = "" }}
sep_right = {{ open = "", close = "" }}

progress_label  = {{ fg = "{c['fg']}", bold = true }}
progress_normal = {{ fg = "{c['cyan']}", bg = "{c['bg_elevated']}" }}
progress_error  = {{ fg = "{c['coral']}", bg = "{c['bg_elevated']}" }}

perm_type  = {{ fg = "{c['cyan']}" }}
perm_read  = {{ fg = "{c['mint']}" }}
perm_write = {{ fg = "{c['amber']}" }}
perm_exec  = {{ fg = "{c['coral']}" }}
perm_sep   = {{ fg = "{c['muted']}" }}

[pick]
border   = {{ fg = "{c['cyan']}" }}
active   = {{ fg = "{c['violet']}", bold = true }}
inactive = {{ fg = "{c['fg']}" }}

[input]
border   = {{ fg = "{c['cyan']}" }}
title    = {{ fg = "{c['cyan']}" }}
value    = {{ fg = "{c['fg']}" }}
selected = {{ reversed = true }}

[cmp]
border = {{ fg = "{c['cyan']}" }}

[tasks]
border  = {{ fg = "{c['cyan']}" }}
title   = {{ fg = "{c['cyan']}" }}
hovered = {{ fg = "{c['bg']}", bg = "{c['cyan']}" }}

[which]
mask            = {{ bg = "{c['bg']}" }}
cand            = {{ fg = "{c['cyan']}" }}
rest            = {{ fg = "{c['muted']}" }}
desc            = {{ fg = "{c['fg']}" }}
separator       = "  "
separator_style = {{ fg = "{c['border']}" }}

[help]
on      = {{ fg = "{c['cyan']}" }}
run     = {{ fg = "{c['violet']}" }}
desc    = {{ fg = "{c['fg']}" }}
hovered = {{ reversed = true, bold = true }}
footer  = {{ fg = "{c['bg']}", bg = "{c['fg']}" }}

[notify]
title_info  = {{ fg = "{c['cyan']}" }}
title_warn  = {{ fg = "{c['amber']}" }}
title_error = {{ fg = "{c['coral']}" }}

[filetype]
rules = [
  {{ mime = "image/*", fg = "{c['violet']}" }},
  {{ mime = "{{audio,video}}/*", fg = "{c['amber']}" }},
  {{ mime = "application/{{zip,rar,7z*,tar,gzip,xz,zstd,bzip*}}", fg = "{c['coral']}" }},
  {{ mime = "application/{{pdf,doc,rtf}}", fg = "{c['mint']}" }},
  {{ url = "*", is = "orphan", fg = "{c['coral']}" }},
  {{ url = "*", is = "exec", fg = "{c['mint']}" }},
  {{ url = "*/", fg = "{c['cyan']}", bold = true }},
]
"""


def render_zathura(c: dict[str, str]) -> str:
    cr, cg, cb = _hex_to_rgb(c["cyan"])
    mr, mg, mb = _hex_to_rgb(c["mint"])
    return f"""# Aurora Slate theme & defaults for Zathura (generated from configs/theme/palette.json)

set font "JetBrainsMono Nerd Font 11"
set selection-clipboard "clipboard"
set window-title-basename true
set statusbar-home-tilde true
set adjust-open "best-fit"
set scroll-step 60

set default-bg              "{c['bg']}"
set default-fg              "{c['fg']}"

set statusbar-bg            "{c['bg_elevated']}"
set statusbar-fg            "{c['fg']}"

set inputbar-bg             "{c['bg_elevated']}"
set inputbar-fg             "{c['cyan']}"

set notification-bg         "{c['bg_elevated']}"
set notification-fg         "{c['fg']}"
set notification-error-bg   "{c['bg_elevated']}"
set notification-error-fg   "{c['coral']}"
set notification-warning-bg "{c['bg_elevated']}"
set notification-warning-fg "{c['amber']}"

set completion-bg           "{c['bg_elevated']}"
set completion-fg           "{c['fg']}"
set completion-group-bg     "{c['bg']}"
set completion-group-fg     "{c['muted']}"
set completion-highlight-bg "{c['cyan']}"
set completion-highlight-fg "{c['bg']}"

set index-bg                "{c['bg']}"
set index-fg                "{c['fg']}"
set index-active-bg         "{c['cyan']}"
set index-active-fg         "{c['bg']}"

set highlight-color         "rgba({cr}, {cg}, {cb}, 0.35)"
set highlight-active-color  "rgba({mr}, {mg}, {mb}, 0.45)"

set recolor                 false
set recolor-keephue         true
set recolor-darkcolor       "{c['fg']}"
set recolor-lightcolor      "{c['bg']}"
"""


def render_hypr_theme_lua(
    slug: str,
    name: str,
    c: dict[str, str],
    h: dict[str, int | float | str],
    cursor_cfg: dict | None = None,
) -> str:
    theme_file = RIG_ROOT / "workspaces/personal/dotfiles/hypr/themes" / f"{slug}.lua"
    cursor_name = cursor_theme_name(slug)
    cursor_size = int(resolve_cursor_spec(c, cursor_cfg)["size"])
    if slug and theme_file.is_file():
        return (
            "-- Generated by configs/theme/build_theme.py — do not edit directly.\n"
            f"-- Active theme: {name} ({slug})\n"
            f'hl.env("HYPRCURSOR_THEME", "{cursor_name}")\n'
            f'hl.env("HYPRCURSOR_SIZE", "{cursor_size}")\n'
            'local hypr_dir = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr"\n'
            f'dofile(hypr_dir .. "/themes/{slug}.lua")\n'
        )

    start = f"rgba({with_alpha_suffix(c['aurora_start'], 'ee')})"
    end = f"rgba({with_alpha_suffix(c['aurora_end'], 'ee')})"
    inactive = f"rgba({with_alpha_suffix(c['border'], 'aa')})"
    return f"""-- Generated by configs/theme/build_theme.py — do not edit directly.
-- Active theme: {name} (custom preset fallback)
hl.config({{
    general = {{
        gaps_in     = {h['gaps_in']},
        gaps_out    = {h['gaps_out']},
        border_size = {h['border_size']},
        col = {{
            active_border   = {{ colors = {{ "{start}", "{end}" }}, angle = {h['border_angle']} }},
            inactive_border = "{inactive}",
        }},
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    }},
    decoration = {{
        rounding         = {h['rounding']},
        rounding_power   = {h['rounding_power']},
        active_opacity   = {h['active_opacity']},
        inactive_opacity = {h['inactive_opacity']},
        dim_inactive     = false,
        shadow = {{
            enabled      = true,
            range        = {h['shadow_range']},
            render_power = {h['shadow_render_power']},
            sharp        = false,
            offset       = {{ 0, 2 }},
            color        = {h['shadow_color']},
        }},
        glow = {{ enabled = false }},
        blur = {{
            enabled      = true,
            variant      = 0,
            size         = {h['blur_size']},
            passes       = {h['blur_passes']},
            vibrancy     = {h['blur_vibrancy']},
            proportional = false,
        }},
        wobble = {{ enabled = false }},
    }},
    animations = {{ enabled = true }},
}})
"""


def render_powermenu(c: dict[str, str]) -> str:
    path = RIG_ROOT / "workspaces/personal/dotfiles/hypr/scripts/powermenu.sh"
    text = path.read_text(encoding="utf-8")
    replacements = {
        "Lock": c["cyan"],
        "Suspend": c["mint"],
        "Logout": c["violet"],
        "Reboot": c["amber"],
        "Shutdown": c["coral"],
    }
    for label, color in replacements.items():
        text = re.sub(
            rf'("label":\s*"{label}".*?"accent":\s*)"#[0-9a-fA-F]{{6}}"',
            rf'\1"{color}"',
            text,
        )
    return text


def _rgba_css(hex_color: str, alpha: float) -> str:
    r, g, b = _hex_to_rgb(hex_color)
    return f"rgba({r}, {g}, {b}, {alpha:g})"


def render_hangar_css(c: dict[str, str], h: dict[str, int | float | str]) -> str:
    rounding = int(h["rounding"])
    radius_sm = max(2, min(8, round(rounding * 0.5)))
    radius_md = max(2, min(14, round(rounding * 0.75)))
    angle = int(h["border_angle"])
    return f"""/* Generated by configs/theme/build_theme.py — edit configs/theme/palette.json */
:root {{
  --bg-app: {c['bg']};
  --bg-panel: {c['bg_line']};
  --bg-panel-glass: {_rgba_css(c['bg_line'], 0.78)};
  --bg-elevated: {c['bg_elevated']};
  --bg-input: {blend(c['bg'], '#000000', 0.15)};
  --bg-log: {blend(c['bg'], '#000000', 0.25)};
  --bg-hover: {_rgba_css(c['fg'], 0.04)};
  --bg-active: {_rgba_css(c['fg'], 0.08)};

  --border: {_rgba_css(c['border'], 0.55)};
  --border-control: {_rgba_css(c['border'], 0.85)};
  --border-strong: {c['border']};

  --text: {c['fg']};
  --text-secondary: {c['fg_dim']};
  --text-muted: {c['muted']};

  --aurora-start: {c['aurora_start']};
  --aurora-end: {c['aurora_end']};
  --aurora-angle: {angle}deg;
  --aurora-glow-start: {_rgba_css(c['aurora_start'], 0.08)};

  --accent: {c['cyan']};
  --accent-solid: {c['cyan']};
  --accent-ink: {c['bg']};
  --accent-subtle: {_rgba_css(c['cyan'], 0.12)};
  --accent-hover: {_rgba_css(c['cyan'], 0.2)};
  --accent-border: {_rgba_css(c['cyan'], 0.34)};
  --accent-border-hover: {_rgba_css(c['cyan'], 0.55)};
  --accent-row: {_rgba_css(c['cyan'], 0.04)};
  --accent-row-hover: {_rgba_css(c['cyan'], 0.075)};
  --accent-mint: {c['mint']};

  --error: {c['coral']};
  --error-text: {blend(c['coral'], c['fg'], 0.28)};
  --error-subtle: {_rgba_css(c['coral'], 0.12)};
  --error-border: {_rgba_css(c['coral'], 0.3)};
  --error-hover: {_rgba_css(c['coral'], 0.18)};
  --warn: {c['amber']};

  --radius-sm: {radius_sm}px;
  --radius-md: {radius_md}px;
}}
"""


def render_ghostty_theme(c: dict[str, str]) -> str:
    soft_fg = blend(c["fg"], c["fg_dim"], 0.62)
    bright_red = blend(c["coral"], soft_fg, 0.16)
    bright_green = blend(c["mint"], soft_fg, 0.16)
    bright_yellow = blend(c["amber"], soft_fg, 0.16)
    bright_blue = blend(c["agy_link"], soft_fg, 0.12)
    bright_magenta = blend(c["violet"], soft_fg, 0.16)
    return f"""# Generated by configs/theme/build_theme.py — edit configs/theme/palette.json
background = {c['bg']}
foreground = {soft_fg}
cursor-color = {c['mint']}
cursor-text = {c['bg']}
selection-background = {c['bg_sel_primary']}
selection-foreground = {soft_fg}

palette = 0={c['bg_elevated']}
palette = 1={c['coral']}
palette = 2={c['mint']}
palette = 3={c['amber']}
palette = 4={c['agy_accent']}
palette = 5={c['violet']}
palette = 6={c['cyan']}
palette = 7={c['fg_dim']}
palette = 8={c['muted']}
palette = 9={bright_red}
palette = 10={bright_green}
palette = 11={bright_yellow}
palette = 12={bright_blue}
palette = 13={bright_magenta}
palette = 14={c['aurora_start']}
palette = 15={soft_fg}
"""


def render_fastfetch_config(
    slug: str,
    name: str,
    c: dict[str, str],
    cursor_cfg: dict | None = None,
) -> str:
    spec = resolve_cursor_spec(c, cursor_cfg)
    pack_labels = {
        "colloid": "Colloid",
        "graphite": "Graphite",
        "phinger": "Phinger",
        "rose-pine": "Rosé Pine",
    }
    pack_label = pack_labels.get(str(spec["pack"]), str(spec["pack"]).title())
    cursor_label = f"{pack_label} · {name} ({spec['size']}px)"
    theme_label = f"{name} (aurora-theme)"

    payload = {
        "$schema": "https://github.com/fastfetch-cli/fastfetch/raw/dev/doc/json_schema.json",
        "logo": {
            "color": {
                "1": c["aurora_start"],
                "2": c["aurora_start"],
            }
        },
        "display": {
            "color": {
                "keys": c["aurora_start"],
                "title": c["aurora_start"],
            }
        },
        "modules": [
            "title",
            "separator",
            "os",
            "host",
            "kernel",
            "uptime",
            "packages",
            "shell",
            "display",
            "wm",
            {"type": "custom", "key": "Theme", "format": theme_label},
            "icons",
            "font",
            {"type": "custom", "key": "Cursor", "format": cursor_label},
            {
                "type": "command",
                "key": "Terminal",
                "text": 'if [ -n "$TERM_PROGRAM" ]; then printf "%s%s" "$TERM_PROGRAM" "${TERM_PROGRAM_VERSION:+ $TERM_PROGRAM_VERSION}"; else printf "%s" "${TERM:-unknown}"; fi',
            },
            "cpu",
            "gpu",
            "memory",
            "swap",
            "disk",
            "localip",
            "battery",
            "locale",
            "break",
            "colors",
        ],
    }
    return json.dumps(payload, indent=2) + "\n"


def render_nushell_theme(c: dict[str, str]) -> str:
    return f"""# Generated by configs/theme/build_theme.py — edit configs/theme/palette.json
$env.config.color_config = {{
    separator: "{c['border']}"
    leading_trailing_space_bg: {{ attr: n }}
    header: {{ fg: "{c['aurora_start']}", attr: b }}
    empty: "{c['muted']}"
    bool: "{c['amber']}"
    int: "{c['amber']}"
    float: "{c['amber']}"
    filesize: "{c['mint']}"
    duration: "{c['cyan']}"
    date: "{c['violet']}"
    range: "{c['amber']}"
    string: "{c['mint']}"
    nothing: "{c['muted']}"
    binary: "{c['violet']}"
    cell-path: "{c['cyan']}"
    row_index: {{ fg: "{c['muted']}", attr: b }}
    record: "{c['fg']}"
    list: "{c['fg']}"
    block: "{c['fg']}"
    hints: "{c['muted']}"
    search_result: {{ bg: "{c['bg_sel_primary']}", fg: "{c['fg']}" }}

    shape_garbage: {{ fg: "{c['bg']}", bg: "{c['coral']}", attr: b }}
    shape_binary: "{c['violet']}"
    shape_bool: "{c['amber']}"
    shape_int: "{c['amber']}"
    shape_float: "{c['amber']}"
    shape_range: "{c['amber']}"
    shape_internalcall: {{ fg: "{c['cyan']}", attr: b }}
    shape_external: "{c['coral']}"
    shape_externalarg: "{c['fg']}"
    shape_external_resolved: {{ fg: "{c['mint']}", attr: b }}
    shape_literal: "{c['fg']}"
    shape_operator: "{c['aurora_end']}"
    shape_signature: {{ fg: "{c['mint']}", attr: b }}
    shape_string: "{c['amber']}"
    shape_string_interpolation: "{c['cyan']}"
    shape_datetime: "{c['violet']}"
    shape_list: "{c['cyan']}"
    shape_table: "{c['cyan']}"
    shape_record: "{c['cyan']}"
    shape_block: "{c['violet']}"
    shape_filepath: {{ fg: "{c['cyan']}", attr: u }}
    shape_directory: {{ fg: "{c['cyan']}", attr: u }}
    shape_globpattern: {{ fg: "{c['amber']}", attr: b }}
    shape_variable: "{c['violet']}"
    shape_flag: "{c['violet']}"
    shape_custom: {{ fg: "{c['mint']}", attr: b }}
    shape_nothing: "{c['muted']}"
    shape_pipe: {{ fg: "{c['aurora_end']}", attr: b }}
    shape_redirection: "{c['coral']}"
}}
"""


def build_all(check: bool = False, reload_wm: bool = False) -> int:
    slug, name, c, h, cursor_cfg = load_palette()
    targets: list[tuple[Path, str]] = [
        (RIG_ROOT / "configs/theme/quickshell-theme.json", render_quickshell_theme_json(c, h)),
        (RIG_ROOT / "workspaces/personal/dotfiles/quickshell/shaders/aurora.frag", render_aurora_frag(c)),
        (RIG_ROOT / "configs/gemini/themes/aurora-slate.json", render_agy_theme(name, c)),
        (RIG_ROOT / "configs/helix/themes/aurora_slate.toml", render_helix_theme(c)),
        (RIG_ROOT / "configs/starship/starship.toml", render_starship_toml(c)),
        (RIG_ROOT / "configs/nushell/theme.nu", render_nushell_theme(c)),
        (RIG_ROOT / "workspaces/personal/dotfiles/yazi/theme.toml", render_yazi_theme(c)),
        (RIG_ROOT / "workspaces/personal/dotfiles/zathura/zathurarc", render_zathura(c)),
        (RIG_ROOT / "workspaces/personal/dotfiles/hypr/theme.lua", render_hypr_theme_lua(slug, name, c, h, cursor_cfg)),
        (RIG_ROOT / "workspaces/personal/dotfiles/hypr/scripts/powermenu.sh", render_powermenu(c)),
        (RIG_ROOT / "workspaces/personal/dotfiles/hangar/theme.css", render_hangar_css(c, h)),
        (RIG_ROOT / "workspaces/personal/dotfiles/ghostty/themes/aurora-theme", render_ghostty_theme(c)),
        (RIG_ROOT / "workspaces/personal/dotfiles/fastfetch/config.jsonc", render_fastfetch_config(slug, name, c, cursor_cfg)),
    ]

    drifted: list[Path] = []
    frag_changed = False
    for path, content in targets:
        existing = path.read_text(encoding="utf-8") if path.exists() else None
        if existing != content:
            drifted.append(path)
            if path.name == "aurora.frag":
                frag_changed = True
            if not check:
                path.parent.mkdir(parents=True, exist_ok=True)
                tmp = path.with_suffix(path.suffix + ".tmp")
                tmp.write_text(content, encoding="utf-8")
                if path.exists():
                    os.chmod(tmp, path.stat().st_mode & 0o777)
                os.replace(tmp, path)

    if check:
        if drifted:
            print("Theme drift detected:")
            for p in drifted:
                print(f"  - {p.relative_to(RIG_ROOT)}")
            return 1
        print("Theme files are in sync with palette.json.")
        return 0

    frag_path = RIG_ROOT / "workspaces/personal/dotfiles/quickshell/shaders/aurora.frag"
    qsb_path = frag_path.with_suffix(".frag.qsb")
    if (frag_changed or not qsb_path.exists()) and QSB_BIN.exists():
        subprocess.run(
            [str(QSB_BIN), "--qt6", "-o", str(qsb_path), str(frag_path)],
            check=True,
        )
        print(f"Compiled {qsb_path.relative_to(RIG_ROOT)}")

    cursor_res = build_hyprcursor_theme(slug, name, c, cursor_cfg)
    if cursor_res:
        cursor_name, cursor_size = cursor_res
        print(f"Built hyprcursor theme: {cursor_name} ({resolve_cursor_spec(c, cursor_cfg)['pack']} @ {cursor_size}px)")
    else:
        cursor_name, cursor_size = None, 28

    print(f"Updated {len(drifted)} file(s) from palette.json.")

    if reload_wm and os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        subprocess.run(["hyprctl", "reload"], check=False, stdout=subprocess.DEVNULL)
        print("Reloaded Hyprland.")
        if cursor_name:
            subprocess.run(["hyprctl", "setcursor", "Qogir-cursors", "24"], check=False, stdout=subprocess.DEVNULL)
            subprocess.run(["hyprctl", "setcursor", cursor_name, str(cursor_size)], check=False, stdout=subprocess.DEVNULL)
            print(f"Applied cursor: {cursor_name} ({cursor_size}px)")
        res = subprocess.run(
            ["pkill", "-SIGUSR2", "-x", "ghostty"],
            check=False,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if res.returncode == 0:
            print("Reloaded Ghostty.")

    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Build Aurora Slate themes from palette.json")
    parser.add_argument("--check", action="store_true", help="Report drift without writing files")
    parser.add_argument("--reload", action="store_true", help="Reload Hyprland after applying")
    args = parser.parse_args()
    return build_all(check=args.check, reload_wm=args.reload)


if __name__ == "__main__":
    raise SystemExit(main())
