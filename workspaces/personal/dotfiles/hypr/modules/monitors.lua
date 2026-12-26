-- Hyprland monitor layout loader (reads nwg-displays monitors.conf if present).
local monitors_conf = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/hypr/monitors.conf"
local mf = io.open(monitors_conf, "r")
local loaded_monitors = false
if mf then
    for line in mf:lines() do
        local spec = line:match("^%s*monitor%s*=%s*(.+)$")
        if spec then
            local parts = {}
            for p in spec:gmatch("[^,]+") do
                parts[#parts + 1] = p:match("^%s*(.-)%s*$")
            end
            if #parts >= 2 and parts[2] == "disable" then
                hl.monitor({ output = parts[1], disabled = true })
                loaded_monitors = true
            elseif #parts >= 4 then
                local cfg = {
                    output   = parts[1],
                    mode     = parts[2],
                    position = parts[3],
                    scale    = tonumber(parts[4]) or parts[4],
                }
                for i = 5, #parts - 1, 2 do
                    local k, v = parts[i], parts[i + 1]
                    if k == "vrr" then cfg.vrr = tonumber(v) or v
                    elseif k == "transform" then cfg.transform = tonumber(v) or v
                    elseif k == "bitdepth" then cfg.bitdepth = tonumber(v) or v
                    end
                end
                hl.monitor(cfg)
                loaded_monitors = true
            end
        end
    end
    mf:close()
end

if not loaded_monitors then
    hl.monitor({
        output   = "eDP-1",
        mode     = "1920x1080@60",
        position = "1640x1152",
        scale    = 1.333333,
    })
    hl.monitor({
        output   = "HDMI-A-1",
        mode     = "2560x1440@144",
        position = "0x0",
        scale    = 1.25,
    })
end

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})
