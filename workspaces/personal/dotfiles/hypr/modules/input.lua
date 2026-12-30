-- Input, gestures, and per-device overrides.
hl.config({
    input = {
        kb_layout  = "pl",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 1,

        sensitivity   = 0,
        accel_profile = "flat",

        touchpad = {
            natural_scroll = true,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})

hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})

hl.device({
    name          = "syna32c7:00-06cb:cecd-touchpad",
    accel_profile = "adaptive",
})

-- Auto-disable built-in laptop keyboard while the Logitech USB receiver is plugged in.
local logitech_kbd = "/dev/input/by-id/usb-Logitech_USB_Receiver-event-kbd"
local last_builtin_enabled = nil
_G.rig_builtin_kbd_enabled = true
_G.rig_on_builtin_kbd_change = _G.rig_on_builtin_kbd_change or {}

local function logitech_present()
    local f, _, code = io.open(logitech_kbd, "r")
    if f then
        f:close()
        return true
    end
    return code == 13 -- EACCES: device node exists
end

local function sync_builtin_keyboard()
    local want_enabled = not logitech_present()
    if want_enabled == last_builtin_enabled then return end
    last_builtin_enabled = want_enabled
    _G.rig_builtin_kbd_enabled = want_enabled
    hl.device({
        name    = "at-translated-set-2-keyboard",
        enabled = want_enabled,
    })
    for _, cb in ipairs(_G.rig_on_builtin_kbd_change) do
        cb(want_enabled)
    end
end

sync_builtin_keyboard()
hl.timer(sync_builtin_keyboard, { timeout = 2000, type = "repeat" })
