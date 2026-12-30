import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "components"
import "dock"
import "dock/DockDetectors.js" as Detectors

Scope {
    id: dockScope

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string rigBin: homeDir + "/code/projects/rig/configs/bin"

    property bool open: false
    property bool animOpen: false
    property bool openedByEdge: false
    property string query: ""
    property int selectedIndex: 0
    property int agyTabIdx: 0 // 0 = agy, 1 = ask
    property int ggTabIdx: 0  // 0 = gmail, 1 = drive
    property string briefSource: "all" // "all" | "arch" | "deepmind" | "poe2"

    // Google Workspace (/gg) state
    property var ggData: ({ gmail: [], drive: [] })
    property bool ggLoading: false
    property string ggError: ""
    property string ggStatusMsg: ""
    property string ggEmailSubject: ""
    property string ggEmailBody: ""
    property string ggEmailUrl: ""
    property bool ggEmailLoading: false

    // Target screen: bottomScreen for edge-hover, focusedScreen for keyboard
    property var targetScreen: bottomScreen

    // Dynamic backend caches
    property var hiddenIds: ({})
    property var cbEntries: []
    property var agyData: ({ agy: [], ask: [] })
    property var agyUsage: null
    property real agyUsageFetchedAt: 0
    property bool agyUsageLoading: false
    property string agyUsageError: ""
    property var trackedAgyWinAddrs: ({})
    property string agyRcStatus: ""
    property string agyRcInstance: ""
    property bool agyRcLoading: false
    property string agyUpdateText: ""
    property bool agyUpdateAvailable: false
    property bool agyUpdateLoading: false
    property var wsEntries: []
    property var noteEntries: []
    property var wpData: ({ current: "", paused: false, wallpapers: [] })
    property var themePresets: []
    property var themeCycle: ({ enabled: false, intervalSec: 3600, lastCycled: 0 })
    property int themeTabIdx: 0 // 0 = themes, 1 = wallpapers
    property int cbTabIdx: 0 // 0 = images, 1 = text
    property var briefEntries: []
    property bool briefLoading: false

    // Math scratchpad state
    property var mathStrokes: []
    property var mathCurStroke: []
    property bool mathSolving: false
    property string mathExpr: ""
    property string mathResult: ""
    property string mathSteps: ""
    property string mathError: ""
    property bool mathCopied: false

    // Inline Ask / Shell / Grab state
    property string askOutput: ""
    property string askQuestion: ""
    property bool askLoading: false
    property bool askCopied: false
    property bool calcCopied: false
    property string noteSavedMsg: ""

    // Grab state
    property string grabImagePath: ""
    property int grabWidth: 0
    property int grabHeight: 0
    property int grabRev: 0
    property var grabColors: []
    property string grabCopiedColor: ""

    signal openMath()
    signal openBriefing()
    signal openLock()
    signal openOverview()
    signal openBarPopover(string name)
    signal mathRepaintRequested()
    signal mathCaptureRequested()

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

    readonly property var focusedScreen: {
        if (Hyprland.focusedMonitor) {
            var matched = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor.name)
            if (matched) return matched
        }
        return bottomScreen
    }

    // Pre-indexed, filtered & sorted desktop apps (rebuilt only when DesktopEntries or hiddenIds change)
    readonly property var cachedApps: {
        var apps = DesktopEntries.applications ? DesktopEntries.applications.values : []
        var list = []
        for (var i = 0; i < apps.length; i++) {
            var a = apps[i]
            if (isHiddenApp(a)) continue
            list.push({
                label: a.name || "",
                sublabel: a.genericName || "App",
                searchText: ((a.name || "") + " " + (a.genericName || "") + " " + (a.keywords || "")).toLowerCase(),
                icon: a.icon || "",
                appEntry: a
            })
        }
        list.sort(function(x, y) { return x.label.localeCompare(y.label) })
        return list
    }

    readonly property var slashCommands: [
        { cmd: "/grab",     desc: "Region capture -> OCR / Ask / Colors", glyph: "󰩭", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/vs",       desc: "VS Code profile tiles",               glyph: "󰨞", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/clipboard", desc: "Clipboard history (images / text)",   glyph: "󰅌", accent: Theme.mint,   needsArg: false, instant: false },
        { cmd: "/agy",      desc: "Antigravity / ask sessions",          glyph: "󰚩", accent: Theme.violet, needsArg: false, instant: false },
        { cmd: "/ask",      desc: "Ask Gemini AI inline",                glyph: "󰭹", accent: Theme.cyan,   needsArg: true,  instant: false },
        { cmd: "/win",      desc: "Switch or close open windows",        glyph: "󰖲", accent: Theme.amber,  needsArg: false, instant: false },
        { cmd: "/n",        desc: "Search notes or Ctrl+Enter -> inbox", glyph: "󰎜", accent: Theme.mint,   needsArg: true,  instant: false },
        { cmd: "/ws",       desc: "Open workset",                        glyph: "󰉋", accent: Theme.amber,  needsArg: false, instant: false },
        { cmd: "/theme",    desc: "Switch theme preset & wallpaper",     glyph: "󰏘", accent: Theme.violet, needsArg: false, instant: false },
        { cmd: "/math",     desc: "Math doodle scratchpad",              glyph: "󰃬", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/brief",    desc: "News & RSS briefing",                 glyph: "󰖟", accent: Theme.mint,   needsArg: false, instant: false },
        { cmd: "/gg",       desc: "Gmail & Google Drive",                glyph: "󰊭", accent: Theme.cyan,   needsArg: false, instant: false },
        { cmd: "/vc",       desc: "Obsidian vault cleanup (ask)",        glyph: "󰃢", accent: Theme.mint,   needsArg: false, instant: true },
        { cmd: "/overview", desc: "Workspace overview",                  glyph: "󰖲", accent: Theme.amber,  needsArg: false, instant: true },
        { cmd: "/lock",     desc: "Lock screen",                         glyph: "󰌾", accent: Theme.coral,  needsArg: false, instant: true },
        { cmd: "/update",   desc: "Update system (aur-safe)",            glyph: "󰚰", accent: Theme.mint,   needsArg: false, instant: true }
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

    readonly property var detectedInfo: {
        var trimmed = query.trim()
        if (trimmed === "" || trimmed.indexOf("/") === 0 || trimmed.indexOf("!") === 0) return null
        if (trimmed.indexOf("#") === 0 && !/^#([0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(trimmed)) return null
        return Detectors.detect(trimmed)
    }

    // Parse query into { mode, filter }
    readonly property var parsedQuery: {
        var trimmed = query.trim()
        if (trimmed === "") return { mode: "idle", filter: "" }

        if (detectedInfo !== null) return { mode: "detect", filter: trimmed }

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
            if (verb === "/grab" || verb === "/ocr") return { mode: "grab", filter: arg }
            if (verb === "/vs" || verb === "/code") return { mode: "vs", filter: arg.toLowerCase() }
            if (verb === "/clipboard" || verb === "/cb" || verb === "/clip") return { mode: "cb", filter: arg.toLowerCase() }
            if (verb === "/agy") return { mode: "agy", filter: arg.toLowerCase() }
            if (verb === "/ask") return { mode: "ask", filter: arg }
            if (verb === "/win" || verb === "/w") return { mode: "win", filter: arg.toLowerCase() }
            if (verb === "/n" || verb === "/note" || verb === "/notes") return { mode: "note", filter: arg }
            if (verb === "/ws") return { mode: "ws", filter: arg.toLowerCase() }
            if (verb === "/theme" || verb === "/themes") return { mode: "theme", filter: arg.toLowerCase() }
            if (verb === "/math") return { mode: "math", filter: arg }
            if (verb === "/brief" || verb === "/news") return { mode: "brief", filter: arg.toLowerCase() }
            if (verb === "/gg" || verb === "/google") return { mode: "gg", filter: arg.toLowerCase() }
            return { mode: "commands", filter: trimmed.toLowerCase() }
        }

        var calc = Detectors.evalCalc(trimmed)
        if (calc !== "") return { mode: "calc", filter: calc }
        return { mode: "search", filter: trimmed.toLowerCase() }
    }

    readonly property string activeMode: parsedQuery.mode
    readonly property string activeFilter: parsedQuery.filter
    readonly property string commandVerb: {
        var trimmed = query.trim()
        if (trimmed.indexOf("/") !== 0) return ""
        if (activeMode === "idle" || activeMode === "commands" || activeMode === "detect" || activeMode === "calc" || activeMode === "search" || activeMode === "apps" || activeMode === "shell") return ""
        var sp = trimmed.indexOf(" ")
        return (sp === -1 ? trimmed : trimmed.slice(0, sp)).toLowerCase()
    }
    readonly property bool usesListPanel: activeMode !== "vs" && activeMode !== "ask" && activeMode !== "shell" && activeMode !== "math" && activeMode !== "grab" && activeMode !== "detect" && activeMode !== "gg" && activeMode !== "idle"

    onActiveModeChanged: {
        selectedIndex = 0
        if (activeMode === "cb") cbProc.running = true
        else if (activeMode === "agy") {
            agyProc.running = true
            var usageStale = agyUsage === null
                || (Date.now() - agyUsageFetchedAt) > 120000
                || (agyUsage.weeklyResetMs > 0 && Date.now() >= agyUsage.weeklyResetMs)
            if (usageStale) refreshAgyUsage()
            if (agyUpdateText === "" || agyUpdateAvailable) refreshAgyUpdate()
            refreshAgyRc()
        }
        else if (activeMode === "ws") wsProc.running = true
        else if (activeMode === "note") noteProc.running = true
        else if (activeMode === "theme") {
            themeProc.running = true
            themeCycleProc.running = true
            wpProc.running = true
        }
        else if (activeMode === "gg" && !ggLoading && ggData.gmail.length === 0 && ggData.drive.length === 0) refreshGoogle()
        else if (activeMode === "brief" && briefEntries.length === 0 && !briefLoading) {
            refreshBrief(false)
        }
    }

    onOpenChanged: animOpen = open

    function evalCalc(expr) {
        return Detectors.evalCalc(expr)
    }

    function triggerCopiedReset() {
        copiedResetTimer.restart()
    }

    function refreshGoogle() {
        if (ggLoading) return
        ggLoading = true
        ggError = ""
        ggStatusMsg = ""
        ggFetchProc.running = true
    }

    function openGgEmail(threadId) {
        if (!threadId || ggEmailLoading) return
        ggEmailLoading = true
        ggEmailBody = ""
        ggEmailSubject = ""
        ggEmailUrl = ""
        ggEmailProc.command = ["python3", dockScope.rigBin + "/gg-helper", "email", threadId]
        ggEmailProc.running = true
    }

    function downloadGgFile(fileId, name, mime) {
        if (!fileId) return
        ggStatusMsg = "Downloading " + name + "..."
        ggDownloadProc.command = ["python3", dockScope.rigBin + "/gg-helper", "download", fileId, name, mime || ""]
        ggDownloadProc.running = true
    }

    Process {
        id: ggFetchProc
        command: ["python3", dockScope.rigBin + "/gg-helper", "fetch"]
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.ggLoading = false
                try {
                    var res = JSON.parse(this.text)
                    dockScope.ggData = { gmail: res.gmail || [], drive: res.drive || [] }
                    dockScope.ggError = res.error || ""
                } catch (e) {
                    dockScope.ggError = "Failed to parse Google Workspace output"
                }
            }
        }
    }

    Process {
        id: ggEmailProc
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.ggEmailLoading = false
                try {
                    var res = JSON.parse(this.text)
                    if (res.ok) {
                        dockScope.ggEmailSubject = res.subject || ""
                        dockScope.ggEmailUrl = res.viewUrl || ""
                        dockScope.ggEmailBody = res.body || "(Empty)"
                    } else {
                        dockScope.ggError = res.error || "Failed to load email"
                    }
                } catch (e) {
                    dockScope.ggError = "Invalid email response"
                }
            }
        }
    }

    Process {
        id: ggDownloadProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var res = JSON.parse(this.text)
                    if (res.ok) {
                        dockScope.ggStatusMsg = "Saved & copied: " + res.path
                    } else {
                        dockScope.ggStatusMsg = ""
                        dockScope.ggError = res.error || "Download failed"
                    }
                } catch (e) {
                    dockScope.ggStatusMsg = ""
                    dockScope.ggError = "Download failed"
                }
            }
        }
    }

    function refreshBrief(force) {
        if (briefLoading) return
        briefLoading = true
        briefProc.command = force
            ? ["python3", dockScope.rigBin + "/briefing-fetch", "--force"]
            : ["python3", dockScope.rigBin + "/briefing-fetch"]
        briefProc.running = true
    }

    function openDock(prefill, fromEdge, triggerScreen) {
        leaveCloseTimer.stop()
        openedByEdge = !!fromEdge
        targetScreen = triggerScreen || (fromEdge ? bottomScreen : focusedScreen)
        noteSavedMsg = ""
        query = prefill || ""
        selectedIndex = 0
        open = true
        if (activeMode === "cb") cbProc.running = true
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
            dockScope.grabCopiedColor = ""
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
        var blocked = ["btop", "firewall-config", "avahi-discover", "bssh", "bvnc", "cmake-gui", "nm-connection-editor", "vim"]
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

    function spawnCmd(args) {
        Quickshell.execDetached(args)
    }

    // Data fetchers (wsProc & noteProc preload at startup for instant unified search)
    Process {
        id: cbProc
        command: ["/bin/sh", "-c", "cat ~/.config/clipse/clipboard_history.json 2>/dev/null || echo '{}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text)
                    dockScope.cbEntries = (data.clipboardHistory || []).slice(0, 60)
                } catch (e) {
                    // Ignore transient parse errors if clipse is mid-write
                }
            }
        }
    }

    Timer {
        id: cbRefreshTimer
        interval: 500
        repeat: true
        running: dockScope.open && dockScope.activeMode === "cb"
        onTriggered: {
            if (!cbProc.running) cbProc.running = true
        }
    }

    Process {
        id: agyProc
        command: ["python3", dockScope.rigBin + "/agy-picker", "--json"]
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

    function syncTrackedAgyWins() {
        var wins = Hyprland.toplevels ? Hyprland.toplevels.values : []
        var openSet = {}
        var nextTracked = {}
        var closedAgy = false
        for (var i = 0; i < wins.length; i++) {
            var w = wins[i]
            if (!w) continue
            var addr = String(w.address || "")
            if (!addr) continue
            openSet[addr] = true
            var cls = String((w.lastIpcObject && w.lastIpcObject.class) || (w.wayland && w.wayland.appId) || "").toLowerCase()
            var title = String(w.title || "").toLowerCase()
            var isAgyGhostty = cls.indexOf("ghostty") !== -1 && (title.indexOf("agy") !== -1 || title.indexOf("antigravity") !== -1)
            if (isAgyGhostty || trackedAgyWinAddrs[addr]) {
                nextTracked[addr] = true
            }
        }
        for (var prevAddr in trackedAgyWinAddrs) {
            if (trackedAgyWinAddrs[prevAddr] && !openSet[prevAddr]) {
                closedAgy = true
                break
            }
        }
        trackedAgyWinAddrs = nextTracked
        if (closedAgy) refreshAgyUsage()
    }

    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() { dockScope.syncTrackedAgyWins() }
    }

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            var w = Hyprland.activeToplevel
            if (!w || !w.address) return
            var addr = String(w.address)
            if (dockScope.trackedAgyWinAddrs[addr]) return
            var cls = String((w.lastIpcObject && w.lastIpcObject.class) || (w.wayland && w.wayland.appId) || "").toLowerCase()
            var title = String(w.title || "").toLowerCase()
            if (cls.indexOf("ghostty") !== -1 && (title.indexOf("agy") !== -1 || title.indexOf("antigravity") !== -1)) {
                var next = Object.assign({}, dockScope.trackedAgyWinAddrs)
                next[addr] = true
                dockScope.trackedAgyWinAddrs = next
            }
        }
    }

    Component.onCompleted: {
        syncTrackedAgyWins()
        refreshAgyUsage()
        refreshAgyUpdate()
    }

    function refreshAgyUpdate() {
        if (agyUpdateProc.running) return
        agyUpdateLoading = true
        agyUpdateProc.running = true
    }

    Process {
        id: agyUpdateProc
        command: [dockScope.homeDir + "/.local/bin/agy-update", "-c"]
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.agyUpdateLoading = false
                var txt = (this.text || "").trim()
                var mUpd = txt.match(/Update available:\s*(\S+)\s*->\s*(\S+)/i)
                var mCur = txt.match(/already up to date\s*\(([^)]+)\)/i)
                if (mUpd) {
                    dockScope.agyUpdateAvailable = true
                    dockScope.agyUpdateText = mUpd[1] + " → " + mUpd[2]
                } else if (mCur) {
                    dockScope.agyUpdateAvailable = false
                    dockScope.agyUpdateText = "v" + mCur[1]
                }
            }
        }
    }

    function refreshAgyUsage() {
        if (agyUsageProc.running) return
        agyUsageLoading = true
        agyUsageError = ""
        agyUsageProc.running = true
    }

    function refreshAgyRc() {
        if (agyRcProc.running) return
        agyRcLoading = true
        agyRcProc.running = true
    }

    function restartAgyRc() {
        if (agyRcRestartProc.running) return
        agyRcLoading = true
        agyRcStatus = "restarting"
        agyRcRestartProc.running = true
    }

    Process {
        id: agyRcProc
        command: ["/bin/sh", "-c", "agy remote-control status 2>&1 || true"]
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.agyRcLoading = false
                var txt = this.text || ""
                var mStatus = txt.match(/Daemon status:\s*([^\r\n]+)/i)
                var mInst = txt.match(/Instance name:\s*([^\s\r\n]+)/i)
                dockScope.agyRcStatus = mStatus ? mStatus[1].trim().toLowerCase() : "unknown"
                dockScope.agyRcInstance = mInst ? mInst[1].trim() : ""
            }
        }
    }

    Process {
        id: agyRcRestartProc
        command: ["/bin/sh", "-c", "agy remote-control stop >/dev/null 2>&1 || true; agy remote-control start >/dev/null 2>&1 || true"]
        onExited: dockScope.refreshAgyRc()
    }

    Process {
        id: agyUsageProc
        command: ["agy", "usage", "--output-format", "json"]
        stdout: StdioCollector {
            onStreamFinished: {
                dockScope.agyUsageLoading = false
                try {
                    var parsed = JSON.parse(this.text)
                    var groups = (parsed && parsed.command && parsed.command.data && parsed.command.data.groups) || []
                    var gemini = null
                    for (var i = 0; i < groups.length; i++) {
                        if ((groups[i].name || "").indexOf("Gemini") !== -1) {
                            gemini = groups[i]
                            break
                        }
                    }
                    if (!gemini) {
                        if (!dockScope.agyUsage) dockScope.agyUsageError = "quota unavailable"
                        return
                    }
                    var fiveH = null
                    var weekly = null
                    var weeklyExact = null
                    var weeklyResetMs = 0
                    var buckets = gemini.buckets || []
                    for (var j = 0; j < buckets.length; j++) {
                        var b = buckets[j]
                        var frac = b.remaining_fraction !== undefined ? b.remaining_fraction : 1
                        var pct = Math.round(frac * 100)
                        if (b.window === "5h") {
                            fiveH = pct
                        } else if (b.window === "weekly") {
                            weekly = pct
                            weeklyExact = frac * 100
                            if (b.reset_time) {
                                var t = Date.parse(b.reset_time)
                                if (!isNaN(t)) weeklyResetMs = t
                            }
                        }
                    }
                    var daysLeft = 7
                    if (weeklyResetMs > Date.now()) {
                        daysLeft = Math.max(1, Math.floor((weeklyResetMs - Date.now()) / 86400000))
                    }
                    var perDayPct = weeklyExact !== null ? Math.round(weeklyExact / daysLeft) : null
                    dockScope.agyUsage = {
                        weeklyPct: weekly,
                        fiveHPct: fiveH,
                        perDayPct: perDayPct,
                        daysLeft: daysLeft,
                        weeklyResetMs: weeklyResetMs
                    }
                    dockScope.agyUsageFetchedAt = Date.now()
                    dockScope.agyUsageError = ""
                } catch (e) {
                    if (!dockScope.agyUsage) {
                        dockScope.agyUsageError = "quota unavailable"
                    }
                }
            }
        }
    }

    Process {
        id: wsProc
        command: ["python3", dockScope.rigBin + "/workset-picker", "--list"]
        running: true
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
        running: true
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
        command: ["python3", dockScope.rigBin + "/wallpaper-rotate", "status", "--json"]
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
        id: themeProc
        command: ["python3", dockScope.rigBin + "/aurora-theme", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dockScope.themePresets = JSON.parse(this.text)
                } catch (e) {
                    dockScope.themePresets = []
                }
            }
        }
    }

    Process {
        id: themeCycleProc
        command: ["python3", dockScope.rigBin + "/aurora-theme", "cycle", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    dockScope.themeCycle = JSON.parse(this.text)
                } catch (e) {
                    dockScope.themeCycle = { enabled: false, intervalSec: 3600, lastCycled: 0 }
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
        id: grabCaptureProc
        command: ["python3", dockScope.rigBin + "/grab-helper", "capture"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var data = JSON.parse(this.text)
                    if (data.ok) {
                        dockScope.grabImagePath = data.path || "/tmp/qs-grab.png"
                        dockScope.grabWidth = data.width || 0
                        dockScope.grabHeight = data.height || 0
                        dockScope.grabColors = data.colors || []
                        dockScope.grabRev += 1
                        dockScope.askOutput = ""
                        dockScope.openDock("/grab ", false)
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: askProc
        property int lastExitCode: 0
        onExited: (code, status) => {
            lastExitCode = code
            var cmdStr = (askProc.command || []).join(" ")
            if (cmdStr.indexOf("ask-helper") !== -1 || (cmdStr.indexOf("grab-helper") !== -1 && cmdStr.indexOf(" ask ") !== -1)) {
                dockScope.refreshAgyUsage()
            }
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
        var fl = f.toLowerCase()
        var out = []
        var i = 0

        if (activeMode === "vs") {
            for (i = 0; i < vsProfiles.length; i++) {
                var vp = vsProfiles[i]
                if (!fl || vp.label.toLowerCase().indexOf(fl) !== -1) out.push(vp)
            }
            return out
        }

        if (activeMode === "cb") {
            var isScreenshotPath = function(txt) {
                return /\/Pictures\/Screenshots\/screenshot-[0-9]+-[0-9]+\.png$/.test(txt.trim())
            }
            if (cbTabIdx === 0) {
                // Build image entries paired with nearest matching screenshot path
                var shotPaths = []
                for (i = 0; i < cbEntries.length; i++) {
                    var se = cbEntries[i]
                    var sfp = String(se.filePath || "")
                    var sval = String(se.value || "").trim()
                    if ((sfp === "" || sfp === "null") && isScreenshotPath(sval)) {
                        shotPaths.push({ path: sval, recorded: String(se.recorded || ""), ts: Date.parse(String(se.recorded || "")) || 0 })
                    }
                }
                for (i = 0; i < cbEntries.length; i++) {
                    var ce = cbEntries[i]
                    var fp = String(ce.filePath || "")
                    if (fp === "" || fp === "null") continue
                    var val = String(ce.value || "")
                    var rec = String(ce.recorded || "")
                    var imgTs = Date.parse(rec) || 0
                    var copyPath = fp
                    var bestDelta = 15000
                    for (var j = 0; j < shotPaths.length; j++) {
                        var sp = shotPaths[j]
                        var delta = Math.abs(imgTs - sp.ts)
                        if (imgTs > 0 && sp.ts > 0 && delta <= bestDelta) {
                            bestDelta = delta
                            copyPath = sp.path
                        }
                    }
                    var labelName = copyPath.split("/").pop() || val
                    if (!fl || labelName.toLowerCase().indexOf(fl) !== -1 || copyPath.toLowerCase().indexOf(fl) !== -1) {
                        out.push({
                            label: labelName,
                            sublabel: rec.slice(11, 16),
                            thumb: "file://" + fp,
                            copyPath: copyPath,
                            accent: Theme.mint,
                            rawItem: ce
                        })
                    }
                }
                return out
            }
            // Text tab: hide redundant screenshot paths
            for (i = 0; i < cbEntries.length; i++) {
                var te = cbEntries[i]
                var tfp = String(te.filePath || "")
                if (tfp !== "" && tfp !== "null") continue
                var tval = String(te.value || "")
                if (isScreenshotPath(tval)) continue
                if (!fl || tval.toLowerCase().indexOf(fl) !== -1) {
                    out.push({
                        label: tval.replace(/\s+/g, " ").trim(),
                        sublabel: String(te.recorded || "").slice(11, 16),
                        thumb: "",
                        glyph: "󰅌",
                        accent: Theme.mint,
                        rawItem: te
                    })
                }
            }
            return out
        }

        if (activeMode === "gg") {
            if (ggTabIdx === 0) {
                var emails = ggData.gmail || []
                for (i = 0; i < emails.length; i++) {
                    var em = emails[i]
                    var emHay = ((em.subject || "") + " " + (em.sender || "") + " " + (em.snippet || "")).toLowerCase()
                    if (!fl || emHay.indexOf(fl) !== -1) {
                        out.push({
                            label: em.subject || "(No subject)",
                            sublabel: (em.sender || "") + (em.date ? (" · " + em.date) : ""),
                            glyph: "󰇮",
                            accent: Theme.cyan,
                            ggEmailId: em.id
                        })
                    }
                }
            } else {
                var files = ggData.drive || []
                for (i = 0; i < files.length; i++) {
                    var df = files[i]
                    var dfHay = ((df.name || "") + " " + (df.kind || "")).toLowerCase()
                    if (!fl || dfHay.indexOf(fl) !== -1) {
                        out.push({
                            label: df.name || "untitled",
                            sublabel: (df.kind || "file") + (df.modifiedTime ? (" · " + df.modifiedTime) : ""),
                            glyph: "󰊶",
                            accent: Theme.mint,
                            ggFile: df
                        })
                    }
                }
            }
            return out
        }

        if (activeMode === "agy") {
            var arr = agyTabIdx === 1 ? (agyData.ask || []) : (agyData.agy || [])
            var convNum = 0
            for (i = 0; i < arr.length; i++) {
                var ag = arr[i]
                var lbl = ag.label || ""
                if (!fl || lbl.toLowerCase().indexOf(fl) !== -1) {
                    var shortcutKey = ""
                    if (ag.id === "__new__") {
                        shortcutKey = "0"
                    } else if (convNum < 9) {
                        convNum += 1
                        shortcutKey = String(convNum)
                    }
                    out.push({
                        label: lbl,
                        sublabel: ag.sublabel || "",
                        glyph: ag.id === "__new__" ? "󰐕" : "󰚩",
                        accent: agyTabIdx === 1 ? Theme.cyan : Theme.violet,
                        shortcutKey: shortcutKey,
                        agyItem: ag
                    })
                }
            }
            return out
        }

        if (activeMode === "ws") {
            for (i = 0; i < wsEntries.length; i++) {
                var ws = wsEntries[i]
                if (!fl || ws.label.toLowerCase().indexOf(fl) !== -1) {
                    out.push({
                        label: ws.label,
                        sublabel: "Alt+G: GH",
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
                if (!fl || nt.name.toLowerCase().indexOf(fl) !== -1) {
                    out.push({
                        label: nt.name,
                        sublabel: "raw note",
                        glyph: "󰠮",
                        accent: Theme.mint,
                        noteName: nt.name
                    })
                }
            }
            if (f.trim() !== "") {
                out.push({
                    label: "Append to raw/inbox.md: " + f,
                    sublabel: "Ctrl+Enter",
                    glyph: "󰎜",
                    accent: Theme.cyan,
                    inboxText: f
                })
            }
            return out
        }

        if (activeMode === "theme") {
            if (themeTabIdx === 1) {
                var wps = wpData.wallpapers || []
                for (i = 0; i < wps.length; i++) {
                    var w = wps[i]
                    if (!fl || w.name.toLowerCase().indexOf(fl) !== -1) {
                        var isCur = wpData.current === w.path
                        var isFav = !!w.fav
                        out.push({
                            label: w.name,
                            sublabel: isFav ? "★" : "",
                            thumb: "file://" + w.path,
                            isCurrent: isCur,
                            isFav: isFav,
                            accent: isCur ? Theme.mint : (isFav ? Theme.amber : Theme.textMuted),
                            wpAction: "set",
                            wpPath: w.path
                        })
                    }
                }
                return out
            }
            var presets = themePresets || []
            for (i = 0; i < presets.length; i++) {
                var tp = presets[i]
                var tHay = ((tp.name || "") + " " + (tp.slug || "") + " " + (tp.wallpaperDir || "")).toLowerCase()
                if (!fl || tHay.indexOf(fl) !== -1) {
                    var metaParts = []
                    if (tp.rounding !== undefined) metaParts.push("r" + tp.rounding)
                    if (tp.gapsIn !== undefined && tp.gapsOut !== undefined) metaParts.push(tp.gapsIn + "/" + tp.gapsOut)
                    if (tp.wallpaperDir) metaParts.push("wp:" + tp.wallpaperDir)
                    out.push({
                        label: tp.name || tp.slug,
                        sublabel: metaParts.join(" · "),
                        slug: tp.slug,
                        isActiveTheme: !!tp.active,
                        swatches: tp.swatches || [],
                        accent: tp.accent || Theme.cyan,
                        themeAction: "use"
                    })
                }
            }
            return out
        }

        if (activeMode === "win") {
            var wins = Hyprland.toplevels ? Hyprland.toplevels.values : []
            for (i = 0; i < wins.length; i++) {
                var wn = wins[i]
                if (!wn || !wn.title) continue
                var wsId = wn.workspace ? String(wn.workspace.id) : "?"
                if (!fl || wn.title.toLowerCase().indexOf(fl) !== -1) {
                    out.push({
                        label: wn.title,
                        sublabel: "ws " + wsId,
                        glyph: "󰖲",
                        accent: Theme.amber,
                        toplevel: wn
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
                if (!fl || hay.indexOf(fl) !== -1) {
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
            for (i = 0; i < cachedApps.length; i++) {
                var a = cachedApps[i]
                if (!fl || a.searchText.indexOf(fl) !== -1) {
                    out.push({
                        label: a.label,
                        sublabel: a.sublabel,
                        icon: a.icon,
                        glyph: "",
                        accent: Theme.cyan,
                        appEntry: a.appEntry
                    })
                    if (out.length >= 30) break
                }
            }
            return out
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
                if (fl === "/" || (sc.cmd + " " + sc.desc).toLowerCase().indexOf(fl) !== -1) {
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

        // Unified bare search: open windows -> apps -> worksets -> notes -> slash commands
        if (activeMode === "search") {
            var scored = []
            var wins2 = Hyprland.toplevels ? Hyprland.toplevels.values : []
            for (i = 0; i < wins2.length; i++) {
                var w2 = wins2[i]
                if (!w2 || !w2.title) continue
                var wsScore = Detectors.fuzzyScore(fl, w2.title)
                if (wsScore > 0) {
                    var wsId2 = w2.workspace ? String(w2.workspace.id) : "?"
                    scored.push({
                        score: wsScore + 250, // rank open windows above launching new instances
                        item: {
                            label: w2.title,
                            sublabel: "Window · ws " + wsId2,
                            glyph: "󰖲",
                            accent: Theme.amber,
                            toplevel: w2
                        }
                    })
                }
            }

            for (i = 0; i < cachedApps.length; i++) {
                var a2 = cachedApps[i]
                var aScore = Detectors.fuzzyScore(fl, a2.searchText)
                if (aScore > 0) {
                    scored.push({
                        score: aScore + 120,
                        item: {
                            label: a2.label,
                            sublabel: a2.sublabel || "App",
                            icon: a2.icon,
                            glyph: "",
                            accent: Theme.cyan,
                            appEntry: a2.appEntry
                        }
                    })
                }
            }

            for (i = 0; i < wsEntries.length; i++) {
                var ws2 = wsEntries[i]
                var wScore = Detectors.fuzzyScore(fl, ws2.label)
                if (wScore > 0) {
                    scored.push({
                        score: wScore + 80,
                        item: {
                            label: ws2.label,
                            sublabel: "Workset",
                            glyph: "󰉋",
                            accent: Theme.amber,
                            wsName: ws2.name
                        }
                    })
                }
            }

            for (i = 0; i < noteEntries.length; i++) {
                var nt2 = noteEntries[i]
                var nScore = Detectors.fuzzyScore(fl, nt2.name)
                if (nScore > 0) {
                    scored.push({
                        score: nScore + 40,
                        item: {
                            label: nt2.name,
                            sublabel: "Obsidian raw/",
                            glyph: "󰠮",
                            accent: Theme.mint,
                            noteName: nt2.name
                        }
                    })
                }
            }

            for (i = 0; i < slashCommands.length; i++) {
                var sc2 = slashCommands[i]
                var cScore = Detectors.fuzzyScore(fl, sc2.cmd + " " + sc2.desc)
                if (cScore > 0) {
                    scored.push({
                        score: cScore,
                        item: {
                            label: sc2.cmd,
                            sublabel: sc2.desc,
                            glyph: sc2.glyph,
                            accent: sc2.accent,
                            cmdObj: sc2
                        }
                    })
                }
            }

            scored.sort(function(a, b) { return b.score - a.score })
            var lim = Math.min(scored.length, 14)
            for (i = 0; i < lim; i++) out.push(scored[i].item)
            return out
        }

        return []
    }

    readonly property int tileColumns: 4

    readonly property int panelWidth: {
        if (activeMode === "vs") return 540
        if (activeMode === "ask" || activeMode === "shell" || activeMode === "math" || activeMode === "brief" || activeMode === "grab" || activeMode === "gg") return 680
        if (activeMode === "cb") return cbTabIdx === 0 ? 920 : 640
        if (activeMode === "agy" || activeMode === "ws" || activeMode === "win" || activeMode === "detect") return 640
        return 580
    }

    readonly property int panelHeight: {
        if (activeMode === "idle") return 0
        if (activeMode === "math") return 420
        if (activeMode === "gg") return 420
        if (activeMode === "grab") {
            if (grabImagePath === "") return 68
            if (askLoading || askOutput !== "") return 380
            return 184
        }
        if (activeMode === "detect") {
            return (detectedInfo && detectedInfo.body) ? 260 : 76
        }
        if (activeMode === "ask" || activeMode === "shell") {
            if (askLoading || askOutput !== "") return 320
            return 84
        }
        if (activeMode === "vs") {
            var rows = Math.ceil(Math.max(1, items.length) / tileColumns)
            return Math.min(340, 20 + rows * 102)
        }
        if (activeMode === "theme") {
            if (themeTabIdx === 1) {
                var wpRows = Math.ceil(Math.max(1, items.length) / 3)
                return Math.min(440, 94 + wpRows * 112)
            }
            return Math.min(380, 62 + Math.max(1, items.length) * 56)
        }
        if (activeMode === "cb") {
            if (cbTabIdx === 0) {
                var cbRows = Math.ceil(Math.max(1, items.length) / 2)
                return Math.min(620, 62 + cbRows * 260)
            }
            return Math.min(380, 56 + Math.max(1, items.length) * 38)
        }
        if (items.length === 0) return 58
        var headerH = (activeMode === "agy" ? 68 : ((activeMode === "brief" || activeMode === "note") ? 36 : 0)) + 18
        var rowH = 38
        return Math.min(380, headerH + items.length * rowH)
    }

    function mathUndo() {
        if (mathStrokes.length === 0) return
        mathStrokes = mathStrokes.slice(0, mathStrokes.length - 1)
        mathRepaintRequested()
    }

    function mathClear() {
        mathStrokes = []
        mathCurStroke = []
        mathExpr = ""
        mathResult = ""
        mathSteps = ""
        mathError = ""
        mathRepaintRequested()
    }

    function startMathSolveProc() {
        mathSolveProc.running = true
    }

    function mathSolveDoodle() {
        if (mathStrokes.length === 0 || mathSolving) return
        mathSolving = true
        mathError = ""
        mathCaptureRequested()
    }

    function startGrabCapture() {
        closeDock()
        grabCaptureTimer.restart()
    }

    Timer {
        id: grabCaptureTimer
        interval: 180
        onTriggered: {
            grabCaptureProc.running = false
            grabCaptureProc.running = true
        }
    }

    function runGrabOcr() {
        if (!grabImagePath || askLoading) return
        askQuestion = "OCR"
        askOutput = ""
        askLoading = true
        askProc.lastExitCode = 0
        askProc.command = ["python3", dockScope.rigBin + "/grab-helper", "ocr", grabImagePath]
        askProc.running = true
    }

    function runGrabAsk() {
        var q = activeFilter.trim()
        if (!grabImagePath) {
            startGrabCapture()
            return
        }
        if (!q) {
            runGrabOcr()
            return
        }
        if (askLoading) return
        askQuestion = "Grab: " + q
        askOutput = ""
        askLoading = true
        askProc.lastExitCode = 0
        askProc.command = ["python3", dockScope.rigBin + "/grab-helper", "ask", grabImagePath, q]
        askProc.running = true
    }

    function runAsk() {
        var q = activeFilter.trim()
        if (!q || askLoading) return
        askQuestion = q
        askOutput = ""
        askLoading = true
        askProc.lastExitCode = 0
        askProc.command = ["python3", dockScope.rigBin + "/ask-helper", "run", "--engine", "agy", "--", q]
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

    function saveQuickNote(txt) {
        var clean = (txt !== undefined ? txt : activeFilter).trim()
        if (!clean) return
        var now = new Date()
        var stamp = Qt.formatDateTime(now, "yyyy-MM-dd HH:mm")
        var line = "- **" + stamp + "** — " + clean
        spawnCmd(["/bin/sh", "-c", "mkdir -p \"$HOME/notes/raw\" && printf '%s\\n' \"$1\" >> \"$HOME/notes/raw/inbox.md\"", "sh", line])
        noteSavedMsg = "Saved to ~/notes/raw/inbox.md"
        query = ""
    }

    function runInstantSlash(cmdStr) {
        if (cmdStr === "/overview") { closeDock(); openOverview() }
        else if (cmdStr === "/lock") { closeDock(); openLock() }
        else if (cmdStr === "/vc") {
            closeDock()
            spawnCmd(["ghostty", "-e", "/bin/sh", "-c", "python3 \"$1\" run --engine agy --vault-cleanup; printf '\\n[Press Enter to close] '; read -r _", "sh", dockScope.rigBin + "/ask-helper"])
        } else if (cmdStr === "/update") {
            closeDock()
            spawnCmd(["ghostty", "-e", "/bin/sh", "-c", "~/.local/bin/aur-safe"])
        }
    }

    function runWpAction(actionName, wpPath) {
        if (actionName === "fav") {
            if (wpPath) spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "fav", wpPath])
            else spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "fav"])
        } else if (actionName === "next") {
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "next"])
        } else if (actionName === "toggle") {
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "toggle"])
        } else if (actionName === "setFolder" && wpPath) {
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "folder", wpPath])
        } else if (actionName === "cycleFolder") {
            var fList = wpData.folders || ["all"]
            var curF = wpData.folder || "all"
            var nextF = fList[(fList.indexOf(curF) + 1) % fList.length]
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "folder", nextF])
        } else if (actionName === "set" && wpPath) {
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "set", wpPath])
        }
        wpReloadTimer.restart()
    }

    function runThemeAction(actionName, slug) {
        if (actionName === "use" && slug) {
            spawnCmd(["python3", dockScope.rigBin + "/aurora-theme", "use", slug])
        } else if (actionName === "next") {
            spawnCmd(["python3", dockScope.rigBin + "/aurora-theme", "next"])
        } else if (actionName === "toggleCycle") {
            spawnCmd(["python3", dockScope.rigBin + "/aurora-theme", "cycle", "toggle"])
        } else if (actionName === "gui") {
            closeDock()
            spawnCmd(["python3", dockScope.rigBin + "/aurora-theme", "gui"])
            return
        } else if (actionName === "wpNext") {
            spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "next"])
        }
        themeReloadTimer.restart()
        wpReloadTimer.restart()
    }

    function activateItem(actionName) {
        if (activeMode === "ask") { runAsk(); return }
        if (activeMode === "shell") { runShellCmd(); return }
        if (activeMode === "grab") { runGrabAsk(); return }

        if (activeMode === "detect" && detectedInfo) {
            spawnCmd(["wl-copy", detectedInfo.copyText || ""])
            calcCopied = true
            copiedResetTimer.restart()
            return
        }

        if (activeMode === "note" && actionName === "inbox") {
            saveQuickNote(activeFilter)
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

        if (it.inboxText) {
            saveQuickNote(it.inboxText)
            return
        }

        if (activeMode === "gg") {
            if (it.ggEmailId) openGgEmail(it.ggEmailId)
            else if (it.ggFile) downloadGgFile(it.ggFile.id, it.ggFile.name, it.ggFile.mimeType)
            return
        }

        if (activeMode === "brief" && it.briefUrl) {
            closeDock()
            spawnCmd(["xdg-open", it.briefUrl])
            return
        }

        if (it.toplevel) {
            var addr = String(it.toplevel.address || "")
            if (addr && addr.indexOf("0x") !== 0) addr = "0x" + addr
            if (actionName === "delete") {
                if (addr) {
                    if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.window.close({ window = 'address:" + addr + "' })")
                    else Hyprland.dispatch("closewindow address:" + addr)
                }
                return
            }
            closeDock()
            if (addr) {
                if (Hyprland.usingLua) Hyprland.dispatch("hl.dsp.focus({ window = 'address:" + addr + "' })")
                else Hyprland.dispatch("focuswindow address:" + addr)
            } else if (it.toplevel.wayland) it.toplevel.wayland.activate()
            return
        }

        if (activeMode === "vs" && it.info) {
            closeDock()
            spawnCmd(["code", "--profile", it.info])
            return
        }

        if (activeMode === "cb" && it.rawItem) {
            var fp = String(it.rawItem.filePath || "")
            if (actionName === "open") {
                if (fp !== "" && fp !== "null") {
                    spawnCmd(["python3", dockScope.rigBin + "/smart-open", String(it.copyPath || fp)])
                } else {
                    var val = String(it.rawItem.value || "")
                    if (val.length > 65536 && it.rawItem.recorded) {
                        spawnCmd(["python3", dockScope.rigBin + "/smart-open", "--clipse-recorded", String(it.rawItem.recorded)])
                    } else {
                        spawnCmd(["python3", dockScope.rigBin + "/smart-open", "--", val])
                    }
                }
                closeDock()
                return
            }
            if (fp !== "" && fp !== "null") {
                if (actionName === "copy_path") {
                    spawnCmd(["wl-copy", String(it.copyPath || fp)])
                } else {
                    spawnCmd(["/bin/sh", "-c", "wl-copy < " + JSON.stringify(fp)])
                }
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
                    ? ["env", "HOME=" + dockScope.homeDir + "/.local/share/ask-home", "agy", "conversations", "clean", "--yes", ag.id]
                    : ["agy", "conversations", "clean", "--yes", ag.id]
                spawnCmd(delCmd)
                agyReloadTimer.restart()
                return
            }
            var agyTitle = ag.title || ag.label || ""
            var agyTail = (ag.id !== "__new__" && agyTitle)
                ? ["agy", "agentview", agyTitle]
                : ["agy", "agentview"]
            var launchCmd = ag.source === "ask"
                ? ["ghostty", "--working-directory=" + ag.cwd, "-e", "env", "HOME=" + dockScope.homeDir + "/.local/share/ask-home"].concat(agyTail)
                : ["ghostty", "--working-directory=" + ag.cwd, "-e"].concat(agyTail)
            closeDock()
            spawnCmd(launchCmd)
            return
        }

        if (it.wsName) {
            var subcmd = actionName === "gh" ? "gh" : "open"
            closeDock()
            spawnCmd(["python3", dockScope.rigBin + "/workset", subcmd, it.wsName])
            return
        }

        if (it.noteName) {
            closeDock()
            spawnCmd(["xdg-open", "obsidian://open?vault=notes&file=raw%2F" + encodeURIComponent(it.noteName)])
            return
        }

        if (activeMode === "theme") {
            if (themeTabIdx === 1) {
                if (actionName === "fav") {
                    runWpAction("fav", it.wpPath)
                    return
                }
                if (it.wpAction === "set" && it.wpPath) runWpAction("set", it.wpPath)
                return
            }
            if (it.themeAction === "use" && it.slug) runThemeAction("use", it.slug)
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
            if (it.cmdObj.cmd === "/grab") {
                startGrabCapture()
            } else if (it.cmdObj.instant) {
                runInstantSlash(it.cmdObj.cmd)
            } else {
                query = it.cmdObj.cmd + (it.cmdObj.needsArg ? " " : "")
                selectedIndex = 0
                dockInput.forceActiveFocus()
            }
        }
    }

    function activateAgyShortcut(keyStr) {
        if (activeMode !== "agy") return false
        var list = items
        for (var i = 0; i < list.length; i++) {
            if (list[i].shortcutKey === keyStr) {
                selectedIndex = i
                activateItem("select")
                return true
            }
        }
        return false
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
        onTriggered: dockScope.spawnCmd(["python3", dockScope.rigBin + "/wallpaper-rotate", "tick"])
    }

    Timer {
        id: themeCycleTimer
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: dockScope.spawnCmd(["python3", dockScope.rigBin + "/aurora-theme", "cycle", "tick"])
    }

    Timer {
        id: themeReloadTimer
        interval: 350
        onTriggered: {
            themeProc.running = true
            themeCycleProc.running = true
        }
    }

    Timer {
        id: wpReloadTimer
        interval: 150
        onTriggered: wpProc.running = true
    }

    // Bottom edge trigger strip on every monitor
    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData
            visible: !dockScope.open
            anchors { bottom: true }
            implicitWidth: Math.round(commandBar.width * 1.2)
            implicitHeight: 4
            exclusionMode: ExclusionMode.Ignore
            aboveWindows: true
            color: "transparent"

            Timer {
                id: triggerDwell
                interval: 55
                onTriggered: dockScope.openDock("", true, modelData)
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: triggerDwell.start()
                onExited: triggerDwell.stop()
            }
        }
    }

    // Floating command dock window (bottomScreen on edge-hover, focusedScreen on SUPER + /)
    PanelWindow {
        id: dockWin
        screen: dockScope.targetScreen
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

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "vs"
                    visible: active
                    sourceComponent: DockVsGrid { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "ask" || dockScope.activeMode === "shell"
                    visible: active
                    sourceComponent: DockAskPanel { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "math"
                    visible: active
                    sourceComponent: DockMathPanel { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "grab"
                    visible: active
                    sourceComponent: DockGrabPanel { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "detect"
                    visible: active
                    sourceComponent: DockDetectorCard { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.activeMode === "gg"
                    visible: active
                    sourceComponent: DockGooglePanel { dock: dockScope }
                }

                Loader {
                    anchors.fill: parent
                    active: dockScope.usesListPanel
                    visible: active
                    sourceComponent: DockListPanel { dock: dockScope }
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

                    Rectangle {
                        implicitWidth: modeBadgeLbl.implicitWidth + 16
                        implicitHeight: 28
                        radius: Theme.radiusPill
                        color: Theme.bgElevated
                        border.width: 1
                        border.color: (dockScope.activeMode === "detect" && dockScope.detectedInfo)
                            ? Theme.accent(dockScope.detectedInfo.accent)
                            : Theme.borderSubtle

                        Text {
                            id: modeBadgeLbl
                            anchors.centerIn: parent
                            text: {
                                if (dockScope.activeMode === "detect" && dockScope.detectedInfo) return dockScope.detectedInfo.badge
                                if (dockScope.activeMode === "grab") return "󰩭 grab"
                                if (dockScope.activeMode === "vs") return "󰨞 vs"
                                if (dockScope.activeMode === "cb") return "󰅌 clipboard"
                                if (dockScope.activeMode === "agy") return "󰚩 agy"
                                if (dockScope.activeMode === "ask") return "󰭹 ask"
                                if (dockScope.activeMode === "math") return "󰃬 math"
                                if (dockScope.activeMode === "brief") return "󰖟 brief"
                                if (dockScope.activeMode === "gg") return "󰊭 gg"
                                if (dockScope.activeMode === "win") return "󰖲 win"
                                if (dockScope.activeMode === "shell") return "󰆍 sh"
                                if (dockScope.activeMode === "ws") return "󰉋 ws"
                                if (dockScope.activeMode === "note") return "󰠮 note"
                                if (dockScope.activeMode === "theme") return "󰏘 theme"
                                if (dockScope.activeMode === "apps") return "# app"
                                if (dockScope.activeMode === "calc") return "= math"
                                return "󰘳 cmd"
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                            font.bold: true
                            color: (dockScope.activeMode === "detect" && dockScope.detectedInfo)
                                ? Theme.accent(dockScope.detectedInfo.accent)
                                : Theme.textPrimary
                        }
                    }

                    TextInput {
                        id: dockInput
                        Layout.fillWidth: true
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: Theme.textPrimary
                        text: dockScope.commandVerb !== "" ? dockScope.activeFilter : dockScope.query
                        onTextEdited: {
                            var verb = dockScope.commandVerb
                            if (verb !== "") {
                                dockScope.query = text !== "" ? (verb + " " + text) : verb
                            } else {
                                dockScope.query = text
                            }
                            dockScope.selectedIndex = 0
                        }

                        Keys.onEscapePressed: dockScope.closeDock()
                        Keys.onReturnPressed: (ev) => {
                            if ((ev.modifiers & Qt.ControlModifier) && dockScope.activeMode === "note") {
                                dockScope.activateItem("inbox")
                            } else {
                                dockScope.activateItem("select")
                            }
                        }
                        Keys.onUpPressed: (ev) => {
                            var isCbGrid = dockScope.activeMode === "cb" && dockScope.cbTabIdx === 0
                            var isWpGrid = dockScope.activeMode === "theme" && dockScope.themeTabIdx === 1
                            var step = dockScope.activeMode === "vs" ? dockScope.tileColumns : (isCbGrid ? 2 : (isWpGrid ? 3 : 1))
                            dockScope.selectedIndex = Math.max(0, dockScope.selectedIndex - step)
                            ev.accepted = true
                        }
                        Keys.onDownPressed: (ev) => {
                            var isCbGrid = dockScope.activeMode === "cb" && dockScope.cbTabIdx === 0
                            var isWpGrid = dockScope.activeMode === "theme" && dockScope.themeTabIdx === 1
                            var step = dockScope.activeMode === "vs" ? dockScope.tileColumns : (isCbGrid ? 2 : (isWpGrid ? 3 : 1))
                            dockScope.selectedIndex = Math.min(Math.max(0, dockScope.items.length - 1), dockScope.selectedIndex + step)
                            ev.accepted = true
                        }
                        Keys.onLeftPressed: (ev) => {
                            var isCbGrid = dockScope.activeMode === "cb" && dockScope.cbTabIdx === 0
                            var isWpGrid = dockScope.activeMode === "theme" && dockScope.themeTabIdx === 1
                            if ((isCbGrid || isWpGrid) && dockScope.activeFilter === "") {
                                dockScope.selectedIndex = Math.max(0, dockScope.selectedIndex - 1)
                                ev.accepted = true
                            } else if (dockScope.activeMode === "vs" && dockInput.cursorPosition === 0) {
                                dockScope.selectedIndex = Math.max(0, dockScope.selectedIndex - 1)
                                ev.accepted = true
                            }
                        }
                        Keys.onRightPressed: (ev) => {
                            var isCbGrid = dockScope.activeMode === "cb" && dockScope.cbTabIdx === 0
                            var isWpGrid = dockScope.activeMode === "theme" && dockScope.themeTabIdx === 1
                            if ((isCbGrid || isWpGrid) && dockScope.activeFilter === "") {
                                dockScope.selectedIndex = Math.min(Math.max(0, dockScope.items.length - 1), dockScope.selectedIndex + 1)
                                ev.accepted = true
                            } else if (dockScope.activeMode === "vs" && dockInput.cursorPosition === dockInput.text.length) {
                                dockScope.selectedIndex = Math.min(Math.max(0, dockScope.items.length - 1), dockScope.selectedIndex + 1)
                                ev.accepted = true
                            }
                        }
                        Keys.onTabPressed: (ev) => {
                            if (dockScope.activeMode === "idle") {
                                dockScope.query = "/vs"
                                ev.accepted = true
                            } else if (dockScope.activeMode === "vs" && dockScope.activeFilter === "") {
                                dockScope.query = "/clipboard"
                                ev.accepted = true
                            } else if (dockScope.activeMode === "cb") {
                                dockScope.cbTabIdx = (dockScope.cbTabIdx + 1) % 2
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                            } else if (dockScope.activeMode === "gg") {
                                dockScope.ggEmailBody = ""
                                dockScope.ggEmailSubject = ""
                                dockScope.ggEmailUrl = ""
                                dockScope.ggTabIdx = (dockScope.ggTabIdx + 1) % 2
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                            } else if (dockScope.activeMode === "agy") {
                                dockScope.agyTabIdx = (dockScope.agyTabIdx + 1) % 2
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                            } else if (dockScope.activeMode === "theme") {
                                dockScope.themeTabIdx = (dockScope.themeTabIdx + 1) % 2
                                dockScope.selectedIndex = 0
                                if (dockScope.themeTabIdx === 1) wpProc.running = true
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
                            if (ev.key === Qt.Key_Backspace && dockScope.commandVerb !== "" && dockInput.text === "") {
                                dockScope.query = ""
                                dockScope.selectedIndex = 0
                                ev.accepted = true
                                return
                            }
                            if (dockScope.activeMode === "cb" && ev.key === Qt.Key_O && dockScope.items.length > 0
                                && (((ev.modifiers & (Qt.ControlModifier | Qt.AltModifier)) !== 0)
                                    || ((ev.modifiers === Qt.NoModifier) && dockScope.activeFilter === ""))) {
                                dockScope.activateItem("open")
                                ev.accepted = true
                                return
                            }
                            if (dockScope.activeMode === "cb" && dockScope.cbTabIdx === 0
                                && dockScope.activeFilter === ""
                                && (ev.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) === 0) {
                                if (ev.key === Qt.Key_C && dockScope.items.length > 0) {
                                    dockScope.activateItem((ev.modifiers & Qt.ShiftModifier) ? "copy_path" : "select")
                                    ev.accepted = true
                                    return
                                }
                                if (ev.text && ev.text.length === 1 && ev.key !== Qt.Key_Return && ev.key !== Qt.Key_Enter && ev.key !== Qt.Key_Escape && ev.key !== Qt.Key_Tab && ev.key !== Qt.Key_Backtab) {
                                    dockScope.query = ev.text
                                    dockScope.selectedIndex = 0
                                    dockInput.cursorPosition = dockInput.text.length
                                    ev.accepted = true
                                    return
                                }
                            }
                            if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_Z && dockScope.activeMode === "math") {
                                dockScope.mathUndo()
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.ControlModifier) && ev.key === Qt.Key_L && dockScope.activeMode === "math") {
                                dockScope.mathClear()
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_D && (dockScope.activeMode === "agy" || dockScope.activeMode === "win" || dockScope.activeMode === "search")) {
                                dockScope.activateItem("delete")
                                ev.accepted = true
                            } else if ((ev.modifiers & Qt.AltModifier) && ev.key === Qt.Key_G && (dockScope.activeMode === "ws" || dockScope.activeMode === "search")) {
                                dockScope.activateItem("gh")
                                ev.accepted = true
                            } else if (dockScope.activeMode === "agy"
                                       && ev.key >= Qt.Key_0 && ev.key <= Qt.Key_9
                                       && (((ev.modifiers & (Qt.ControlModifier | Qt.AltModifier)) !== 0)
                                           || ((ev.modifiers === Qt.NoModifier) && dockScope.activeFilter === ""))) {
                                if (dockScope.activateAgyShortcut(String(ev.key - Qt.Key_0))) {
                                    ev.accepted = true
                                }
                            }
                        }

                        Text {
                            anchors.fill: parent
                            text: dockScope.noteSavedMsg !== ""
                                ? dockScope.noteSavedMsg
                                : "Type anything (apps, win, ws, notes, JWT, #hex, epoch) or /grab /vs /ask..."
                            font.family: Theme.fontFamily
                            font.pixelSize: 13
                            color: dockScope.noteSavedMsg !== "" ? Theme.mint : Theme.textMuted
                            elide: Text.ElideRight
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
