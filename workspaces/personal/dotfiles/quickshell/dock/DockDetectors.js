.pragma library

function evalCalc(expr) {
    if (!expr) return ""
    var trimmed = String(expr).trim()
    var hasEq = trimmed.indexOf("=") === 0
    var clean = trimmed.replace(/^=\s*/, "").trim()
    if (!clean || !/^[0-9+\-*/().%\s^]+$/.test(clean)) return ""
    // Bare expressions without '=' must contain an arithmetic operator so numbers/epochs aren't shadowed
    if (!hasEq && !/[+\-*/%^]/.test(clean)) return ""
    try {
        var jsExpr = clean.replace(/\^/g, "**")
        var res = Function('"use strict"; return (' + jsExpr + ')')()
        if (typeof res === "number" && isFinite(res)) return String(res)
    } catch (e) {}
    return ""
}

function fuzzyScore(needle, haystack) {
    if (!needle) return 1
    if (!haystack) return -1
    var n = needle.toLowerCase()
    var h = haystack.toLowerCase()
    if (h.indexOf(n) === 0) return 1000 - h.length
    var idx = h.indexOf(n)
    if (idx !== -1) return 500 - idx * 2 - h.length * 0.1
    var hi = 0
    var gaps = 0
    var last = -1
    for (var ni = 0; ni < n.length; ni++) {
        var ch = n.charAt(ni)
        var found = h.indexOf(ch, hi)
        if (found === -1) return -1
        if (last !== -1) gaps += (found - last - 1)
        last = found
        hi = found + 1
    }
    return Math.max(1, 200 - gaps * 4 - h.length * 0.1)
}

function _b64UrlDecode(str) {
    var b64 = str.replace(/-/g, "+").replace(/_/g, "/")
    while (b64.length % 4 !== 0) b64 += "="
    var chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    var out = ""
    var bytes = []
    for (var i = 0; i < b64.length; i += 4) {
        var c1 = chars.indexOf(b64.charAt(i))
        var c2 = chars.indexOf(b64.charAt(i + 1))
        var c3 = chars.indexOf(b64.charAt(i + 2))
        var c4 = chars.indexOf(b64.charAt(i + 3))
        if (c1 < 0 || c2 < 0) break
        bytes.push((c1 << 2) | (c2 >> 4))
        if (c3 >= 0) bytes.push(((c2 & 15) << 4) | (c3 >> 2))
        if (c4 >= 0) bytes.push(((c3 & 3) << 6) | c4)
    }
    for (var j = 0; j < bytes.length; j++) {
        out += String.fromCharCode(bytes[j])
    }
    try {
        return decodeURIComponent(escape(out))
    } catch (e) {
        return out
    }
}

function _formatRelDelta(diffSec) {
    var abs = Math.abs(Math.round(diffSec))
    var d = Math.floor(abs / 86400)
    var h = Math.floor((abs % 86400) / 3600)
    var m = Math.floor((abs % 3600) / 60)
    var s = abs % 60
    var parts = []
    if (d > 0) parts.push(d + "d")
    if (h > 0) parts.push(h + "h")
    if (m > 0 && d === 0) parts.push(m + "m")
    if (parts.length === 0) parts.push(s + "s")
    return parts.join(" ")
}

function detectJwt(trimmed) {
    var m = trimmed.match(/^(eyJ[A-Za-z0-9_-]+)\.([A-Za-z0-9_-]+)(?:\.([A-Za-z0-9_-]*))?$/)
    if (!m) return null
    try {
        var hdr = JSON.parse(_b64UrlDecode(m[1]))
        var pay = JSON.parse(_b64UrlDecode(m[2]))
        var nowSec = Math.floor(Date.now() / 1000)
        var expiry = "No exp claim"
        var expired = false
        if (typeof pay.exp === "number") {
            var delta = pay.exp - nowSec
            expired = delta < 0
            expiry = expired ? ("Expired " + _formatRelDelta(delta) + " ago") : ("Expires in " + _formatRelDelta(delta))
        }
        var payloadPretty = JSON.stringify(pay, null, 2)
        return {
            type: "jwt",
            badge: "JWT",
            accent: expired ? "#f7768e" : "#bb9af7",
            title: (hdr.alg || "alg?") + (pay.sub ? (" · sub: " + pay.sub) : ""),
            subtitle: expiry + (pay.iss ? (" · iss: " + pay.iss) : ""),
            body: payloadPretty,
            copyText: payloadPretty
        }
    } catch (e) {
        return null
    }
}

