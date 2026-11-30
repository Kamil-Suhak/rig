import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"

Scope {
    id: dockScope

    property bool open: false
    property bool animOpen: false
    property bool openedByEdge: false
    property string query: ""
    property int selectedIndex: 0
    property int agyTabIdx: 0 // 0 = agy, 1 = ask
    property string briefSource: "all" // "all" | "arch" | "deepmind" | "poe2"

    // Dynamic backend caches
    property var hiddenIds: ({})
    property var cbEntries: []
    property var agyData: ({ agy: [], ask: [] })
    property var wsEntries: []
    property var noteEntries: []
    property var wpData: ({ current: "", paused: false, wallpapers: [] })
    property var briefEntries: []
    property bool briefLoading: false
    property var mathStrokes: []
    property var mathCurStroke: []
    property bool mathSolving: false
    property string mathExpr: ""
    property string mathResult: ""
    property string mathSteps: ""
    property string mathError: ""
    property bool mathCopied: false
    property string askOutput: ""
    property string askQuestion: ""
    property bool askLoading: false
    property bool askCopied: false
    property bool calcCopied: false
    property string noteSavedMsg: ""

    signal openMath()
    signal openBriefing()
    signal openLock()
    signal openOverview()
    signal openBarPopover(string name)

    readonly property var bottomScreen: {
        var mons = Hyprland.monitors ? Hyprland.monitors.values : []
        var bestMon = null
        var maxBottom = -1
        for (var i = 0; i < mons.length; i++) {
            var m = mons[i]
            if (!m) continue
            var sc = m.scale && m.scale > 0 ? m.scale : 1.0
            var b = m.y + (m.height / sc)
            if (b > maxBottom) {
                maxBottom = b
                bestMon = m
            }
        }
        if (bestMon) {
            var matched = Quickshell.screens.find(s => s.name === bestMon.name)
            if (matched) return matched
        }
        return Quickshell.screens[0]
    }

    readonly property var slashCommands: [
        { cmd: "/vs",     desc: "VS Code profile tiles",       glyph: "󰨞", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/cb",     desc: "Clipboard history",           glyph: "󰅌", accent: Theme.mint,   needsArg: false, instant: false },
        { cmd: "/agy",    desc: "Antigravity / ask sessions",  glyph: "󰚩", accent: Theme.violet, needsArg: false, instant: false },
        { cmd: "/ask",    desc: "Ask Gemini AI inline",        glyph: "󰭹", accent: Theme.cyan,   needsArg: true,  instant: false },
        { cmd: "/win",    desc: "Switch or close open windows",glyph: "󰖲", accent: Theme.amber,  needsArg: false, instant: false },
        { cmd: "/n",      desc: "Quick-append to raw/inbox.md",glyph: "󰎜", accent: Theme.mint,   needsArg: true,  instant: false },
        { cmd: "/ws",     desc: "Open workset",                glyph: "󰉋", accent: Theme.amber,  needsArg: false, instant: false },
        { cmd: "/note",   desc: "Open raw Obsidian note",      glyph: "󰠮", accent: Theme.mint,   needsArg: false, instant: false },
        { cmd: "/wp",     desc: "Rotate or pick wallpaper",    glyph: "󰸉", accent: Theme.violet, needsArg: false, instant: false },
        { cmd: "/math",   desc: "Math doodle scratchpad",      glyph: "󰃬", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/brief",  desc: "News & RSS briefing",         glyph: "󰖟", accent: Theme.mint,   needsArg: false, instant: false },
        { cmd: "/overview", desc: "Workspace overview",        glyph: "󰖲", accent: Theme.amber,  needsArg: false, instant: true },
        { cmd: "/lock",   desc: "Lock screen",                 glyph: "󰌾", accent: Theme.coral,  needsArg: false, instant: true },
        { cmd: "/update", desc: "Update system (aur-safe)",    glyph: "󰚰", accent: Theme.mint,   needsArg: false, instant: true }
    ]

    readonly property var vsProfiles: [
        { label: "Python",  info: "Python",  glyph: "", accent: Theme.cyan },
        { label: "Typst",   info: "Typst",   glyph: "󰈙", accent: Theme.mint },
        { label: "Rust",    info: "Rust",    glyph: "", accent: Theme.amber },
        { label: "C++",     info: "C++",     glyph: "", accent: Theme.coral },
        { label: "Flutter", info: "Flutter", glyph: "", accent: Theme.cyan },
        { label: ".NET",    info: ".NET",    glyph: "󰪮", accent: Theme.violet },
        { label: "Web",     info: "Web",     glyph: "󰖟", accent: Theme.mint }
    ]

    // Parse query into { mode, filter }
    readonly property var parsedQuery: {
        var raw = query
        var trimmed = raw.trim()
        if (trimmed === "") return { mode: "idle", filter: "" }

        if (trimmed.indexOf("#") === 0) {
            return { mode: "apps", filter: trimmed.slice(1).trim().toLowerCase() }
        }

        if (trimmed.indexOf("!") === 0) {
            return { mode: "shell", filter: trimmed.slice(1).trim() }
        }

        if (trimmed.indexOf("/") === 0) {
            var sp = trimmed.indexOf(" ")
            var verb = (sp === -1 ? trimmed : trimmed.slice(0, sp)).toLowerCase()
            var arg = sp === -1 ? "" : trimmed.slice(sp + 1).trim()
            if (verb === "/vs" || verb === "/code") return { mode: "vs", filter: arg.toLowerCase() }
            if (verb === "/cb" || verb === "/clip") return { mode: "cb", filter: arg.toLowerCase() }
            if (verb === "/agy") return { mode: "agy", filter: arg.toLowerCase() }
            if (verb === "/ask") return { mode: "ask", filter: arg }
            if (verb === "/win" || verb === "/w") return { mode: "win", filter: arg.toLowerCase() }
            if (verb === "/n") return { mode: "quicknote", filter: arg }
            if (verb === "/ws") return { mode: "ws", filter: arg.toLowerCase() }
            if (verb === "/note" || verb === "/notes") return { mode: "note", filter: arg.toLowerCase() }
            if (verb === "/wp" || verb === "/wall" || verb === "/wallpaper") return { mode: "wp", filter: arg.toLowerCase() }
            if (verb === "/math") return { mode: "math", filter: arg }
            if (verb === "/brief" || verb === "/news") return { mode: "brief", filter: arg.toLowerCase() }
            return { mode: "commands", filter: trimmed.toLowerCase() }
        }

        var calc = evalCalc(trimmed)
        if (calc !== "") return { mode: "calc", filter: calc }
        return { mode: "search", filter: trimmed.toLowerCase() }
    }

    readonly property string activeMode: parsedQuery.mode
    readonly property string activeFilter: parsedQuery.filter

    onActiveModeChanged: {
        selectedIndex = 0
        if (activeMode === "cb") cbProc.running = true
        else if (activeMode === "agy") agyProc.running = true
        else if (activeMode === "ws") wsProc.running = true
        else if (activeMode === "note") noteProc.running = true
        else if (activeMode === "wp") wpProc.running = true
        else if (activeMode === "brief" && briefEntries.length === 0 && !briefLoading) {
            briefLoading = true
            briefProc.command = ["python3", "/home/kamils/code/projects/rig/configs/bin/briefing-fetch"]
            briefProc.running = true
        }
    }

    onOpenChanged: {
        animOpen = open
    }

    function openDock(prefill, fromEdge) {
        leaveCloseTimer.stop()
        openedByEdge = !!fromEdge
        noteSavedMsg = ""
        query = prefill || ""
        selectedIndex = 0
        open = true
        focusTimer.restart()
    }

    function cancelRunningProc() {
        if (askProc.running) {
            askProc.signal(9)
            askProc.running = false
        }
        askLoading = false
    }

    function closeDock() {
        leaveCloseTimer.stop()
        cancelRunningProc()
        openedByEdge = false
        open = false
    }

    Timer {
        id: leaveCloseTimer
        interval: 160
        onTriggered: {
            if (dockScope.open && dockScope.openedByEdge && dockScope.query.trim() === "" && !dockScope.askLoading) {
                dockScope.closeDock()
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 20
        onTriggered: dockInput.forceActiveFocus()
    }

    Timer {
        id: copiedResetTimer
        interval: 1400
        onTriggered: {
            dockScope.askCopied = false
            dockScope.calcCopied = false
            dockScope.mathCopied = false
        }
    }

    IpcHandler {
        target: "dock"
        function toggle(): void {
            if (dockScope.open) dockScope.closeDock()
            else dockScope.openDock("", false)
        }
        function openCmd(prefill: string): void {
            dockScope.openDock(prefill || "", false)
        }
    }

    function isHiddenApp(app) {
        if (!app || app.noDisplay) return true
        var id = String(app.id || "").toLowerCase()
        var name = String(app.name || "").toLowerCase()
        if (hiddenIds[id] || hiddenIds[id + ".desktop"]) return true
        var blocked = ["btop", "micro", "firewall-config", "avahi-discover", "bssh", "bvnc", "cmake-gui", "nm-connection-editor", "vim"]
        for (var i = 0; i < blocked.length; i++) {
            var b = blocked[i]
            if (id === b || id === (b + ".desktop") || name === b) return true
        }
        return false
    }

    Process {
        id: hiddenAppsProc
        command: ["/bin/sh", "-c", "grep -rl '^Hidden=true' ~/.local/share/applications/*.desktop 2>/dev/null || true"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var map = {}
                var lines = this.text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].trim()
                    if (!p) continue
                    var fname = p.split("/").pop().toLowerCase()
                    map[fname] = true
                    map[fname.replace(/\.desktop$/, "")] = true
                }
                dockScope.hiddenIds = map
            }
        }
    }

    function evalCalc(expr) {
        var clean = expr.replace(/^=\s*/, "").trim()
        if (!clean || !/^[0-9+\-*/().%\s^]+$/.test(clean)) return ""
        try {
            var jsExpr = clean.replace(/\^/g, "**")
            var res = Function('"use strict"; return (' + jsExpr + ')')()
            if (typeof res === "number" && isFinite(res)) return String(res)
        } catch (e) {}
        return ""
    }

    function spawnCmd(args) {
        var jsonArgs = JSON.stringify(args)
        Qt.createQmlObject(
            'import Quickshell.Io; Process { command: ' + jsonArgs + '; running: true }',
            dockScope,
            "dockSpawn"
        )
    }

    // Data fetchers
    Process {
        id: cbProc
        command: ["/bin/sh", "-c", "cat ~/.config/clipse/clipboard_history.json 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text)
                    dockScope.cbEntries = (data.clipboardHistory || []).slice(0, 60)
                } catch (e) {
                    dockScope.cbEntries = []
                }
            }
        }
    }

    Process {
        id: agyProc
        command: ["python3", "/home/kamils/code/projects/rig/configs/bin/agy-picker", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dockScope.agyData = JSON.parse(this.text)
                } catch (e) {
                    dockScope.agyData = { agy: [], ask: [] }
                }
            }
        }
    }

    Process {
        id: wsProc
        command: ["python3", "/home/kamils/code/projects/rig/configs/bin/workset-picker", "--list"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var lines = this.text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    if (!lines[i]) continue
                    var parts = lines[i].split("\t")
                    out.push({ name: parts[0] || "", label: parts[1] || parts[0] || "" })
                }
                dockScope.wsEntries = out
            }
        }
    }

    Process {
        id: noteProc
        command: ["/bin/sh", "-c", "ls -t ~/notes/raw/*.md 2>/dev/null | head -n 40"]
        stdout: StdioCollector {
            onStreamFinished: {
                var out = []
                var lines = this.text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var p = lines[i].trim()
                    if (!p) continue
                    var base = p.split("/").pop().replace(/\.md$/, "")
                    out.push({ name: base, path: p })
                }
                dockScope.noteEntries = out
            }
        }
    }

    Process {
        id: wpProc
        command: ["python3", "/home/kamils/code/projects/rig/configs/bin/wallpaper-rotate", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dockScope.wpData = JSON.parse(this.text)
                } catch (e) {
                    dockScope.wpData = { current: "", paused: false, wallpapers: [] }
                }
            }
        }
    }

    Process {
        id: briefProc
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.briefLoading = false
                try {
                    var parsed = JSON.parse(this.text)
                    dockScope.briefEntries = parsed.items || []
                } catch (e) {}
            }
        }
    }

    Process {
        id: mathSolveProc
        command: ["math-solve", "/tmp/qs-dock-doodle.png"]
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.mathSolving = false
                try {
                    var data = JSON.parse(this.text)
                    dockScope.mathExpr = data.expression || ""
                    dockScope.mathResult = data.result || ""
                    dockScope.mathSteps = data.steps || ""
                    dockScope.mathError = data.error || ""
                } catch (e) {
                    dockScope.mathError = "Invalid solver response"
                }
            }
        }
    }

    Process {
        id: askProc
        property int lastExitCode: 0
        onExited: (code, status) => {
            lastExitCode = code
        }
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.askLoading = false
                var cleaned = (this.text || "").replace(/\x1b\[[0-9;]*[A-Za-z]/g, "").trim()
                if (askProc.lastExitCode === 124) {
                    cleaned = (cleaned ? cleaned + "\n\n" : "") + "[Timed out after 12s — use !!cmd to run interactively in Ghostty]"
                }
                dockScope.askOutput = cleaned || "(No output)"
            }
        }
    }

    // Filtered items for current activeMode
    readonly property var items: {
        var f = activeFilter
        var out = []
        var i = 0

        if (activeMode === "vs") {
            for (i = 0; i < vsProfiles.length; i++) {
                var vp = vsProfiles[i]
                if (!f || vp.label.toLowerCase().indexOf(f) !== -1) out.push(vp)
            }
            return out
        }

        if (activeMode === "cb") {
            for (i = 0; i < cbEntries.length; i++) {
                var ce = cbEntries[i]
                var val = String(ce.value || "")
                if (!f || val.toLowerCase().indexOf(f) !== -1) {
                    var fp = String(ce.filePath || "")
                    var isImg = fp !== "" && fp !== "null"
                    out.push({
                        label: isImg ? ("[Image] " + val) : val.replace(/\s+/g, " ").trim(),
                        sublabel: String(ce.recorded || "").slice(11, 16),
                        thumb: isImg ? ("file://" + fp) : "",
                        glyph: isImg ? "" : "󰅌",
                        accent: Theme.mint,
                        rawItem: ce
                    })
                }
            }
            return out
        }

        if (activeMode === "agy") {
            var arr = agyTabIdx === 1 ? (agyData.ask || []) : (agyData.agy || [])
            for (i = 0; i < arr.length; i++) {
                var ag = arr[i]
                var lbl = ag.label || ""
                if (!f || lbl.toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: lbl,
                        sublabel: ag.sublabel || "",
                        glyph: ag.id === "__new__" ? "󰐕" : "󰚩",
                        accent: agyTabIdx === 1 ? Theme.cyan : Theme.violet,
                        agyItem: ag
                    })
                }
            }
            return out
        }

        if (activeMode === "ws") {
            for (i = 0; i < wsEntries.length; i++) {
                var ws = wsEntries[i]
                if (!f || ws.label.toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: ws.label,
                        sublabel: "Enter: open · Alt+G: GH",
                        glyph: "󰉋",
                        accent: Theme.amber,
                        wsName: ws.name
                    })
                }
            }
            return out
        }

        if (activeMode === "note") {
            for (i = 0; i < noteEntries.length; i++) {
                var nt = noteEntries[i]
                if (!f || nt.name.toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: nt.name,
                        sublabel: "raw note",
                        glyph: "󰠮",
                        accent: Theme.mint,
                        noteName: nt.name
                    })
                }
            }
            return out
        }

        if (activeMode === "wp") {
            out.push({ label: "Next Wallpaper", sublabel: "Rotate now", glyph: "󰒭", accent: Theme.cyan, wpAction: "next" })
            out.push({
                label: wpData.paused ? "Resume Auto-Rotation" : "Pause Auto-Rotation",
                sublabel: wpData.paused ? "Paused (20m)" : "Active (20m)",
                glyph: wpData.paused ? "󰐊" : "󰏤",
                accent: Theme.amber,
                wpAction: "toggle"
            })
            var wps = wpData.wallpapers || []
            for (i = 0; i < wps.length; i++) {
                var w = wps[i]
                if (!f || w.name.toLowerCase().indexOf(f) !== -1) {
                    var isCur = wpData.current === w.path
                    out.push({
                        label: w.name,
                        sublabel: isCur ? "Active" : "",
                        thumb: "file://" + w.path,
                        glyph: "",
                        accent: isCur ? Theme.mint : Theme.textMuted,
                        wpAction: "set",
                        wpPath: w.path
                    })
                }
            }
            return out
        }

        if (activeMode === "win") {
            var wins = Hyprland.toplevels ? Hyprland.toplevels.values : []
            for (i = 0; i < wins.length; i++) {
                var w = wins[i]
                if (!w || !w.title) continue
                var wsId = w.workspace ? String(w.workspace.id) : "?"
                if (!f || w.title.toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: w.title,
                        sublabel: "ws " + wsId,
                        glyph: "󰖲",
                        accent: Theme.amber,
                        toplevel: w
                    })
                }
            }
            return out
        }

        if (activeMode === "brief") {
            for (i = 0; i < briefEntries.length; i++) {
                var bi = briefEntries[i]
                if (briefSource !== "all" && bi.sourceId !== briefSource) continue
                var hay = ((bi.title || "") + " " + (bi.source || "")).toLowerCase()
                if (!f || hay.indexOf(f) !== -1) {
                    out.push({
                        label: bi.title || "",
                        sublabel: (bi.source || bi.sourceId || "") + (bi.date ? (" · " + bi.date) : ""),
                        glyph: "󰖟",
                        accent: bi.sourceId === "arch" ? Theme.cyan : (bi.sourceId === "deepmind" ? Theme.mint : Theme.amber),
                        briefUrl: bi.url || ""
                    })
                }
            }
            return out
        }

        if (activeMode === "apps") {
            var apps = DesktopEntries.applications ? DesktopEntries.applications.values : []
            for (i = 0; i < apps.length; i++) {
                var a = apps[i]
                if (isHiddenApp(a)) continue
                var text = ((a.name || "") + " " + (a.genericName || "") + " " + (a.keywords || "")).toLowerCase()
                if (!f || text.indexOf(f) !== -1) {
                    out.push({
                        label: a.name,
                        sublabel: a.genericName || "",
                        icon: a.icon || "",
                        glyph: "",
                        accent: Theme.cyan,
                        appEntry: a
                    })
                }
            }
            out.sort(function(x, y) { return x.label.localeCompare(y.label) })
            return out.slice(0, 30)
        }

        if (activeMode === "calc") {
            return [{
                label: "= " + f,
                sublabel: calcCopied ? "Copied!" : "Enter to copy",
                glyph: "󰃬",
                accent: Theme.mint,
                calcValue: f
            }]
        }

        if (activeMode === "commands") {
            for (i = 0; i < slashCommands.length; i++) {
                var sc = slashCommands[i]
                if (f === "/" || (sc.cmd + " " + sc.desc).toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: sc.cmd,
                        sublabel: sc.desc,
                        glyph: sc.glyph,
                        accent: sc.accent,
                        cmdObj: sc
                    })
                }
            }
            return out
        }

        if (activeMode === "search") {
            for (i = 0; i < slashCommands.length; i++) {
                var sc2 = slashCommands[i]
                if ((sc2.cmd + " " + sc2.desc).toLowerCase().indexOf(f) !== -1) {
                    out.push({
                        label: sc2.cmd,
                        sublabel: sc2.desc,
                        glyph: sc2.glyph,
                        accent: sc2.accent,
                        cmdObj: sc2
                    })
                }
            }
            var apps2 = DesktopEntries.applications ? DesktopEntries.applications.values : []
            var appHits = []
            for (i = 0; i < apps2.length; i++) {
                var a2 = apps2[i]
                if (isHiddenApp(a2)) continue
                var text2 = ((a2.name || "") + " " + (a2.genericName || "") + " " + (a2.keywords || "")).toLowerCase()
                if (text2.indexOf(f) !== -1) {
                    appHits.push({
                        label: a2.name,
                        sublabel: a2.genericName || "App",
                        icon: a2.icon || "",
                        glyph: "",
                        accent: Theme.cyan,
                        appEntry: a2
                    })
                }
            }
            appHits.sort(function(x, y) { return x.label.localeCompare(y.label) })
            return out.concat(appHits.slice(0, 12))
        }

        return []
    }

    readonly property int tileColumns: 4

    readonly property int panelWidth: {
        if (activeMode === "vs") return 540
        if (activeMode === "ask" || activeMode === "shell" || activeMode === "math" || activeMode === "brief") return 640
        if (activeMode === "agy" || activeMode === "cb" || activeMode === "ws" || activeMode === "win") return 640
        return 560
    }

    readonly property int panelHeight: {
        if (activeMode === "idle") return 0
        if (activeMode === "math") return 420
        if (activeMode === "ask" || activeMode === "shell") {
            if (askLoading || askOutput !== "") return 320
            return 84
        }
        if (activeMode === "quicknote") return 84
        if (activeMode === "vs") {
            var rows = Math.ceil(Math.max(1, items.length) / tileColumns)
            return Math.min(340, 20 + rows * 102)
        }
        if (items.length === 0) return 58
        var headerH = ((activeMode === "agy" || activeMode === "brief") ? 36 : 0) + 18
        var rowH = (activeMode === "cb" || activeMode === "wp") ? 46 : 38
        return Math.min(380, headerH + items.length * rowH)
    }

    function mathUndo() {
        if (mathStrokes.length === 0) return
        mathStrokes = mathStrokes.slice(0, mathStrokes.length - 1)
        dockDoodleCanvas.requestPaint()
    }

    function mathClear() {
        mathStrokes = []
        mathCurStroke = []
        mathExpr = ""
        mathResult = ""
        mathSteps = ""
        mathError = ""
        dockDoodleCanvas.requestPaint()
    }

    function mathSolveDoodle() {
        if (mathStrokes.length === 0 || mathSolving) return
        mathSolving = true
        mathError = ""
        dockDoodleCanvas.grabToImage(function(res) {
            if (res && res.saveToFile("/tmp/qs-dock-doodle.png")) {
                mathSolveProc.running = true
            } else {
                dockScope.mathSolving = false
                dockScope.mathError = "Failed to capture canvas"
            }
        })
    }

    function runAsk() {
        var q = activeFilter.trim()
        if (!q || askLoading) return
        askQuestion = q
        askOutput = ""
        askLoading = true
        askProc.command = ["python3", "/home/kamils/code/projects/rig/configs/bin/ask-helper", "run", "--engine", "agy", "--", q]
        askProc.running = true
    }

    function runShellCmd() {
        var cmd = activeFilter.trim()
        if (!cmd || askLoading) return
        if (cmd.indexOf("!") === 0) {
            var interactiveCmd = cmd.slice(1).trim()
            if (!interactiveCmd) return
            closeDock()
            spawnCmd(["ghostty", "-e", "/bin/sh", "-c", interactiveCmd + "; printf '\\n[Press Enter to close] '; read -r _"])
            return
        }
        askQuestion = "$ " + cmd
        askOutput = ""
        askLoading = true
        askProc.lastExitCode = 0
        askProc.command = ["timeout", "-k", "2", "12", "/bin/sh", "-c", "exec </dev/null; GIT_TERMINAL_PROMPT=0 " + cmd + " 2>&1"]
        askProc.running = true
    }

    function saveQuickNote() {
        var txt = activeFilter.trim()
        if (!txt) return
        var now = new Date()
        var stamp = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm")
        var line = "- **" + stamp + "** — " + txt
        spawnCmd(["/bin/sh", "-c", "mkdir -p ~/notes/raw && printf '%s\\n' " + JSON.stringify(line) + " >> ~/notes/raw/inbox.md"])
        noteSavedMsg = "Saved to ~/notes/raw/inbox.md"
        query = ""
    }

    function runInstantSlash(cmdStr) {
        if (cmdStr === "/math") { closeDock(); openMath() }
        else if (cmdStr === "/brief") { closeDock(); openBriefing() }
        else if (cmdStr === "/overview") { closeDock(); openOverview() }
        else if (cmdStr === "/lock") { closeDock(); openLock() }
        else if (cmdStr === "/update") {
            closeDock()
            spawnCmd(["ghostty", "-e", "/bin/sh", "-c", "~/.local/bin/aur-safe"])
        }
    }

    function activateItem(actionName) {
        if (activeMode === "ask") {
            runAsk()
            return
        }
        if (activeMode === "shell") {
            runShellCmd()
            return
        }
        if (activeMode === "quicknote") {
            saveQuickNote()
            return
        }
        if (activeMode === "math") {
            var typedVal = evalCalc(activeFilter)
            if (typedVal !== "") {
                spawnCmd(["wl-copy", typedVal])
                mathCopied = true
                copiedResetTimer.restart()
            } else if (mathStrokes.length > 0) {
                mathSolveDoodle()
            }
            return
        }
        if (items.length === 0) return
        var idx = Math.max(0, Math.min(items.length - 1, selectedIndex))
        var it = items[idx]

        if (activeMode === "brief" && it.briefUrl) {
            closeDock()
            spawnCmd(["xdg-open", it.briefUrl])
            return
        }

        if (activeMode === "win" && it.toplevel) {
            var addr = String(it.toplevel.address || "")
            if (addr && addr.indexOf("0x") !== 0) addr = "0x" + addr
            if (actionName === "delete") {
                if (addr) Hyprland.dispatch("closewindow address:" + addr)
                return
            }
            closeDock()
            if (addr) Hyprland.dispatch("focuswindow address:" + addr)
            else if (it.toplevel.wayland) it.toplevel.wayland.activate()
            return
        }

        if (activeMode === "vs" && it.info) {
            closeDock()
            spawnCmd(["code", "--profile", it.info])
            return
        }

        if (activeMode === "cb" && it.rawItem) {
            var fp = String(it.rawItem.filePath || "")
            if (fp !== "" && fp !== "null") {
                spawnCmd(["/bin/sh", "-c", "wl-copy < " + JSON.stringify(fp)])
            } else {
                spawnCmd(["wl-copy", String(it.rawItem.value || "")])
            }
            closeDock()
            return
        }

        if (activeMode === "agy" && it.agyItem) {
            var ag = it.agyItem
            if (actionName === "delete" && ag.id !== "__new__") {
                var delCmd = ag.source === "ask"
                    ? ["env", "HOME=/home/kamils/.local/share/ask-home", "agy", "conversations", "clean", "--yes", ag.id]
                    : ["agy", "conversations", "clean", "--yes", ag.id]
                spawnCmd(delCmd)
                agyReloadTimer.restart()
                return
            }
            var agyTail = ag.id === "__new__" ? ["agy"] : ["agy", "--conversation", ag.id]
            var launchCmd = ag.source === "ask"
                ? ["ghostty", "--working-directory=" + ag.cwd, "-e", "env", "HOME=/home/kamils/.local/share/ask-home"].concat(agyTail)
                : ["ghostty", "--working-directory=" + ag.cwd, "-e"].concat(agyTail)
            closeDock()
            spawnCmd(launchCmd)
            return
        }

        if (activeMode === "ws" && it.wsName) {
            var subcmd = actionName === "gh" ? "gh" : "open"
            closeDock()
            spawnCmd(["python3", "/home/kamils/code/projects/rig/configs/bin/workset", subcmd, it.wsName])
            return
        }

        if (activeMode === "note" && it.noteName) {
            closeDock()
            spawnCmd(["xdg-open", "obsidian://open?vault=notes&file=raw%2F" + encodeURIComponent(it.noteName)])
            return
        }

        if (activeMode === "wp") {
            if (it.wpAction === "next") spawnCmd(["python3", "/home/kamils/code/projects/rig/configs/bin/wallpaper-rotate", "next"])
            else if (it.wpAction === "toggle") spawnCmd(["python3", "/home/kamils/code/projects/rig/configs/bin/wallpaper-rotate", "toggle"])
            else if (it.wpAction === "set" && it.wpPath) spawnCmd(["python3", "/home/kamils/code/projects/rig/configs/bin/wallpaper-rotate", "set", it.wpPath])
            wpReloadTimer.restart()
            return
        }

        if (it.appEntry) {
            it.appEntry.execute()
            closeDock()
            return
        }

        if (it.calcValue) {
            spawnCmd(["wl-copy", it.calcValue])
            calcCopied = true
            copiedResetTimer.restart()
            return
        }

        if (it.cmdObj) {
            if (it.cmdObj.instant) {
                runInstantSlash(it.cmdObj.cmd)
            } else {
                query = it.cmdObj.cmd + (it.cmdObj.needsArg ? " " : "")
                selectedIndex = 0
                dockInput.forceActiveFocus()
            }
        }
    }

    Timer {
        id: agyReloadTimer
        interval: 250
        onTriggered: agyProc.running = true
    }

    Timer {
        id: wpRotateTimer
        interval: 20 * 60 * 1000
        running: true
        repeat: true
        onTriggered: dockScope.spawnCmd(["python3", "/home/kamils/code/projects/rig/configs/bin/wallpaper-rotate", "tick"])
    }

    Timer {
        id: wpReloadTimer
        interval: 150
        onTriggered: wpProc.running = true
    }

    // Bottom edge trigger strip on bottom-most monitor
    PanelWindow {
        id: edgeTrigger
        screen: dockScope.bottomScreen
        visible: !dockScope.open
        anchors { bottom: true; left: true; right: true }
        margins { left: 80; right: 80 }
        implicitHeight: 4
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        color: "transparent"

        Timer {
            id: triggerDwell
            interval: 55
            onTriggered: dockScope.openDock("", true)
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onEntered: triggerDwell.start()
            onExited: triggerDwell.stop()
        }
    }

    // Floating command dock window
    PanelWindow {
        id: dockWin
        screen: dockScope.bottomScreen
        visible: dockScope.open

        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        aboveWindows: true
        focusable: true
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            onClicked: dockScope.closeDock()
        }

        Item {
            id: dockAnchor
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: dockScope.animOpen ? 16 : -28
            opacity: dockScope.animOpen ? 1.0 : 0.0
            width: Math.max(commandBar.width, resultCard.width)
            height: commandBar.height + (resultCard.visible ? (resultCard.height + 10) : 0)

            Behavior on anchors.bottomMargin { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            // Invisible rectangle around dock: auto-hide if opened by edge and input is empty when mouse exits
            Item {
                id: hoverZone
                anchors.fill: parent
                anchors.margins: -36

                HoverHandler {
                    id: dockHover
                    onHoveredChanged: {
                        if (hovered) {
                            leaveCloseTimer.stop()
                        } else if (dockScope.openedByEdge && dockScope.query.trim() === "" && !dockScope.askLoading) {
                            leaveCloseTimer.restart()
                        }
                    }
                }
            }

            // Popup panel directly above the command box
            GlassSurface {
                id: resultCard
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: commandBar.top
                anchors.bottomMargin: 10
                width: dockScope.panelWidth
                height: dockScope.panelHeight
                visible: dockScope.panelHeight > 0
                clip: true
                auroraBorder: true
                radius: Theme.radiusIsland

                Behavior on width { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }
                Behavior on height { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: (mouse) => { mouse.accepted = true }
                }

                // 1. Tiled VS Code profile view (/vs)
                GridView {
                    id: vsGrid
                    visible: dockScope.activeMode === "vs"
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true
                    cellWidth: Math.floor(width / dockScope.tileColumns)
                    cellHeight: 98
                    model: dockScope.activeMode === "vs" ? dockScope.items : []
                    currentIndex: dockScope.selectedIndex

                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isSel: index === dockScope.selectedIndex
                        width: vsGrid.cellWidth
                        height: vsGrid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: Theme.radiusPill
                            color: isSel ? Theme.bgHover : (vsMouse.containsMouse ? Theme.bgElevated : Theme.bgPill)
                            border.width: 1
                            border.color: isSel ? (modelData.accent || Theme.cyan) : Theme.borderSubtle

                            ColumnLayout {
                                anchors.centerIn: parent
                                width: parent.width - 12
                                spacing: 6

                                Text {
                                    text: modelData.glyph || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 28
                                    color: modelData.accent || Theme.cyan
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Text {
                                    text: modelData.label || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeBar
                                    font.bold: isSel
                                    color: isSel ? Theme.textPrimary : Theme.textMuted
                                    Layout.alignment: Qt.AlignHCenter
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: vsMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: dockScope.selectedIndex = index
                                onClicked: {
                                    dockScope.selectedIndex = index
                                    dockScope.activateItem("select")
                                }
                            }
                        }
                    }
                }

                // 2. Inline Ask / Shell / QuickNote view (/ask, !cmd, /n)
                ColumnLayout {
                    visible: dockScope.activeMode === "ask" || dockScope.activeMode === "shell" || dockScope.activeMode === "quicknote"
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: dockScope.activeMode === "shell" ? "󰆍" : (dockScope.activeMode === "quicknote" ? "󰎜" : "󰚩")
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            color: dockScope.activeMode === "shell" ? Theme.amber : (dockScope.activeMode === "quicknote" ? Theme.mint : Theme.cyan)
                        }
                        Text {
                            text: {
                                if (dockScope.activeMode === "quicknote") return "Quick Note → ~/notes/raw/inbox.md"
                                if (dockScope.askLoading) return (dockScope.activeMode === "shell" ? "Running: " : "Asking Gemini: ") + dockScope.askQuestion
                                if (dockScope.askOutput !== "") return dockScope.askQuestion
                                return dockScope.activeMode === "shell" ? "Run shell command inline" : "Ask Gemini inline"
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            visible: dockScope.askLoading && dockScope.activeMode !== "quicknote"
                            implicitWidth: stopAskLbl.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: stopAskMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            border.width: 1
                            border.color: Theme.coral

                            Text {
                                id: stopAskLbl
                                anchors.centerIn: parent
                                text: "Stop"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.coral
                            }
                            MouseArea {
                                id: stopAskMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dockScope.cancelRunningProc()
                                    dockScope.askOutput = "[Stopped]"
                                }
                            }
                        }
                        Rectangle {
                            visible: dockScope.askOutput !== "" && !dockScope.askLoading && dockScope.activeMode !== "quicknote"
                            implicitWidth: copyAskLbl.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: copyAskMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            border.width: 1
                            border.color: Theme.mint

                            Text {
                                id: copyAskLbl
                                anchors.centerIn: parent
                                text: dockScope.askCopied ? "Copied!" : "Copy"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.mint
                            }
                            MouseArea {
                                id: copyAskMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    dockScope.spawnCmd(["wl-copy", dockScope.askOutput])
                                    dockScope.askCopied = true
                                    copiedResetTimer.restart()
                                }
                            }
                        }
                    }

                    Text {
                        visible: dockScope.activeMode === "quicknote" || (!dockScope.askLoading && dockScope.askOutput === "")
                        text: {
                            if (dockScope.activeMode === "quicknote") {
                                return dockScope.activeFilter.trim() === ""
                                    ? "Type note text after /n and press Enter to save"
                                    : "Enter to append: " + dockScope.activeFilter
                            }
                            if (dockScope.activeMode === "shell") {
                                return dockScope.activeFilter.trim() === ""
                                    ? "Type a shell command after ! and press Enter"
                                    : "Press Enter to run: " + dockScope.activeFilter
                            }
                            return dockScope.activeFilter.trim() === ""
                                ? "Type your question after /ask and press Enter"
                                : "Press Enter to ask: " + dockScope.activeFilter
                        }
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Flickable {
                        visible: dockScope.activeMode !== "quicknote" && (dockScope.askLoading || dockScope.askOutput !== "")
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentHeight: askBodyText.implicitHeight
                        clip: true

                        Text {
                            id: askBodyText
                            width: parent.width
                            wrapMode: Text.Wrap
                            text: dockScope.askLoading ? "Thinking..." : dockScope.askOutput
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            color: dockScope.askLoading ? Theme.cyan : Theme.textPrimary
                        }
                    }
                }

                // 3. Inline Math Doodle Scratchpad (/math)
                ColumnLayout {
                    visible: dockScope.activeMode === "math"
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 10

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Text {
                            text: "󰃬"
                            font.family: Theme.fontFamily
                            font.pixelSize: 16
                            color: Theme.cyan
                        }
                        Text {
                            readonly property string typedRes: dockScope.evalCalc(dockScope.activeFilter)
                            text: typedRes !== "" ? ("= " + typedRes) : "Math Scratchpad"
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            font.bold: true
                            color: typedRes !== "" ? Theme.mint : Theme.textPrimary
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: dockUndoLbl.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: dockUndoMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            opacity: dockScope.mathStrokes.length > 0 ? 1.0 : 0.45
                            Text {
                                id: dockUndoLbl
                                anchors.centerIn: parent
                                text: "Undo"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textPrimary
                            }
                            MouseArea {
                                id: dockUndoMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dockScope.mathUndo()
                            }
                        }
                        Rectangle {
                            implicitWidth: dockClrLbl.implicitWidth + 14
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: dockClrMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            Text {
                                id: dockClrLbl
                                anchors.centerIn: parent
                                text: "Clear"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                            }
                            MouseArea {
                                id: dockClrMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dockScope.mathClear()
                            }
                        }
                        Rectangle {
                            implicitWidth: dockSlvLbl.implicitWidth + 16
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: (dockScope.mathStrokes.length > 0 && !dockScope.mathSolving)
                                ? (dockSlvMouse.containsMouse ? Theme.mint : Theme.cyan)
                                : Theme.bgElevated
                            Text {
                                id: dockSlvLbl
                                anchors.centerIn: parent
                                text: dockScope.mathSolving ? "Solving..." : "Solve"
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                color: (dockScope.mathStrokes.length > 0 && !dockScope.mathSolving) ? "#0e141b" : Theme.textMuted
                            }
                            MouseArea {
                                id: dockSlvMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: dockScope.mathSolveDoodle()
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radiusPill
                        color: "#0e141b"
                        border.width: 1
                        border.color: Theme.borderSubtle
                        clip: true

                        Canvas {
                            id: dockDoodleCanvas
                            anchors.fill: parent
                            renderStrategy: Canvas.Cooperative

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.fillStyle = "#0e141b"
                                ctx.fillRect(0, 0, width, height)
                                ctx.fillStyle = "rgba(216, 226, 236, 0.08)"
                                for (var gx = 24; gx < width; gx += 24) {
                                    for (var gy = 24; gy < height; gy += 24) {
                                        ctx.fillRect(gx, gy, 1.5, 1.5)
                                    }
                                }
                                ctx.strokeStyle = "#d8e2ec"
                                ctx.lineWidth = 3.0
                                ctx.lineCap = "round"
                                ctx.lineJoin = "round"
                                function drawP(pts) {
                                    if (!pts || pts.length === 0) return
                                    ctx.beginPath()
                                    ctx.moveTo(pts[0].x, pts[0].y)
                                    if (pts.length === 1) ctx.lineTo(pts[0].x + 0.1, pts[0].y + 0.1)
                                    else for (var k = 1; k < pts.length; k++) ctx.lineTo(pts[k].x, pts[k].y)
                                    ctx.stroke()
                                }
                                for (var s = 0; s < dockScope.mathStrokes.length; s++) drawP(dockScope.mathStrokes[s])
                                drawP(dockScope.mathCurStroke)
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: dockScope.mathStrokes.length === 0 && dockScope.mathCurStroke.length === 0
                            text: "Draw math here (or type after /math) · Ctrl+Z undo · Enter solve"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                            opacity: 0.7
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: Qt.CrossCursor
                            onPressed: (mouse) => {
                                dockScope.mathCurStroke = [{ x: mouse.x, y: mouse.y }]
                                dockDoodleCanvas.requestPaint()
                            }
                            onPositionChanged: (mouse) => {
                                if (!pressed) return
                                var next = dockScope.mathCurStroke.slice()
                                next.push({ x: mouse.x, y: mouse.y })
                                dockScope.mathCurStroke = next
                                dockDoodleCanvas.requestPaint()
                            }
                            onReleased: {
                                if (dockScope.mathCurStroke.length > 0) {
                                    var all = dockScope.mathStrokes.slice()
                                    all.push(dockScope.mathCurStroke)
                                    dockScope.mathStrokes = all
                                    dockScope.mathCurStroke = []
                                    dockDoodleCanvas.requestPaint()
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 54
                        radius: Theme.radiusPill
                        color: Theme.bgElevated
                        border.width: (dockScope.mathError !== "" || dockScope.mathResult !== "") ? 1 : 0
                        border.color: dockScope.mathError !== "" ? Theme.coral : Theme.cyan

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: dockScope.mathError !== "" ? Theme.coral : (dockScope.mathResult !== "" ? Theme.textPrimary : Theme.textMuted)
                                    text: {
                                        if (dockScope.mathSolving) return "Reading doodle with Gemini Vision..."
                                        if (dockScope.mathError !== "") return dockScope.mathError
                                        if (dockScope.mathExpr !== "") return dockScope.mathExpr + (dockScope.mathResult !== "" ? ("  =  " + dockScope.mathResult) : "")
                                        if (dockScope.mathResult !== "") return "= " + dockScope.mathResult
                                        return "Draw an equation and click Solve (or press Enter)"
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    visible: dockScope.mathSteps !== ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                    text: dockScope.mathSteps
                                }
                            }

                            Rectangle {
                                visible: dockScope.mathResult !== ""
                                implicitWidth: dockMathCpLbl.implicitWidth + 14
                                implicitHeight: 24
                                radius: Theme.radiusPill
                                color: dockMathCpMouse.containsMouse ? Theme.bgHover : Theme.bgGlass
                                border.width: 1
                                border.color: Theme.mint
                                Text {
                                    id: dockMathCpLbl
                                    anchors.centerIn: parent
                                    text: dockScope.mathCopied ? "Copied!" : "Copy"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.mint
                                }
                                MouseArea {
                                    id: dockMathCpMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        dockScope.spawnCmd(["wl-copy", dockScope.mathResult])
                                        dockScope.mathCopied = true
                                        copiedResetTimer.restart()
                                    }
                                }
                            }
                        }
                    }
                }

                // 4. Unified list view (/cb, /agy, /ws, /note, /wp, /win, /brief, #apps, /commands, =calc)
                ColumnLayout {
                    visible: dockScope.activeMode !== "vs" && dockScope.activeMode !== "ask" && dockScope.activeMode !== "shell" && dockScope.activeMode !== "quicknote" && dockScope.activeMode !== "math" && dockScope.activeMode !== "idle"
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    // brief tabs header
                    RowLayout {
                        visible: dockScope.activeMode === "brief"
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "all", label: "All" },
                                { id: "arch", label: "Arch" },
                                { id: "deepmind", label: "DeepMind" },
                                { id: "poe2", label: "PoE 2" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: dockScope.briefSource === modelData.id
                                implicitWidth: brTabLbl.implicitWidth + 14
                                implicitHeight: 24
                                radius: Theme.radiusPill
                                color: active ? Theme.mint : Theme.bgElevated
                                Text {
                                    id: brTabLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: active
                                    color: active ? "#0e141b" : Theme.textMuted
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        dockScope.briefSource = modelData.id
                                        dockScope.selectedIndex = 0
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: dockScope.briefLoading ? "Refreshing..." : "Tab: source · Enter: open"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }

                        Rectangle {
                            implicitWidth: brRefLbl.implicitWidth + 12
                            implicitHeight: 24
                            radius: Theme.radiusPill
                            color: brRefMouse.containsMouse ? Theme.bgHover : Theme.bgElevated
                            Text {
                                id: brRefLbl
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                color: Theme.cyan
                            }
                            MouseArea {
                                id: brRefMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!dockScope.briefLoading) {
                                        dockScope.briefLoading = true
                                        briefProc.command = ["python3", "/home/kamils/code/projects/rig/configs/bin/briefing-fetch", "--force"]
                                        briefProc.running = true
                                    }
                                }
                            }
                        }
                    }

                    // agy | ask tabs header
                    RowLayout {
                        visible: dockScope.activeMode === "agy"
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [{ idx: 0, label: "agy" }, { idx: 1, label: "ask" }]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: dockScope.agyTabIdx === modelData.idx
                                implicitWidth: agTabLbl.implicitWidth + 16
                                implicitHeight: 24
                                radius: Theme.radiusPill
                                color: active ? Theme.cyan : Theme.bgElevated

                                Text {
                                    id: agTabLbl
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: active
                                    color: active ? "#0e141b" : Theme.textMuted
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        dockScope.agyTabIdx = modelData.idx
                                        dockScope.selectedIndex = 0
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                            text: "Tab: switch · Enter: open · Alt+D: delete"
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            color: Theme.textMuted
                        }
                    }

                    Text {
                        visible: dockScope.items.length === 0
                        text: "No matching results"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSmall
                        color: Theme.textMuted
                        Layout.margins: 6
                    }

                    ListView {
                        id: dockList
                        visible: dockScope.items.length > 0
                        Layout.fillWidth: true
                        Layout.maximumWidth: parent.width
                        Layout.fillHeight: true
                        clip: true
                        spacing: 4
                        model: (dockScope.activeMode !== "vs" && dockScope.activeMode !== "ask" && dockScope.activeMode !== "shell" && dockScope.activeMode !== "quicknote" && dockScope.activeMode !== "math") ? dockScope.items : []
                        currentIndex: dockScope.selectedIndex

                        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === dockScope.selectedIndex
                            width: dockList.width
                            implicitHeight: (modelData.thumb || "") !== "" ? 42 : 34
                            radius: Theme.radiusPill
                            color: isSel ? Theme.bgHover : (rowMouse.containsMouse ? Theme.bgElevated : "transparent")
                            border.width: isSel ? 1 : 0
                            border.color: Theme.cyan

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10

                                Image {
                                    visible: (modelData.thumb || "") !== ""
                                    source: modelData.thumb || ""
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }

                                Image {
                                    visible: (modelData.thumb || "") === "" && (modelData.icon || "") !== ""
                                    source: modelData.icon ? ("image://icon/" + modelData.icon) : ""
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    sourceSize: Qt.size(20, 20)
                                    fillMode: Image.PreserveAspectFit
                                }

                                Text {
                                    visible: (modelData.thumb || "") === "" && (modelData.icon || "") === "" && (modelData.glyph || "") !== ""
                                    text: modelData.glyph || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 15
                                    color: modelData.accent || Theme.cyan
                                }

                                Text {
                                    text: modelData.label || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeBar
                                    color: isSel ? Theme.textPrimary : Theme.textMuted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: (modelData.sublabel || "") !== ""
                                    text: modelData.sublabel || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: dockScope.selectedIndex = index
                                onClicked: {
                                    dockScope.selectedIndex = index
                                    dockScope.activateItem("select")
                                }
                            }
                        }
                    }
                }
            }

            // Bottom Command Box
            GlassSurface {
                id: commandBar
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: Math.max(540, Math.min(dockScope.panelWidth, 640))
                height: 48
                auroraBorder: true
                radius: Theme.radiusIsland

                Behavior on width { NumberAnimation { duration: Theme.animSpring; easing.type: Easing.OutQuint } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: (mouse) => {
                        mouse.accepted = true
                        dockInput.forceActiveFocus()
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 12
                    spacing: 10

                    // Mode badge pill
                    Rectangle {
                        implicitWidth: modeBadgeLbl.implicitWidth + 16
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: {
                            if (dockScope.activeMode === "vs" || dockScope.activeMode === "ask" || dockScope.activeMode === "math") return Theme.cyan
                            if (dockScope.activeMode === "cb" || dockScope.activeMode === "note" || dockScope.activeMode === "quicknote" || dockScope.activeMode === "brief") return Theme.mint
                            if (dockScope.activeMode === "agy" || dockScope.activeMode === "wp") return Theme.violet
                            if (dockScope.activeMode === "ws" || dockScope.activeMode === "win" || dockScope.activeMode === "shell") return Theme.amber
                            return Theme.borderSubtle
                        }

                        Text {
                            id: modeBadgeLbl
                            anchors.centerIn: parent
                            text: {
                                if (dockScope.activeMode === "vs") return "󰨞 vs"
                                if (dockScope.activeMode === "cb") return "󰅌 cb"
                                if (dockScope.activeMode === "agy") return "󰚩 agy"
                                if (dockScope.activeMode === "ask") return "󰭹 ask"
                                if (dockScope.activeMode === "math") return "󰃬 math"
                                if (dockScope.activeMode === "brief") return "󰖟 brief"
                                if (dockScope.activeMode === "win") return "󰖲 win"
                                if (dockScope.activeMode === "quicknote") return "󰎜 note"
                                if (dockScope.activeMode === "shell") return "󰆍 sh"
                                if (dockScope.activeMode === "ws") return "󰉋 ws"
                                if (dockScope.activeMode === "note") return "󰠮 note"
                                if (dockScope.activeMode === "wp") return "󰸉 wp"
                                if (dockScope.activeMode === "apps") return "# app"
                                if (dockScope.activeMode === "calc") return "= math"
                                return "󰘳 cmd"
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.cyan
                        }
                    }

                    TextInput {
                        id: dockInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textPrimary
                        text: dockScope.query
                        onTextChanged: {
                            dockScope.query = text
                            dockScope.selectedIndex = 0
                        }

                        Keys.onEscapePressed: dockScope.closeDock()
                        Keys.onReturnPressed: dockScope.activateItem("select")
                        Keys.onUpPressed: {
                            var step = dockScope.activeMode === "vs" ? dockScope.tileColumns : 1
                            dockScope.selectedIndex = Math.max(0, dockScope.selectedIndex - step)
                        }
                        Keys.onDownPressed: {
                            var step = dockScope.activeMode === "vs" ? dockScope.tileColumns : 1
                            dockScope.selectedIndex = Math.min(Math.max(0, dockScope.items.length - 1), dockScope.selectedIndex + step)
                        }
                        Keys.onLeftPressed: (ev) => {
                            if (dockScope.activeMode === "vs" && dockInput.cursorPosition === 0) {
                                dockScope.selectedIndex = Math.max(0, dockScope.selectedIndex - 1)
                                ev.accepted = true
                            }
                        }
                        Keys.onRightPressed: (ev) => {
                            if (dockScope.activeMode === "vs" && dockInput.cursorPosition === dockInput.text.length) {
                                dockScope.selectedIndex = Math.min(Math.max(0, dockScope.items.length - 1), dockScope.selectedIndex + 1)
                                ev.accepted = true
                            }
                        }
                        Keys.onTabPressed: (ev) => {
                            if (dockScope.activeMode === "agy") {
                                dockScope.agyTabIdx = (dockScope.agyTabIdx + 1) % 2
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                            } else if (dockScope.activeMode === "brief") {
                                var order = ["all", "arch", "deepmind", "poe2"]
                                var idx = order.indexOf(dockScope.briefSource)
                                dockScope.briefSource = order[(idx + 1) % order.length]
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                            } else if (dockScope.activeMode === "commands" && dockScope.items.length > 0) {
                                dockScope.activateItem("select")
                                ev.accepted = true
                            }
                        }
                        Keys.onPressed: (ev) => {
                            if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_Z && dockScope.activeMode === "math") {
                                dockScope.mathUndo()
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L && dockScope.activeMode === "math") {
                                dockScope.mathClear()
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_D && (dockScope.activeMode === "agy" || dockScope.activeMode === "win")) {
                                dockScope.activateItem("delete")
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_G && dockScope.activeMode === "ws") {
                                dockScope.activateItem("gh")
                                ev.accepted = true
                            }
                        }

                        Text {
                            anchors.fill: parent
                            text: dockScope.noteSavedMsg !== ""
                                ? dockScope.noteSavedMsg
                                : "/vs  /cb  /agy  /ask  /win  /n  /wp  !cmd  #app..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: dockScope.noteSavedMsg !== "" ? Theme.mint : Theme.textMuted
                            visible: parent.text.length === 0
                        }
                    }

                    Text {
                        text: "Esc"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: Theme.textMuted
                    }
                }
            }
        }
    }
}
