-- Session autostart hooks.
hl.on("hyprland.start", function ()
    hl.exec_cmd("sh -c 'dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP HYPRLAND_INSTANCE_SIGNATURE && systemctl --user restart quickshell.service'")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("clipse -listen")
    hl.exec_cmd("wl-paste --primary --type text --watch sh -c 'touch \"${XDG_RUNTIME_DIR:-/tmp}/primary-selection.stamp\"'")
    hl.exec_cmd("agy remote-control start")
end)