function _toOklch(r8, g8, b8) {
    function lin(c) {
        c /= 255.0
        return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)
    }
    var r = lin(r8), g = lin(g8), b = lin(b8)
    var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
    var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
    var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
    var L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    var A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    var B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    var C = Math.sqrt(A * A + B * B)
    var H = (Math.atan2(B, A) * 180 / Math.PI + 360) % 360
    return "oklch(" + (L * 100).toFixed(1) + "% " + C.toFixed(3) + " " + H.toFixed(1) + ")"
}

function _toHsl(r8, g8, b8) {
    var r = r8 / 255, g = g8 / 255, b = b8 / 255
    var max = Math.max(r, g, b), min = Math.min(r, g, b)
    var h = 0, s = 0, l = (max + min) / 2
    if (max !== min) {
        var d = max - min
        s = l > 0.5 ? d / (2 - max - min) : d / (max + min)
        if (max === r) h = (g - b) / d + (g < b ? 6 : 0)
        else if (max === g) h = (b - r) / d + 2
        else h = (r - g) / d + 4
        h /= 6
    }
    return "hsl(" + Math.round(h * 360) + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)"
}

function detectColor(trimmed) {
    var r = -1, g = -1, b = -1
    var hm = trimmed.match(/^#([0-9a-fA-F]{6})([0-9a-fA-F]{2})?$/)
    if (hm) {
        r = parseInt(hm[1].slice(0, 2), 16)
        g = parseInt(hm[1].slice(2, 4), 16)
        b = parseInt(hm[1].slice(4, 6), 16)
    } else {
        var rm = trimmed.match(/^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/i)
        if (rm) {
            r = Math.min(255, parseInt(rm[1], 10))
            g = Math.min(255, parseInt(rm[2], 10))
            b = Math.min(255, parseInt(rm[3], 10))
        }
    }
    if (r < 0) return null
    function h2(n) { var s = n.toString(16); return s.length < 2 ? "0" + s : s }
    var hex = "#" + h2(r) + h2(g) + h2(b)
    var rgb = "rgb(" + r + ", " + g + ", " + b + ")"
    var hsl = _toHsl(r, g, b)
    var oklch = _toOklch(r, g, b)
    return {
        type: "color",
        badge: "COLOR",
        accent: hex,
        swatch: hex,
        title: hex.toUpperCase() + "  ·  " + rgb,
        subtitle: oklch + "  ·  " + hsl,
        body: "",
        copyText: hex
    }
}

function detectTimestamp(trimmed) {
    var ms = -1
    if (/^(1[4-9]\d{8}|20\d{8})$/.test(trimmed)) ms = parseInt(trimmed, 10) * 1000
    else if (/^(1[4-9]\d{11}|20\d{11})$/.test(trimmed)) ms = parseInt(trimmed, 10)
    if (ms < 0) return null
    var dt = new Date(ms)
    if (isNaN(dt.getTime())) return null
    var local = Qt.formatDateTime(dt, "yyyy-MM-dd HH:mm:ss")
    var utc = dt.toISOString()
    var diffSec = (ms - Date.now()) / 1000
    var rel = diffSec >= 0 ? ("in " + _formatRelDelta(diffSec)) : (_formatRelDelta(diffSec) + " ago")
    return {
        type: "timestamp",
        badge: "EPOCH",
        accent: "#33ccff",
        title: local + "  (" + rel + ")",
        subtitle: "UTC: " + utc,
        body: "",
        copyText: utc
    }
}

function _matchCronField(expr, val, minV, maxV) {
    var parts = expr.split(",")
    for (var i = 0; i < parts.length; i++) {
        var p = parts[i].trim()
        var step = 1
        var slash = p.indexOf("/")
        if (slash !== -1) {
            step = parseInt(p.slice(slash + 1), 10)
            if (!step || step < 1) return false
            p = p.slice(0, slash)
        }
        var lo = minV, hi = maxV
        if (p === "*") {
            // whole range
        } else if (p.indexOf("-") !== -1) {
            var rng = p.split("-")
            lo = parseInt(rng[0], 10)
            hi = parseInt(rng[1], 10)
        } else {
            var num = parseInt(p, 10)
            if (isNaN(num)) return false
            lo = num
            hi = slash !== -1 ? maxV : num
        }
        if (val >= lo && val <= hi && ((val - lo) % step === 0)) return true
    }
    return false
}

function detectCron(trimmed) {
    var m = trimmed.match(/^([*0-9,/-]+)\s+([*0-9,/-]+)\s+([*0-9,/-]+)\s+([*0-9,/-]+)\s+([*0-9,/-]+)$/)
    if (!m) return null
    // Require at least one cron metacharacter so random numbers aren't misread
    if (!/[*/,\-]/.test(trimmed)) return null
    var fMin = m[1], fHr = m[2], fDom = m[3], fMon = m[4], fDow = m[5]
    var cur = new Date()
    cur.setSeconds(0, 0)
    cur = new Date(cur.getTime() + 60000)
    var hits = []
    var limit = 60 * 24 * 35 // scan up to 35 days
    for (var step = 0; step < limit && hits.length < 3; step++) {
        if (_matchCronField(fMin, cur.getMinutes(), 0, 59)
            && _matchCronField(fHr, cur.getHours(), 0, 23)
            && _matchCronField(fDom, cur.getDate(), 1, 31)
            && _matchCronField(fMon, cur.getMonth() + 1, 1, 12)
            && _matchCronField(fDow, cur.getDay(), 0, 6)) {
            hits.push(Qt.formatDateTime(cur, "yyyy-MM-dd HH:mm (ddd)"))
        }
        cur = new Date(cur.getTime() + 60000)
    }
    if (hits.length === 0) return null
    return {
        type: "cron",
        badge: "CRON",
        accent: "#e5c07b",
        title: "Next: " + hits[0],
        subtitle: hits.slice(1).join("  ·  "),
        body: "",
        copyText: hits[0]
    }
}

function detectNumberBase(trimmed) {
    var val = -1
    if (/^0x[0-9a-fA-F]{1,12}$/.test(trimmed)) val = parseInt(trimmed.slice(2), 16)
    else if (/^0b[01]{1,48}$/.test(trimmed)) val = parseInt(trimmed.slice(2), 2)
    if (val < 0 || !isFinite(val)) return null
    return {
        type: "base",
        badge: "BASE",
        accent: "#00ff99",
        title: "dec: " + val + "  ·  hex: 0x" + val.toString(16).toUpperCase(),
        subtitle: "bin: 0b" + val.toString(2),
        body: "",
        copyText: String(val)
    }
}

function detectUuid(trimmed) {
    if (trimmed.toLowerCase() !== "uuid") return null
    var u = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, function(c) {
        var r = Math.floor(Math.random() * 16)
        var v = c === "x" ? r : ((r & 0x3) | 0x8)
        return v.toString(16)
    })
    return {
        type: "uuid",
        badge: "UUID",
        accent: "#00ff99",
        title: u,
        subtitle: "Random UUID v4 · Enter to copy",
        body: "",
        copyText: u
    }
}

function detect(trimmed) {
    if (!trimmed) return null
    return detectJwt(trimmed)
        || detectColor(trimmed)
        || detectTimestamp(trimmed)
        || detectCron(trimmed)
        || detectNumberBase(trimmed)
        || detectUuid(trimmed)
}
