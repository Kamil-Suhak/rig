#!/usr/bin/env python3
"""Tiny floating GTK4 color picker GUI for Aurora Slate palette.json."""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, Gtk  # noqa: E402

THEME_DIR = Path(__file__).resolve().parents[1] / "theme"
PRESETS_DIR = THEME_DIR / "presets"
PALETTE_PATH = THEME_DIR / "palette.json"
BUILD_SCRIPT = THEME_DIR / "build_theme.py"

FIELD_LABELS: list[tuple[str, str]] = [
    ("bg", "Surface · Background"),
    ("bg_line", "Surface · Cursor Line"),
    ("bg_elevated", "Surface · Elevated"),
    ("bg_elevated_hi", "Surface · Elevated High"),
    ("bg_sel", "Surface · Selection"),
    ("bg_sel_primary", "Surface · Primary Selection"),
    ("border", "Surface · Border"),
    ("fg", "Text · Primary"),
    ("fg_dim", "Text · Secondary"),
    ("muted", "Text · Muted"),
    ("aurora_start", "Hyprland Border · Start"),
    ("aurora_end", "Hyprland Border · End"),
    ("cyan", "Accent · Cyan"),
    ("mint", "Accent · Mint"),
    ("amber", "Accent · Amber"),
    ("coral", "Accent · Coral"),
    ("violet", "Accent · Violet"),
    ("lock_bg_top", "Lockscreen · Base Top"),
    ("lock_bg_bot", "Lockscreen · Base Bottom"),
    ("lock_violet", "Lockscreen · Gradient Violet"),
    ("lock_blue", "Lockscreen · Gradient Blue"),
    ("lock_cyan", "Lockscreen · Gradient Cyan"),
    ("lock_mint", "Lockscreen · Gradient Mint"),
    ("agy_accent", "agy · Accent (headings & inline code)"),
    ("agy_border", "agy · Border"),
    ("agy_muted", "agy · Muted"),
    ("agy_dim", "agy · Dim"),
    ("agy_user", "agy · User Prompt"),
    ("agy_link", "agy · File Links"),
    ("agy_task", "agy · Task Headers"),
    ("agy_string", "agy · Code String"),
    ("agy_comment", "agy · Code Comment"),
    ("agy_func", "agy · Code Function"),
    ("agy_atom", "agy · Code Constant"),
    ("agy_builtin", "agy · Code Builtin"),
    ("agy_operator", "agy · Code Operator"),
]


def hex_to_rgba(hex_str: str) -> Gdk.RGBA:
    rgba = Gdk.RGBA()
    if not rgba.parse(hex_str):
        rgba.parse("#33ccff")
    return rgba


def rgba_to_hex(rgba: Gdk.RGBA) -> str:
    r = max(0, min(255, round(rgba.red * 255)))
    g = max(0, min(255, round(rgba.green * 255)))
    b = max(0, min(255, round(rgba.blue * 255)))
    return f"#{r:02x}{g:02x}{b:02x}"


