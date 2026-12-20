import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../components"
import ".."

PopoverWindow {
    id: root
    panelWidth: 392
    panelHeight: Math.min(540, contentCol.implicitHeight + 28)

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string fetchScript: homeDir + "/code/projects/rig/configs/bin/briefing-fetch"

    property string activeSource: "all"
    property var feedItems: []
    property var feedErrors: []
    property int unreadCount: 0
    property var unreadBySource: ({ arch: 0, deepmind: 0, poe2: 0 })
    property bool loading: false
    property bool initialized: false
    property int selectedIndex: 0
    property bool keyboardNav: false
    property string pendingMarkUrl: ""
    property bool pendingMarkAll: false

    signal toggleRequested()

    readonly property var visibleItems: {
        if (activeSource === "all") return feedItems
        const out = []
        for (let i = 0; i < feedItems.length; i++) {
            if (feedItems[i] && feedItems[i].sourceId === activeSource) {
                out.push(feedItems[i])
            }
        }
        return out
    }

    readonly property string visibleError: {
        if (!feedErrors || feedErrors.length === 0) return ""
        if (activeSource === "all") {
            return feedItems.length === 0 ? String(feedErrors[0] || "") : ""
        }
        if (visibleItems.length > 0) return ""
        const prefix = sourceLabelFor(activeSource) + ":"
        for (let i = 0; i < feedErrors.length; i++) {
            const err = String(feedErrors[i] || "")
            if (err.indexOf(prefix) === 0) return err
        }
        return ""
    }

    function sourceLabelFor(sid) {
        if (sid === "arch") return "Arch"
        if (sid === "deepmind") return "DeepMind"
        if (sid === "poe2") return "PoE 2"
        return "All"
    }

    function sourceAccent(sid) {
        if (sid === "arch") return Theme.cyan
        if (sid === "deepmind") return Theme.mint
        return Theme.amber
    }

    function sourceUnreadCount(sid) {
        if (sid === "all") return root.unreadCount
        if (root.unreadBySource && root.unreadBySource[sid] !== undefined) {
            return root.unreadBySource[sid]
        }
        return 0
    }

    function restoreScroll(prevY) {
        Qt.callLater(function() {
            const maxY = Math.max(0, feedList.contentHeight - feedList.height)
            feedList.contentY = Math.min(prevY, maxY)
        })
    }

    function applyPayload(parsed, preserveScroll) {
        if (!parsed || typeof parsed !== "object") return
        const prevY = preserveScroll ? feedList.contentY : 0
        root.feedItems = Array.isArray(parsed.items) ? parsed.items : []
        root.feedErrors = Array.isArray(parsed.errors) ? parsed.errors : []
        root.unreadCount = typeof parsed.unreadCount === "number" ? parsed.unreadCount : 0
        root.unreadBySource = (parsed.unreadBySource && typeof parsed.unreadBySource === "object")
            ? parsed.unreadBySource
            : ({ arch: 0, deepmind: 0, poe2: 0 })
        root.initialized = true
        if (root.selectedIndex >= root.visibleItems.length) {
            root.selectedIndex = Math.max(0, root.visibleItems.length - 1)
        }
        if (preserveScroll && prevY > 0) {
            restoreScroll(prevY)
        }
    }

    function refresh(force) {
        if (fetchProc.running) return
        loading = true
        fetchProc.command = ["python3", root.fetchScript].concat(force ? ["--force"] : [])
        fetchProc.running = true
    }

    function flushPendingMark() {
        if (markProc.running) return
        if (pendingMarkAll) {
            pendingMarkAll = false
            pendingMarkUrl = ""
            markProc.command = ["python3", root.fetchScript, "--mark-all-read"]
            markProc.running = true
        } else if (pendingMarkUrl !== "") {
            const url = pendingMarkUrl
            pendingMarkUrl = ""
            markProc.command = ["python3", root.fetchScript, "--mark-read", url]
            markProc.running = true
        }
    }

    function markRead(url) {
        if (!url) return
        const prevY = feedList.contentY
        const nextItems = []
        let nextUnread = 0
        const nextBySource = { arch: 0, deepmind: 0, poe2: 0 }
        for (let i = 0; i < feedItems.length; i++) {
            const it = feedItems[i]
            const copy = Object.assign({}, it)
            if (copy.url === url) copy.seen = true
            nextItems.push(copy)
            if (!copy.seen) {
                nextUnread += 1
                if (copy.sourceId) {
                    nextBySource[copy.sourceId] = (nextBySource[copy.sourceId] || 0) + 1
                }
            }
        }
        feedItems = nextItems
        unreadCount = nextUnread
        unreadBySource = nextBySource
        if (prevY > 0) restoreScroll(prevY)

        if (markProc.running) {
            pendingMarkUrl = url
            return
        }
        markProc.command = ["python3", root.fetchScript, "--mark-read", url]
        markProc.running = true
    }

    function markAllRead() {
        const prevY = feedList.contentY
        const nextItems = []
        for (let i = 0; i < feedItems.length; i++) {
            const copy = Object.assign({}, feedItems[i])
            copy.seen = true
            nextItems.push(copy)
        }
        feedItems = nextItems
        unreadCount = 0
        unreadBySource = { arch: 0, deepmind: 0, poe2: 0 }
        if (prevY > 0) restoreScroll(prevY)

        if (markProc.running) {
            pendingMarkAll = true
            pendingMarkUrl = ""
            return
        }
        markProc.command = ["python3", root.fetchScript, "--mark-all-read"]
        markProc.running = true
    }

    function openItem(item) {
        if (!item || !item.url) return
        Quickshell.execDetached(["xdg-open", item.url])
        if (!item.seen) markRead(item.url)
    }

    function selectSource(sourceId) {
        activeSource = sourceId
        selectedIndex = 0
        keyboardNav = false
        feedList.positionViewAtBeginning()
    }

    function cycleSource(dir) {
        const order = ["all", "arch", "deepmind", "poe2"]
        let idx = order.indexOf(activeSource)
        if (idx < 0) idx = 0
        selectSource(order[(idx + dir + order.length) % order.length])
    }

    function moveSelection(delta) {
        const count = visibleItems.length
        if (count <= 0) return
        if (!keyboardNav) {
            keyboardNav = true
            selectedIndex = delta > 0 ? 0 : count - 1
        } else {
            selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta))
        }
        feedList.positionViewAtIndex(selectedIndex, ListView.Contain)
    }

    IpcHandler {
        target: "briefing"
        function toggle(): void { root.toggleRequested() }
    }

    onOpenChanged: {
        if (open) {
            keyboardNav = false
            selectedIndex = 0
            if (!initialized || feedItems.length === 0) refresh(false)
            Qt.callLater(function() {
                if (root.open) contentCol.forceActiveFocus()
            })
        }
    }

    Timer {
        interval: 900000
        running: true
        repeat: true
        onTriggered: root.refresh(false)
    }

    Component.onCompleted: refresh(false)

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false
                const raw = this.text.trim()
                if (raw !== "") {
                    try {
                        root.applyPayload(JSON.parse(raw), true)
                    } catch (e) {
                        root.initialized = true
                    }
                } else {
                    root.initialized = true
                }
            }
        }
        onRunningChanged: {
            if (!running && root.loading) {
                root.loading = false
                root.initialized = true
            }
        }
    }

    Process {
        id: markProc
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim()
                if (raw !== "") {
                    try {
                        root.applyPayload(JSON.parse(raw), true)
                    } catch (e) {}
                }
                root.flushPendingMark()
            }
        }
        onRunningChanged: {
            if (!running) root.flushPendingMark()
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        ColumnLayout {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 12
            focus: true

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    root.dismissed()
                    event.accepted = true
                } else if (event.key === Qt.Key_Tab) {
                    root.cycleSource(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Backtab) {
                    root.cycleSource(-1)
                    event.accepted = true
                } else if (event.key === Qt.Key_J || event.key === Qt.Key_Down) {
                    root.moveSelection(1)
                    event.accepted = true
                } else if (event.key === Qt.Key_K || event.key === Qt.Key_Up) {
                    root.moveSelection(-1)
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.keyboardNav && root.selectedIndex >= 0 && root.selectedIndex < root.visibleItems.length) {
                        root.openItem(root.visibleItems[root.selectedIndex])
                    }
                    event.accepted = true
                } else if (event.key === Qt.Key_R) {
                    root.refresh(true)
                    event.accepted = true
                }
            }

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰖟"
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                    color: Theme.cyan
                }

                Text {
                    text: "Briefing"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    font.bold: true
                    color: Theme.textPrimary
                }

                Text {
                    visible: root.unreadCount > 0
                    text: root.unreadCount + " unread"
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    color: Theme.cyan
                    opacity: 0.78
                }

                Item {
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.unreadCount > 0
                    implicitWidth: markAllLbl.implicitWidth + 12
                    implicitHeight: 24
                    radius: 6
                    color: markAllMouse.containsMouse ? Theme.bgHover : "transparent"

                    Text {
                        id: markAllLbl
                        anchors.centerIn: parent
                        text: "Mark all read"
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        color: markAllMouse.containsMouse ? Theme.textPrimary : Theme.textMuted
                    }

                    MouseArea {
                        id: markAllMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.markAllRead()
                    }
                }

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 6
                    color: refreshMouse.containsMouse ? Theme.bgHover : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "󰑐"
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        color: root.loading ? Theme.cyan : Theme.textMuted
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.refresh(true)
                    }
                }
            }

            // Flat Segmented Source Tabs
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 28
                radius: 6
                color: Theme.bgElevated
                border.width: 1
                border.color: Theme.borderSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 2
                    spacing: 2

                    Repeater {
                        model: [
                            { id: "all", label: "All" },
                            { id: "arch", label: "Arch" },
                            { id: "deepmind", label: "DeepMind" },
                            { id: "poe2", label: "PoE 2" }
                        ]

                        delegate: Rectangle {
                            id: sourceTab
                            required property var modelData
                            readonly property bool active: root.activeSource === sourceTab.modelData.id
                            readonly property bool hasUnread: sourceTab.modelData.id !== "all"
                                && root.sourceUnreadCount(sourceTab.modelData.id) > 0

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 4
                            color: sourceTab.active ? Theme.bgHover : (tabMouse.containsMouse ? Theme.bgHoverSubtle : "transparent")

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    text: sourceTab.modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: sourceTab.active
                                    color: sourceTab.active ? Theme.cyan : Theme.textMuted
                                }

                                Rectangle {
                                    visible: sourceTab.hasUnread
                                    width: 4
                                    height: 4
                                    radius: 2
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.sourceAccent(sourceTab.modelData.id)
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectSource(sourceTab.modelData.id)
                            }
                        }
                    }
                }
            }

            // Initial loading state
            Text {
                visible: !root.initialized && root.feedItems.length === 0
                text: "Loading feeds…"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }

            // Error state (all-failed or active-source failed)
            Text {
                visible: root.initialized && root.visibleError !== ""
                text: root.visibleError
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.coral
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }

            // Empty filter state
            Text {
                visible: root.initialized && root.visibleItems.length === 0 && root.visibleError === ""
                text: "No items"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.textMuted
                Layout.fillWidth: true
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }

            // Clipped Feed List with Hairline Dividers
            ListView {
                id: feedList
                visible: root.visibleItems.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: root.visibleItems.length > 0
                    ? Math.min(380, Math.max(56, contentHeight))
                    : 0
                clip: true
                cacheBuffer: 1200
                spacing: 0
                boundsBehavior: Flickable.StopAtBounds
                model: root.visibleItems
                opacity: root.loading ? 0.55 : 1.0

                Behavior on opacity {
                    NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                }

                delegate: Item {
                    id: feedRow
                    required property var modelData
                    required property int index

                    readonly property bool isSeen: Boolean(feedRow.modelData && feedRow.modelData.seen)
                    readonly property bool highlighted: root.keyboardNav
                        ? (root.selectedIndex === feedRow.index)
                        : rowMouse.containsMouse
                    readonly property string summaryLine: {
                        const summary = (feedRow.modelData && feedRow.modelData.summary) ? feedRow.modelData.summary : ""
                        if (root.activeSource === "all") {
                            const label = (feedRow.modelData && feedRow.modelData.sourceLabel) ? feedRow.modelData.sourceLabel : ""
                            return summary !== "" ? (label + " · " + summary) : label
                        }
                        return summary
                    }

                    width: feedList.width
                    implicitHeight: rowBody.implicitHeight + 16

                    Rectangle {
                        visible: feedRow.index > 0
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 1
                        color: Theme.divider
                    }

                    Rectangle {
                        id: highlightRect
                        anchors.fill: parent
                        anchors.topMargin: feedRow.index > 0 ? 3 : 2
                        anchors.bottomMargin: 2
                        anchors.rightMargin: feedList.contentHeight > feedList.height ? 6 : 0
                        radius: 6
                        color: feedRow.highlighted ? Theme.bgHover : "transparent"
                    }

                    RowLayout {
                        id: rowBody
                        anchors.left: highlightRect.left
                        anchors.right: highlightRect.right
                        anchors.verticalCenter: highlightRect.verticalCenter
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 8

                        // Unread indicator gutter (keeps read and unread titles aligned)
                        Item {
                            implicitWidth: 4
                            implicitHeight: 16
                            Layout.alignment: Qt.AlignTop

                            Rectangle {
                                visible: !feedRow.isSeen
                                width: 4
                                height: 4
                                radius: 2
                                anchors.centerIn: parent
                                color: root.sourceAccent(feedRow.modelData ? feedRow.modelData.sourceId : "")
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8

                                Text {
                                    text: (feedRow.modelData && feedRow.modelData.title) ? feedRow.modelData.title : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.bold: !feedRow.isSeen
                                    color: Theme.textPrimary
                                    opacity: feedRow.isSeen ? 0.55 : 1.0
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: (feedRow.modelData && feedRow.modelData.date) ? feedRow.modelData.date : ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    color: Theme.textMuted
                                    opacity: feedRow.isSeen ? 0.78 : 1.0
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: 1
                                }
                            }

                            Text {
                                visible: feedRow.summaryLine !== ""
                                text: feedRow.summaryLine
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                color: Theme.textMuted
                                opacity: feedRow.isSeen ? 0.78 : 1.0
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                Layout.fillWidth: true
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        property real lastX: -1
                        property real lastY: -1
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            lastX = mouseX
                            lastY = mouseY
                            if (!root.keyboardNav) {
                                root.selectedIndex = feedRow.index
                            }
                        }
                        onPositionChanged: (mouse) => {
                            if (root.keyboardNav && (Math.abs(mouse.x - lastX) > 2 || Math.abs(mouse.y - lastY) > 2)) {
                                root.keyboardNav = false
                                root.selectedIndex = feedRow.index
                            }
                            lastX = mouse.x
                            lastY = mouse.y
                        }
                        onClicked: root.openItem(feedRow.modelData)
                    }
                }

                // Minimal scroll affordance when list overflows 380px cap
                Rectangle {
                    visible: feedList.contentHeight > feedList.height && feedList.height > 0
                    anchors.right: parent.right
                    width: 2
                    radius: 1
                    y: Math.max(0, Math.min(feedList.height - height, feedList.visibleArea.yPosition * feedList.height))
                    height: Math.max(24, Math.min(feedList.height, feedList.visibleArea.heightRatio * feedList.height))
                    color: Theme.borderSubtle
                    opacity: feedList.moving ? 0.9 : 0.45

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                    }
                }
            }
        }
    }
}
