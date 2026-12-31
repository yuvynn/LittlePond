pragma ComponentBehavior: Bound

import QtQuick
import "../Shared"

// Shared Pond-styled keycap strip renderer used by both:
//   - KeyOverlayWindow.qml (live floating bottom-center desktop overlay)
//   - SettingsWindow.qml (live interactive preview inside Key overlay settings)
Item {
    id: root

    required property PondStyle style
    property var keys: []
    property bool isCombo: true
    property int repeatCount: 1
    property string overlaySize: "medium" // "small" | "medium" | "large"
    property string overlayShape: "rounded" // "rounded" | "pill" | "keycap" | "sharp"
    property bool accentModifiers: true
    property bool showRepeatCount: true
    property bool highContrast: true
    property int pulseSeq: 0

    readonly property bool isSmall: overlaySize === "small"
    readonly property bool isLarge: overlaySize === "large"
    readonly property bool isPill: overlayShape === "pill"
    readonly property bool isKeycap: overlayShape === "keycap"
    readonly property bool isSharp: overlayShape === "sharp"

    readonly property real keyHeight: isSmall ? 26 : (isLarge ? 38 : 32)
    readonly property real mouseHeight: isSmall ? 34 : (isLarge ? 50 : 42)
    readonly property real mouseWidth: Math.round(mouseHeight * 0.66)
    readonly property real keyFontSize: isSmall ? 11 : (isLarge ? 15 : 13)
    readonly property real keyPadX: isSmall ? 9 : (isLarge ? 13 : 11)
    readonly property real keyMinWidth: isSmall ? 26 : (isLarge ? 38 : 32)

    // 3D sculpted keycap dimensions (side/top/bottom bevel skirts & concentric uniform tray padding)
    readonly property real keycapSkirtSide: isKeycap ? (isSmall ? 2.5 : (isLarge ? 4.0 : 3.0)) : 0
    readonly property real keycapSkirtTop: isKeycap ? (isSmall ? 1.5 : (isLarge ? 2.5 : 2.0)) : 0
    readonly property real keycapSkirtBottom: isKeycap ? (isSmall ? 4.5 : (isLarge ? 7.0 : 5.5)) : 0
    readonly property real keycapExtraHeight: isKeycap ? (isSmall ? 3.5 : (isLarge ? 6.0 : 4.5)) : 0
    readonly property real keycapTrayPad: isSmall ? 5 : (isLarge ? 8 : 6)

    // Uniform outer tray padding (top == bottom == left == right) across all shapes
    readonly property real trayPadX: keycapTrayPad
    readonly property real trayPadY: keycapTrayPad
    readonly property real keySpacing: isKeycap && !isCombo
        ? (isSmall ? 3 : (isLarge ? 5 : 4))
        : (isCombo ? (isSmall ? 4 : 6) : (isSmall ? 4 : 5))

    readonly property real keyRadius: {
        if (isPill) return Math.round(keyHeight / 2)
        if (isSharp) return 2
        if (isKeycap) return isSmall ? 6 : (isLarge ? 9 : 7.5)
        return isSmall ? 6 : (isLarge ? 9 : 7)
    }

    // Concentric rounded outer tray corner radius (R_outer = R_inner + pad)
    readonly property real trayRadius: {
        if (isPill) return Math.round((keyHeight + trayPadY * 2) / 2)
        if (isSharp) return 4
        return keyRadius + trayPadX
    }

    readonly property real keycapInnerRadius: Math.max(2, keyRadius - keycapSkirtSide)

    readonly property color trayFillColor: {
        if (isKeycap) {
            if (style.isLight)
                return highContrast ? Qt.rgba(224 / 255, 222 / 255, 217 / 255, 0.96) : Qt.rgba(228 / 255, 226 / 255, 222 / 255, 0.88)
            return highContrast ? Qt.rgba(16 / 255, 17 / 255, 20 / 255, 0.96) : Qt.rgba(18 / 255, 19 / 255, 23 / 255, 0.88)
        }
        if (highContrast) {
            if (style.isLight)
                return Qt.rgba(248 / 255, 247 / 255, 244 / 255, 0.94)
            return Qt.rgba(
                style.panelSurface.r * 0.55 + 0.04,
                style.panelSurface.g * 0.55 + 0.04,
                style.panelSurface.b * 0.55 + 0.05,
                0.91
            )
        }
        return style.translucent
            ? Qt.alpha(style.panelSurface, style.isLight ? 0.84 : 0.76)
            : style.panelSurface
    }

    readonly property color trayBorderColor: {
        if (isKeycap) {
            return style.isLight
                ? Qt.rgba(0, 0, 0, 0.16)
                : Qt.rgba(1, 1, 1, 0.14)
        }
        if (highContrast) {
            return style.isLight
                ? Qt.rgba(0, 0, 0, 0.16)
                : Qt.rgba(1, 1, 1, 0.18)
        }
        return style.panelBorder
    }

    readonly property color keyFillNormal: {
        if (style.isLight)
            return highContrast ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(0, 0, 0, 0.05)
        return highContrast ? Qt.rgba(1, 1, 1, 0.115) : Qt.rgba(1, 1, 1, 0.085)
    }

    readonly property color keyBorderNormal: {
        if (style.isLight)
            return Qt.rgba(0, 0, 0, 0.16)
        return Qt.rgba(1, 1, 1, 0.18)
    }

    readonly property color keyFillMod: {
        if (!accentModifiers)
            return keyFillNormal
        return style.isLight
            ? Qt.alpha(style.accent, 0.16)
            : Qt.alpha(style.accent, 0.22)
    }

    readonly property color keyBorderMod: {
        if (!accentModifiers)
            return keyBorderNormal
        return style.isLight
            ? Qt.alpha(style.accent, 0.55)
            : Qt.alpha(style.accent, 0.52)
    }

    readonly property color keyTextMod: {
        if (!accentModifiers)
            return style.text
        return style.isLight
            ? Qt.darker(style.accent, 1.35)
            : Qt.lighter(style.accent, 1.25)
    }

    readonly property bool repeatVisible: showRepeatCount && repeatCount > 1

    implicitWidth: trayRect.implicitWidth
    implicitHeight: trayRect.implicitHeight
    width: implicitWidth
    height: implicitHeight

    onPulseSeqChanged: {
        if (pulseSeq > 0)
            tapPulse.restart()
    }

    SequentialAnimation {
        id: tapPulse
        NumberAnimation {
            target: trayWrap
            property: "scale"
            to: 1.035
            duration: 55
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: trayWrap
            property: "scale"
            to: 1.0
            duration: 110
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: trayWrap
        anchors.centerIn: parent
        width: trayRect.width
        height: trayRect.height

        PondShadow {
            anchors.fill: trayRect
            cornerRadius: root.trayRadius
            shadows: root.style.frontShadows
        }

        Rectangle {
            id: trayRect

            implicitWidth: contentRow.implicitWidth + root.trayPadX * 2
            implicitHeight: Math.max(root.keyHeight, contentRow.implicitHeight) + root.trayPadY * 2
            width: implicitWidth
            height: implicitHeight
            radius: root.trayRadius
            color: root.trayFillColor
            border.width: root.isSharp ? 1.25 : 1
            border.color: root.trayBorderColor
            antialiasing: true

            // Recessed inner bezel shadow for 3D keycap well
            Rectangle {
                visible: root.isKeycap
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(2, root.trayRadius - 1)
                color: "transparent"
                border.width: 1
                border.color: root.style.isLight ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(0, 0, 0, 0.45)
                antialiasing: true
            }

            Row {
                id: contentRow
                anchors.centerIn: parent
                spacing: root.keySpacing

                Repeater {
                    model: root.keys

                    delegate: Row {
                        id: keyUnit
                        required property var modelData
                        required property int index

                        readonly property bool isMod: !!(modelData && modelData.isModifier)
                        readonly property string keyLabel: (modelData && modelData.label) ? String(modelData.label) : ""
                        readonly property string mouseId: (modelData && modelData.mouseId) ? String(modelData.mouseId) : ""
                        readonly property bool isMouse: mouseId !== ""

                        spacing: root.keySpacing
                        anchors.verticalCenter: parent.verticalCenter

                        // Plus connector between combo keys
                        Text {
                            visible: root.isCombo && keyUnit.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "+"
                            color: root.style.text
                            opacity: 0.48
                            font.family: root.style.bodyFontFamily
                            font.weight: Font.Medium
                            font.pixelSize: Math.max(10, root.keyFontSize - 1)
                        }

                        // Individual Keycap or Standalone Mouse Graphic container
                        Item {
                            id: capOuter
                            width: keyUnit.isMouse
                                ? root.mouseWidth
                                : Math.max(
                                    root.keyMinWidth + root.keycapSkirtSide * 2,
                                    capLabel.implicitWidth + root.keyPadX * 2 + root.keycapSkirtSide * 2
                                )
                            height: keyUnit.isMouse
                                ? root.mouseHeight
                                : (root.keyHeight + root.keycapExtraHeight)
                            anchors.verticalCenter: parent.verticalCenter

                            // Sculpted 3D Keycap Canvas (when shape === "keycap", keyboard keys only)
                            Canvas {
                                id: keycap3dCanvas
                                visible: root.isKeycap && !keyUnit.isMouse
                                anchors.fill: parent
                                antialiasing: true

                                readonly property color accentCol: root.style.accent
                                readonly property bool isLightMode: root.style.isLight
                                readonly property bool modTinted: keyUnit.isMod && root.accentModifiers
                                readonly property real watchW: width
                                readonly property real watchH: height
                                readonly property real watchRad: root.keyRadius

                                onAccentColChanged: if (visible) requestPaint()
                                onIsLightModeChanged: if (visible) requestPaint()
                                onModTintedChanged: if (visible) requestPaint()
                                onWatchWChanged: if (visible) requestPaint()
                                onWatchHChanged: if (visible) requestPaint()
                                onWatchRadChanged: if (visible) requestPaint()
                                Component.onCompleted: if (visible) requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d")
                                    const w = width
                                    const h = height
                                    ctx.clearRect(0, 0, w, h)
                                    if (w <= 6 || h <= 6)
                                        return

                                    function roundedPath(rx, ry, rw, rh, rad) {
                                        const r = Math.max(0, Math.min(rad, rw * 0.5, rh * 0.5))
                                        ctx.beginPath()
                                        ctx.moveTo(rx + r, ry)
                                        ctx.lineTo(rx + rw - r, ry)
                                        ctx.quadraticCurveTo(rx + rw, ry, rx + rw, ry + r)
                                        ctx.lineTo(rx + rw, ry + rh - r)
                                        ctx.quadraticCurveTo(rx + rw, ry + rh, rx + rw - r, ry + rh)
                                        ctx.lineTo(rx + r, ry + rh)
                                        ctx.quadraticCurveTo(rx, ry + rh, rx, ry + rh - r)
                                        ctx.lineTo(rx, ry + r)
                                        ctx.quadraticCurveTo(rx, ry, rx + r, ry)
                                        ctx.closePath()
                                    }

                                    function mixRgb(c1, c2, t) {
                                        return {
                                            r: c1.r + (c2.r - c1.r) * t,
                                            g: c1.g + (c2.g - c1.g) * t,
                                            b: c1.b + (c2.b - c1.b) * t
                                        }
                                    }

                                    function rgb(c, a) {
                                        const rr = Math.round(Math.max(0, Math.min(1, c.r)) * 255)
                                        const gg = Math.round(Math.max(0, Math.min(1, c.g)) * 255)
                                        const bb = Math.round(Math.max(0, Math.min(1, c.b)) * 255)
                                        return `rgba(${rr},${gg},${bb},${a.toFixed(3)})`
                                    }

                                    const ac = { r: accentCol.r, g: accentCol.g, b: accentCol.b }
                                    let wallTop, wallMid, wallBot, faceTop, faceMid, faceBot, sideLitAlpha, rimColor, seamColor

                                    if (isLightMode) {
                                        wallTop = { r: 0.99, g: 0.99, b: 0.98 }
                                        wallMid = { r: 0.86, g: 0.85, b: 0.83 }
                                        wallBot = { r: 0.64, g: 0.63, b: 0.61 }
                                        faceTop = { r: 0.90, g: 0.895, b: 0.88 }
                                        faceMid = { r: 0.955, g: 0.95, b: 0.94 }
                                        faceBot = { r: 0.99, g: 0.985, b: 0.975 }
                                        if (modTinted) {
                                            wallTop = mixRgb(wallTop, ac, 0.26)
                                            wallMid = mixRgb(wallMid, ac, 0.34)
                                            wallBot = mixRgb(wallBot, ac, 0.44)
                                            faceTop = mixRgb(faceTop, ac, 0.30)
                                            faceMid = mixRgb(faceMid, ac, 0.32)
                                            faceBot = mixRgb(faceBot, ac, 0.24)
                                        }
                                        sideLitAlpha = 0.48
                                        rimColor = "rgba(255,255,255,0.72)"
                                        seamColor = "rgba(0,0,0,0.22)"
                                    } else {
                                        wallTop = { r: 0.34, g: 0.35, b: 0.39 }
                                        wallMid = { r: 0.24, g: 0.25, b: 0.29 }
                                        wallBot = { r: 0.10, g: 0.105, b: 0.13 }
                                        faceTop = { r: 0.145, g: 0.15, b: 0.18 }
                                        faceMid = { r: 0.18, g: 0.185, b: 0.22 }
                                        faceBot = { r: 0.225, g: 0.23, b: 0.27 }
                                        if (modTinted) {
                                            wallTop = mixRgb(wallTop, ac, 0.46)
                                            wallMid = mixRgb(wallMid, ac, 0.42)
                                            wallBot = mixRgb(wallBot, ac, 0.48)
                                            faceTop = mixRgb(faceTop, ac, 0.34)
                                            faceMid = mixRgb(faceMid, ac, 0.38)
                                            faceBot = mixRgb(faceBot, ac, 0.40)
                                        }
                                        sideLitAlpha = 0.15
                                        rimColor = "rgba(255,255,255,0.16)"
                                        seamColor = "rgba(0,0,0,0.68)"
                                    }

                                    const ox = 0.5
                                    const oy = 0.5
                                    const ow = w - 1.0
                                    const oh = h - 1.0
                                    const rOuter = root.keyRadius
                                    const sSide = root.keycapSkirtSide
                                    const sTop = root.keycapSkirtTop
                                    const sBot = root.keycapSkirtBottom
                                    const ix = ox + sSide
                                    const iy = oy + sTop
                                    const iw = Math.max(4, ow - sSide * 2)
                                    const ih = Math.max(4, oh - sTop - sBot)
                                    const rInner = root.keycapInnerRadius

                                    // 1. Clipped 3D sculpted skirt / beveled side & front walls
                                    ctx.save()
                                    roundedPath(ox, oy, ow, oh, rOuter)
                                    ctx.clip()

                                    const wallGrad = ctx.createLinearGradient(0, oy, 0, oy + oh)
                                    wallGrad.addColorStop(0.0, rgb(wallTop, 1.0))
                                    wallGrad.addColorStop(0.58, rgb(wallMid, 1.0))
                                    wallGrad.addColorStop(1.0, rgb(wallBot, 1.0))
                                    ctx.fillStyle = wallGrad
                                    ctx.fillRect(ox, oy, ow, oh)

                                    // Left bevel side-wall catchlight
                                    const leftGrad = ctx.createLinearGradient(ox, 0, ix + 4, 0)
                                    leftGrad.addColorStop(0.0, `rgba(255,255,255,${sideLitAlpha.toFixed(3)})`)
                                    leftGrad.addColorStop(1.0, "rgba(255,255,255,0.0)")
                                    ctx.fillStyle = leftGrad
                                    ctx.fillRect(ox, oy, sSide + 5, oh - sBot * 0.45)

                                    // Right bevel side-wall catchlight
                                    const rightGrad = ctx.createLinearGradient(ox + ow, 0, ix + iw - 4, 0)
                                    rightGrad.addColorStop(0.0, `rgba(255,255,255,${(sideLitAlpha * 0.85).toFixed(3)})`)
                                    rightGrad.addColorStop(1.0, "rgba(255,255,255,0.0)")
                                    ctx.fillStyle = rightGrad
                                    ctx.fillRect(ix + iw - 5, oy, sSide + 5, oh - sBot * 0.45)

                                    // Deep shadowed front skirt below plateau
                                    const skirtY = iy + ih
                                    const frontGrad = ctx.createLinearGradient(0, skirtY, 0, oy + oh)
                                    frontGrad.addColorStop(0.0, "rgba(0,0,0,0.12)")
                                    frontGrad.addColorStop(0.55, isLightMode ? "rgba(0,0,0,0.16)" : "rgba(0,0,0,0.34)")
                                    frontGrad.addColorStop(1.0, isLightMode ? "rgba(0,0,0,0.28)" : "rgba(0,0,0,0.52)")
                                    ctx.fillStyle = frontGrad
                                    ctx.fillRect(ox, skirtY, ow, sBot + 1)

                                    ctx.restore()

                                    // Crisp outer base seam
                                    roundedPath(ox, oy, ow, oh, rOuter)
                                    ctx.lineWidth = 1.0
                                    ctx.strokeStyle = seamColor
                                    ctx.stroke()

                                    // 2. Sculpted concave top plateau (concentric inner rounded corner)
                                    ctx.save()
                                    roundedPath(ix, iy, iw, ih, rInner)
                                    ctx.clip()

                                    const faceGrad = ctx.createLinearGradient(0, iy, 0, iy + ih)
                                    faceGrad.addColorStop(0.0, rgb(faceTop, 1.0))
                                    faceGrad.addColorStop(0.52, rgb(faceMid, 1.0))
                                    faceGrad.addColorStop(1.0, rgb(faceBot, 1.0))
                                    ctx.fillStyle = faceGrad
                                    ctx.fillRect(ix, iy, iw, ih)

                                    // Gentle concave finger-dish center luminance
                                    const dishGrad = ctx.createRadialGradient(
                                        ix + iw * 0.5, iy + ih * 0.56, Math.min(iw, ih) * 0.08,
                                        ix + iw * 0.5, iy + ih * 0.52, Math.max(iw, ih) * 0.65
                                    )
                                    dishGrad.addColorStop(0.0, isLightMode ? "rgba(255,255,255,0.42)" : "rgba(255,255,255,0.08)")
                                    dishGrad.addColorStop(1.0, "rgba(0,0,0,0.0)")
                                    ctx.fillStyle = dishGrad
                                    ctx.fillRect(ix, iy, iw, ih)

                                    ctx.restore()

                                    // Subtle beveled plateau lip rim separating top face from angled skirts
                                    roundedPath(ix, iy, iw, ih, rInner)
                                    ctx.lineWidth = 0.9
                                    ctx.strokeStyle = isLightMode ? "rgba(0,0,0,0.12)" : "rgba(0,0,0,0.42)"
                                    ctx.stroke()

                                    // Specular highlight along top & bottom edge of top plateau
                                    roundedPath(ix + 0.5, iy + 0.5, Math.max(1, iw - 1), Math.max(1, ih - 1), Math.max(1.5, rInner - 0.5))
                                    ctx.lineWidth = 0.75
                                    ctx.strokeStyle = rimColor
                                    ctx.stroke()
                                }
                            }

                            // Non-keycap shapes (rounded / pill / sharp, keyboard keys only)
                            Rectangle {
                                id: capFace
                                visible: !root.isKeycap && !keyUnit.isMouse
                                anchors.fill: parent
                                radius: root.keyRadius
                                color: keyUnit.isMod ? root.keyFillMod : root.keyFillNormal
                                border.width: 1
                                border.color: keyUnit.isMod ? root.keyBorderMod : root.keyBorderNormal
                                antialiasing: true
                            }

                            // Clean vertical Mouse Graphic (Left, Middle, Right, Scroll Up/Down, Side Thumb M4 & M5)
                            Canvas {
                                id: mouseDiagram
                                visible: keyUnit.isMouse
                                anchors.fill: parent
                                antialiasing: true

                                readonly property string activeBtn: keyUnit.mouseId
                                readonly property color fgCol: root.style.text
                                readonly property color acCol: root.style.accent
                                readonly property bool lightMode: root.style.isLight

                                onActiveBtnChanged: if (visible) requestPaint()
                                onFgColChanged: if (visible) requestPaint()
                                onAcColChanged: if (visible) requestPaint()
                                onLightModeChanged: if (visible) requestPaint()
                                onWidthChanged: if (visible) requestPaint()
                                onHeightChanged: if (visible) requestPaint()
                                Component.onCompleted: if (visible) requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d")
                                    const w = width
                                    const h = height
                                    ctx.clearRect(0, 0, w, h)
                                    if (w <= 8 || h <= 12 || activeBtn === "")
                                        return

                                    function rgb(c, a) {
                                        const rr = Math.round(Math.max(0, Math.min(1, c.r)) * 255)
                                        const gg = Math.round(Math.max(0, Math.min(1, c.g)) * 255)
                                        const bb = Math.round(Math.max(0, Math.min(1, c.b)) * 255)
                                        return `rgba(${rr},${gg},${bb},${a.toFixed(3)})`
                                    }

                                    const btn = activeBtn
                                    const hlCol = rgb(fgCol, 0.96)
                                    const accentWheel = rgb(acCol, 1.0)
                                    const strokeCol = rgb(fgCol, lightMode ? 0.78 : 0.76)
                                    const bodyBg = lightMode ? "rgba(246,245,241,0.96)" : "rgba(20,19,17,0.96)"

                                    const leftMargin = Math.max(3.2, w * 0.13)
                                    const bx = leftMargin
                                    const by = 1.5
                                    const bw = w - leftMargin - 1.5
                                    const bh = h - 3.0
                                    const rx = bx + bw
                                    const cx = bx + bw * 0.5

                                    const seamEdgeY = by + bh * 0.388
                                    const seamCtrlY = by + bh * 0.362
                                    const seamMidY = (seamEdgeY + seamCtrlY) * 0.5

                                    function traceMouseBody() {
                                        ctx.beginPath()
                                        ctx.moveTo(cx, by)
                                        ctx.bezierCurveTo(bx + bw * 0.80, by, rx, by + bh * 0.06, rx, by + bh * 0.25)
                                        ctx.lineTo(rx, by + bh * 0.71)
                                        ctx.bezierCurveTo(rx, by + bh * 0.91, bx + bw * 0.78, by + bh, cx, by + bh)
                                        ctx.bezierCurveTo(bx + bw * 0.22, by + bh, bx, by + bh * 0.91, bx, by + bh * 0.71)
                                        ctx.lineTo(bx, by + bh * 0.25)
                                        ctx.bezierCurveTo(bx, by + bh * 0.06, bx + bw * 0.20, by, cx, by)
                                        ctx.closePath()
                                    }

                                    // 1. Dark mouse interior + LMB / RMB highlight clipped cleanly inside shell & seam
                                    ctx.save()
                                    traceMouseBody()
                                    ctx.clip()

                                    ctx.fillStyle = bodyBg
                                    ctx.fillRect(bx - 1, by - 1, bw + 2, bh + 2)

                                    if (btn === "lmb" || btn === "rmb") {
                                        ctx.save()
                                        ctx.beginPath()
                                        if (btn === "lmb")
                                            ctx.rect(bx - 2, by - 2, bw * 0.5 + 2, bh * 0.55)
                                        else
                                            ctx.rect(cx, by - 2, bw * 0.5 + 2, bh * 0.55)
                                        ctx.clip()

                                        ctx.beginPath()
                                        ctx.moveTo(bx - 2, by - 2)
                                        ctx.lineTo(rx + 2, by - 2)
                                        ctx.lineTo(rx + 2, seamEdgeY)
                                        ctx.lineTo(rx, seamEdgeY)
                                        ctx.quadraticCurveTo(cx, seamCtrlY, bx, seamEdgeY)
                                        ctx.lineTo(bx - 2, seamEdgeY)
                                        ctx.closePath()
                                        ctx.fillStyle = hlCol
                                        ctx.fill()
                                        ctx.restore()
                                    }

                                    // Curved horizontal seam + center button split line
                                    ctx.strokeStyle = strokeCol
                                    ctx.lineWidth = 1.05
                                    ctx.beginPath()
                                    ctx.moveTo(bx, seamEdgeY)
                                    ctx.quadraticCurveTo(cx, seamCtrlY, rx, seamEdgeY)
                                    ctx.moveTo(cx, by)
                                    ctx.lineTo(cx, seamMidY)
                                    ctx.stroke()
                                    ctx.restore()

                                    // 2. Crisp outer mouse shell outline
                                    traceMouseBody()
                                    ctx.strokeStyle = strokeCol
                                    ctx.lineWidth = 1.15
                                    ctx.stroke()

                                    // 3. Center oval scroll wheel with dark moat ring separating it from LMB/RMB
                                    const whCx = cx
                                    const whCy = by + bh * 0.195
                                    const whRx = Math.max(1.8, bw * 0.095)
                                    const whRy = Math.max(3.2, bh * 0.095)
                                    const moatPad = 1.35

                                    ctx.save()
                                    ctx.beginPath()
                                    ctx.ellipse(whCx, whCy, whRx + moatPad, whRy + moatPad, 0, 0, Math.PI * 2)
                                    ctx.fillStyle = bodyBg
                                    ctx.fill()
                                    ctx.strokeStyle = strokeCol
                                    ctx.lineWidth = 0.85
                                    ctx.stroke()
                                    ctx.restore()

                                    ctx.save()
                                    ctx.beginPath()
                                    ctx.ellipse(whCx, whCy, whRx, whRy, 0, 0, Math.PI * 2)
                                    if (btn === "mmb" || btn === "scroll_up" || btn === "scroll_down") {
                                        ctx.fillStyle = hlCol
                                        ctx.fill()
                                    } else {
                                        ctx.fillStyle = bodyBg
                                        ctx.fill()
                                        ctx.strokeStyle = strokeCol
                                        ctx.lineWidth = 0.9
                                        ctx.stroke()
                                    }
                                    ctx.restore()

                                    // Crisp directional scroll arrow on lower palm below wheel seam (Scroll Up / Down)
                                    if (btn === "scroll_up" || btn === "scroll_down") {
                                        const arCy = by + bh * 0.63
                                        const aw = Math.max(3.0, bw * 0.18)
                                        const ah = Math.max(2.6, bh * 0.075)
                                        const dir = (btn === "scroll_up") ? -1 : 1
                                        ctx.beginPath()
                                        ctx.moveTo(cx, arCy + dir * ah)
                                        ctx.lineTo(cx - aw, arCy - dir * ah * 0.6)
                                        ctx.lineTo(cx + aw, arCy - dir * ah * 0.6)
                                        ctx.closePath()
                                        ctx.fillStyle = accentWheel
                                        ctx.fill()
                                    }

                                    // 4. Two rectangular left-side thumb buttons (xb1 upper = Mouse 4, xb2 lower = Mouse 5)
                                    const sbW = Math.max(2.4, leftMargin - 1.1)
                                    const sbX = bx - sbW
                                    const sbTopY = seamEdgeY + Math.max(2.0, bh * 0.042)
                                    const sbGap = Math.max(1.3, bh * 0.032)
                                    const sbH = Math.max(3.5, bh * 0.112)
                                    const sb2Y = sbTopY + sbH + sbGap

                                    // Upper thumb button (Mouse 4)
                                    if (btn === "xb1") {
                                        ctx.fillStyle = hlCol
                                        ctx.fillRect(sbX, sbTopY, sbW, sbH)
                                    } else {
                                        ctx.fillStyle = bodyBg
                                        ctx.fillRect(sbX + 0.4, sbTopY + 0.4, sbW - 0.4, sbH - 0.8)
                                        ctx.strokeStyle = strokeCol
                                        ctx.lineWidth = 0.9
                                        ctx.strokeRect(sbX + 0.4, sbTopY + 0.4, sbW - 0.4, sbH - 0.8)
                                    }

                                    // Lower thumb button (Mouse 5)
                                    if (btn === "xb2") {
                                        ctx.fillStyle = hlCol
                                        ctx.fillRect(sbX, sb2Y, sbW, sbH)
                                    } else {
                                        ctx.fillStyle = bodyBg
                                        ctx.fillRect(sbX + 0.4, sb2Y + 0.4, sbW - 0.4, sbH - 0.8)
                                        ctx.strokeStyle = strokeCol
                                        ctx.lineWidth = 0.9
                                        ctx.strokeRect(sbX + 0.4, sb2Y + 0.4, sbW - 0.4, sbH - 0.8)
                                    }
                                }
                            }

                            // Key legend centered on sculpted top plateau (keyboard keys only)
                            Item {
                                visible: !keyUnit.isMouse
                                x: root.keycapSkirtSide
                                y: root.keycapSkirtTop
                                width: parent.width - root.keycapSkirtSide * 2
                                height: parent.height - root.keycapSkirtTop - root.keycapSkirtBottom

                                Text {
                                    id: capLabel
                                    anchors.centerIn: parent
                                    text: keyUnit.keyLabel
                                    color: keyUnit.isMod ? root.keyTextMod : root.style.text
                                    font.family: root.isSharp ? root.style.monoFontFamily : root.style.bodyFontFamily
                                    font.weight: Font.DemiBold
                                    font.pixelSize: root.keyFontSize
                                    font.letterSpacing: keyUnit.keyLabel.length > 1 ? 0.15 : 0
                                }
                            }
                        }
                    }
                }

                // Repeat counter pill (e.g. x2, x3)
                Rectangle {
                    id: repeatBadge
                    visible: root.repeatVisible
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(root.isSmall ? 22 : 26, repeatText.implicitWidth + (root.isSmall ? 10 : 12))
                    height: root.isSmall ? 20 : (root.isLarge ? 26 : 22)
                    radius: root.isSharp ? 2 : Math.round(height / 2)
                    color: root.style.accent
                    antialiasing: true

                    Text {
                        id: repeatText
                        anchors.centerIn: parent
                        text: `\u00D7${root.repeatCount}`
                        color: root.style.accentText
                        font.family: root.style.bodyFontFamily
                        font.weight: Font.Bold
                        font.pixelSize: Math.max(10, root.keyFontSize - 2)
                    }
                }
            }
        }
    }
}
