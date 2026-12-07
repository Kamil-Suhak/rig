import Quickshell

ShellRoot {
    Bar {
        id: bar
        notifDnd: notifs.dnd
        notifCount: notifs.unreadCount
        onActivePopoverChanged: {
            if (activePopover !== "") notifs.drawerOpen = false
        }
        onToggleNotifDrawer: {
            bar.activePopover = ""
            notifs.drawerOpen = !notifs.drawerOpen
        }
    }
    Osd { id: osd }
    Notifications { id: notifs }
    Launcher { id: launcher }
    CommandDock {
        id: commandDock
        onOpenMath: { mathPad.open = true }
        onOpenBriefing: { bar.togglePopover("briefing") }
        onOpenLock: { lockScreen.locked = true }
        onOpenOverview: { overview.open = true }
        onOpenBarPopover: (n) => { bar.togglePopover(n) }
    }
    MathScratchpad { id: mathPad }
    LockScreen { id: lockScreen }
    PolkitOverlay {}
    Overview { id: overview }
    AltTabSwitcher {}
    KeybindsOverlay {}
    HotCorners {
        onTopLeftTriggered: { overview.open = !overview.open }
    }
}
