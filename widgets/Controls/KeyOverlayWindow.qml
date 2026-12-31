pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Common
import Yasb.Themes
import "../Shared"

// Floating bottom-center click-through Key Overlay window for showcases & streaming.
// - Never steals focus (Qt.WindowDoesNotAcceptFocus)
// - 100% click-through (Qt.WindowTransparentForInput)
// - Releases graphics memory when hidden (PopupWindow)
// - Runs key_overlay.py ONLY while enabled is true
PopupWindow {
    id: keyWin

    required property PondStyle style
    required property Theme theme
    required property rect area

    property bool overlayEnabled: false
    property string overlaySize: "medium"       // "small" | "medium" | "large"
    property string overlayShape: "rounded"     // "rounded" | "pill" | "keycap" | "sharp"
    property string overlayMode: "all"          // "all" | "shortcuts"
    property int durationMs: 2000               // 1200 | 2000 | 3500
    property int bottomOffset: 44               // 20 | 44 | 76
    property bool accentModifiers: true
    property bool showRepeatCount: true
    property bool highContrast: true
    property bool showMouse: true

    property var displayKeys: []
    property bool displayIsCombo: true
    property int repeatCount: 1
    property string lastSignature: ""
    property real lastEventTs: 0
    property bool hasHeldModifier: false
    property bool hasHeldMouse: false
    property bool lastWasModifierOnly: false
    property int pulseSeq: 0
    property bool overlayShown: false

    readonly property real maxWinWidth: Math.min(Math.max(360, area.width - 32), 760)
    readonly property real maxWinHeight: 112

    width: Math.round(maxWinWidth)
    height: Math.round(maxWinHeight)
    x: Math.round(area.x + (area.width - width) / 2)
    y: Math.round(area.y + area.height - height - bottomOffset)

    color: "transparent"
    flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        | Qt.NoDropShadowWindowHint | Qt.WindowDoesNotAcceptFocus
        | Qt.WindowTransparentForInput

    function scriptPath(): string {
        let p = Qt.resolvedUrl("key_overlay.py").toString()
        if (p.startsWith("file:///"))
            p = p.slice(8)
        else if (p.startsWith("file://"))
            p = p.slice(7)
        return decodeURIComponent(p).replace(/\//g, "\\")
    }

    function syncHookState() {
        if (overlayEnabled) {
            retryTimer.stop()
            if (!keyHookProc.running)
                keyHookProc.run()
        } else {
            retryTimer.stop()
            hideDelayTimer.stop()
            holdSafetyTimer.stop()
            hasHeldModifier = false
            hasHeldMouse = false
            overlayShown = false
            displayKeys = []
            repeatCount = 1
            lastSignature = ""
            if (keyHookProc.running)
                keyHookProc.kill()
            hide()
        }
    }

    onOverlayEnabledChanged: syncHookState()
    Component.onCompleted: syncHookState()

    function revealOverlay() {
        if (!overlayEnabled || displayKeys.length === 0)
            return
        if (!visible)
            show()
        overlayShown = true
    }

    function extractMods(ev: var): var {
        if (!ev)
            return []
        if (typeof ev.modsStr === "string") {
            if (ev.modsStr.length === 0)
                return []
            return ev.modsStr.split("+").filter(s => s.length > 0)
        }
        const m = ev.mods
        if (m && typeof m.length === "number") {
            const out = []
            for (let i = 0; i < m.length; i++) {
                const s = String(m[i] || "")
                if (s.length > 0)
                    out.push(s)
            }
            return out
        }
        return []
    }

    function handleKeyEvent(ev: var) {
        if (!overlayEnabled || !ev || typeof ev !== "object")
            return
        const kind = String(ev.event || "")
        const now = Date.now()

        if (kind === "mod_down") {
            const mods = extractMods(ev)
            if (mods.length === 0)
                return
            hasHeldModifier = true
            lastWasModifierOnly = true
            displayKeys = mods.map(m => ({ label: String(m), isModifier: true }))
            displayIsCombo = true
            repeatCount = 1
            lastSignature = mods.join("+")
            lastEventTs = now
            pulseSeq += 1
            hideDelayTimer.stop()
            holdSafetyTimer.restart()
            revealOverlay()
            return
        }

        if (kind === "up") {
            const mods = extractMods(ev)
            const heldM = Number(ev.heldMouseCount || 0)
            hasHeldMouse = heldM > 0
            if (mods.length === 0 && !hasHeldMouse) {
                hasHeldModifier = false
                holdSafetyTimer.stop()
                if (overlayShown && !hideDelayTimer.running) {
                    hideDelayTimer.interval = lastWasModifierOnly
                        ? Math.min(durationMs, 900)
                        : durationMs
                    hideDelayTimer.restart()
                }
            }
            return
        }

        if (kind === "mouse") {
            if (!showMouse)
                return
            const action = String(ev.action || "")
            const mouseId = String(ev.mouseId || "")
            const keyLabel = String(ev.key || "")
            const mods = extractMods(ev)
            const heldM = Number(ev.heldMouseCount || 0)

            if (action === "up") {
                hasHeldMouse = heldM > 0
                if (!hasHeldMouse && mods.length === 0) {
                    holdSafetyTimer.stop()
                    if (overlayShown && !hideDelayTimer.running) {
                        hideDelayTimer.interval = durationMs
                        hideDelayTimer.restart()
                    }
                }
                return
            }

            if (mouseId === "" || keyLabel === "")
                return

            if (overlayMode === "shortcuts" && mods.length === 0) {
                if (lastWasModifierOnly && overlayShown) {
                    hideDelayTimer.interval = 280
                    hideDelayTimer.restart()
                }
                return
            }

            lastWasModifierOnly = false
            const isCombo = mods.length > 0
            const sig = isCombo ? `${mods.join("+")}+mouse:${mouseId}` : `mouse:${mouseId}`
            const dt = now - lastEventTs
            const repeatWindow = action === "wheel" ? Math.max(durationMs, 1400) : 850

            if (sig === lastSignature && dt < repeatWindow && overlayShown && displayIsCombo === isCombo) {
                repeatCount = Math.min(99, repeatCount + 1)
            } else {
                const items = []
                for (let i = 0; i < mods.length; i++)
                    items.push({ label: String(mods[i]), isModifier: true })
                items.push({ label: keyLabel, isModifier: false, mouseId: mouseId })
                displayKeys = items
                displayIsCombo = isCombo
                repeatCount = 1
                lastSignature = sig
            }

            lastEventTs = now
            pulseSeq += 1
            revealOverlay()

            if (action === "down") {
                hasHeldMouse = true
                hideDelayTimer.stop()
                holdSafetyTimer.restart()
            } else {
                if (!hasHeldMouse) {
                    holdSafetyTimer.stop()
                    hideDelayTimer.interval = durationMs
                    hideDelayTimer.restart()
                }
            }
            return
        }

        if (kind !== "key")
            return

        const mods = extractMods(ev)
        const keyLabel = String(ev.key || "")
        if (keyLabel === "")
            return

        const isShortcut = !!ev.isShortcut
        const isSpecial = !!ev.isSpecial
        if (overlayMode === "shortcuts" && !isShortcut) {
            // If user only pressed a bare letter in shortcuts mode, fade any lingering modifier
            if (lastWasModifierOnly && overlayShown) {
                hideDelayTimer.interval = 280
                hideDelayTimer.restart()
            }
            return
        }

        lastWasModifierOnly = false
        holdSafetyTimer.stop()

        const isCombo = mods.length > 0
        const sig = isCombo ? `${mods.join("+")}+${keyLabel}` : keyLabel
        const dt = now - lastEventTs

        if (isCombo) {
            if (sig === lastSignature && dt < Math.max(durationMs, 1500) && overlayShown && displayIsCombo) {
                repeatCount = Math.min(99, repeatCount + 1)
            } else {
                const items = []
                for (let i = 0; i < mods.length; i++)
                    items.push({ label: String(mods[i]), isModifier: true })
                items.push({ label: keyLabel, isModifier: false })
                displayKeys = items
                displayIsCombo = true
                repeatCount = 1
                lastSignature = sig
            }
        } else {
            if (sig === lastSignature && dt < 900 && overlayShown && !displayIsCombo && displayKeys.length === 1) {
                repeatCount = Math.min(99, repeatCount + 1)
            } else if (!displayIsCombo && overlayShown && dt < 750 && !isSpecial && displayKeys.length > 0 && repeatCount === 1) {
                const next = displayKeys.slice()
                if (next.length >= 5)
                    next.shift()
                next.push({ label: keyLabel, isModifier: false })
                displayKeys = next
                displayIsCombo = false
                repeatCount = 1
                lastSignature = ""
            } else {
                displayKeys = [{ label: keyLabel, isModifier: false }]
                displayIsCombo = false
                repeatCount = 1
                lastSignature = sig
            }
        }

        lastEventTs = now
        pulseSeq += 1
        revealOverlay()
        hideDelayTimer.interval = durationMs
        hideDelayTimer.restart()
    }

    Timer {
        id: hideDelayTimer
        interval: keyWin.durationMs
        repeat: false
        onTriggered: keyWin.overlayShown = false
    }

    Timer {
        id: holdSafetyTimer
        interval: 4500
        repeat: false
        onTriggered: {
            keyWin.hasHeldModifier = false
            keyWin.hasHeldMouse = false
            keyWin.overlayShown = false
        }
    }

    Timer {
        id: retryTimer
        interval: 4000
        repeat: false
        onTriggered: {
            if (keyWin.overlayEnabled && !keyHookProc.running)
                keyHookProc.run()
        }
    }

    Process {
        id: keyHookProc
        format: "jsonLines"
        encoding: "utf-8"
        command: ["python", keyWin.scriptPath()]
        onReceived: val => keyWin.handleKeyEvent(val)
        onFailed: err => {
            if (keyWin.overlayEnabled) {
                console.warn("Key overlay hook failed:", err)
                retryTimer.restart()
            }
        }
        onFinished: {
            if (keyWin.overlayEnabled)
                retryTimer.restart()
        }
    }

    Item {
        id: stage
        anchors.fill: parent

        KeyOverlayView {
            id: badgeView

            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16

            style: keyWin.style
            keys: keyWin.displayKeys
            isCombo: keyWin.displayIsCombo
            repeatCount: keyWin.repeatCount
            overlaySize: keyWin.overlaySize
            overlayShape: keyWin.overlayShape
            accentModifiers: keyWin.accentModifiers
            showRepeatCount: keyWin.showRepeatCount
            highContrast: keyWin.highContrast
            pulseSeq: keyWin.pulseSeq

            opacity: keyWin.overlayShown ? 1.0 : 0.0
            scale: keyWin.overlayShown ? 1.0 : 0.92
            transform: Translate {
                y: keyWin.overlayShown ? 0 : 10
                Behavior on y {
                    NumberAnimation {
                        duration: keyWin.overlayShown ? 140 : 180
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: keyWin.overlayShown ? 120 : 210
                    easing.type: Easing.OutCubic
                    onRunningChanged: {
                        if (!running && !keyWin.overlayShown && badgeView.opacity <= 0.001)
                            keyWin.hide()
                    }
                }
            }

            Behavior on scale {
                NumberAnimation {
                    duration: keyWin.overlayShown ? 140 : 180
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
}