class AuroraPickerApp(Gtk.Application):
    def __init__(self) -> None:
        super().__init__(application_id="aurora-picker")
        self.data = json.loads(PALETTE_PATH.read_text(encoding="utf-8"))
        self.colors: dict[str, str] = {k: v.lower() for k, v in self.data["colors"].items()}
        self.saved_colors = dict(self.colors)
        self.keys = [k for k, _ in FIELD_LABELS if k in self.colors]
        for k in self.colors:
            if k not in self.keys:
                self.keys.append(k)
        self.labels = [dict(FIELD_LABELS).get(k, k) for k in self.keys]
        self.updating = False
        self.css_provider = Gtk.CssProvider()
        self.presets = self._load_presets()

    def _load_presets(self) -> list[tuple[str, dict]]:
        if not PRESETS_DIR.is_dir():
            return []
        out: list[tuple[str, dict]] = []
        for p in sorted(PRESETS_DIR.glob("*.json")):
            try:
                out.append((p.stem, json.loads(p.read_text(encoding="utf-8"))))
            except (OSError, json.JSONDecodeError):
                continue
        return out

    def do_activate(self) -> None:
        win = Gtk.ApplicationWindow(application=self, title="Aurora Slate Picker")
        win.set_default_size(440, 540)
        win.set_resizable(True)

        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(),
            self.css_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION,
        )

        root = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        root.set_margin_top(16)
        root.set_margin_bottom(16)
        root.set_margin_start(16)
        root.set_margin_end(16)
        win.set_child(root)

        # Preset selector (when presets exist)
        if self.presets:
            preset_labels = ["Preset: (current)"] + [
                d.get("name", s) for s, d in self.presets
            ]
            self.preset_dd = Gtk.DropDown.new_from_strings(preset_labels)
            self.preset_dd.set_selected(0)
            self.preset_dd.connect("notify::selected", self.on_preset_changed)
            root.append(self.preset_dd)

        # Live gradient previews (Hyprland border + Lockscreen shader)
        self.preview_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.border_preview = Gtk.Box()
        self.border_preview.set_size_request(-1, 10)
        self.border_preview.add_css_class("border-preview")
        self.lock_preview = Gtk.Box()
        self.lock_preview.set_size_request(-1, 28)
        self.lock_preview.add_css_class("lock-preview")
        self.preview_box.append(self.border_preview)
        self.preview_box.append(self.lock_preview)
        root.append(self.preview_box)

        # Dropdown field selector
        self.dropdown = Gtk.DropDown.new_from_strings(self.labels)
        self.dropdown.set_selected(0)
        self.dropdown.connect("notify::selected", self.on_field_changed)
        root.append(self.dropdown)

        # Native GTK4 color wheel / editor
        self.chooser = Gtk.ColorChooserWidget(show_editor=True, use_alpha=False)
        self.chooser.set_vexpand(True)
        self.chooser.connect("notify::rgba", self.on_color_changed)
        root.append(self.chooser)

        # Status & action row
        footer = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        self.status_label = Gtk.Label(label="")
        self.status_label.set_xalign(0.0)
        self.status_label.set_hexpand(True)
        self.status_label.add_css_class("dim-label")

        reset_btn = Gtk.Button(label="Reset")
        reset_btn.connect("clicked", self.on_reset)

        apply_btn = Gtk.Button(label="Save & Apply")
        apply_btn.add_css_class("suggested-action")
        apply_btn.connect("clicked", self.on_apply)

        footer.append(self.status_label)
        footer.append(reset_btn)
        footer.append(apply_btn)
        root.append(footer)

        self.refresh_css()
        self.sync_chooser_to_selected()
        win.present()

    def current_key(self) -> str:
        idx = self.dropdown.get_selected()
        return self.keys[idx]

    def refresh_css(self) -> None:
        c = self.colors
        css = f"""
        window {{
            background-color: {c.get('bg', '#0e141b')};
            color: {c.get('fg', '#d8e2ec')};
        }}
        .border-preview {{
            border-radius: 5px;
            background: linear-gradient(90deg, {c.get('aurora_start', '#33ccff')}, {c.get('aurora_end', '#00ff99')});
        }}
        .lock-preview {{
            border-radius: 8px;
            background: linear-gradient(90deg, {c.get('lock_violet', '#5c45a8')}, {c.get('lock_blue', '#266eb3')}, {c.get('lock_cyan', '#33b3db')}, {c.get('lock_mint', '#1ac794')});
        }}
        """
        self.css_provider.load_from_data(css.encode("utf-8"))

    def sync_chooser_to_selected(self) -> None:
        self.updating = True
        key = self.current_key()
        self.chooser.set_rgba(hex_to_rgba(self.colors[key]))
        self.status_label.set_text(f"{key}: {self.colors[key]}")
        self.updating = False

    def on_preset_changed(self, dropdown: Gtk.DropDown, _pspec: object) -> None:
        idx = dropdown.get_selected()
        if idx <= 0 or idx > len(self.presets):
            return
        slug, preset_data = self.presets[idx - 1]
        self.data = json.loads(json.dumps(preset_data))
        self.colors = {k: v.lower() for k, v in self.data.get("colors", {}).items()}
        self.sync_chooser_to_selected()
        self.refresh_css()
        self.status_label.set_text(f"Loaded {preset_data.get('name', slug)} (unsaved)")

    def on_field_changed(self, _dropdown: Gtk.DropDown, _pspec: object) -> None:
        self.sync_chooser_to_selected()

    def on_color_changed(self, chooser: Gtk.ColorChooserWidget, _pspec: object) -> None:
        if self.updating:
            return
        key = self.current_key()
        hx = rgba_to_hex(chooser.get_rgba())
        self.colors[key] = hx
        self.status_label.set_text(f"{key}: {hx} (unsaved)")
        self.refresh_css()

    def on_reset(self, _btn: Gtk.Button) -> None:
        key = self.current_key()
        self.colors[key] = self.saved_colors[key]
        self.sync_chooser_to_selected()
        self.refresh_css()

    def on_apply(self, _btn: Gtk.Button) -> None:
        self.data["colors"] = self.colors
        PALETTE_PATH.write_text(json.dumps(self.data, indent=2) + "\n", encoding="utf-8")
        res = subprocess.run(
            [sys.executable, str(BUILD_SCRIPT), "--reload"],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode == 0:
            self.saved_colors = dict(self.colors)
            self.status_label.set_text("Applied everywhere.")
        else:
            msg = (res.stderr or res.stdout).strip().splitlines()[-1:] or ["Build failed"]
            self.status_label.set_text(msg[0])


def main() -> int:
    app = AuroraPickerApp()
    return app.run(sys.argv)


if __name__ == "__main__":
    raise SystemExit(main())
