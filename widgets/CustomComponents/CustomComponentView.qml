import QtQuick
import QtQuick.Controls
import Yasb.Bar
import "../Shared"

Item {
    id: root

    function _loadCatalog() {
        const comp = Qt.createComponent(Qt.resolvedUrl("CustomCatalog.qml?rev=20261229_09"))
        if (comp.status === Component.Ready)
            return comp.createObject(root)
        return fallbackCatalog
    }

    CustomCatalog { id: fallbackCatalog }
    readonly property var catalog: _loadCatalog()

    property BarBase bar: null
    required property PondStyle style
    required property var telemetry
    required property string componentType
    property var config: ({})
    property string instanceId: ""
    property real collapseProgress: 0
    property bool previewMode: false
    property bool editMode: false

    signal editRequested(string instanceId)
    signal removeRequested(string instanceId)

    readonly property bool isNativeWidget: catalog.isNativeWidget(componentType)
    readonly property string nativeWidgetName: catalog.nativeWidgetName(componentType)
    readonly property var templateMeta: catalog.getTemplate(componentType)
    readonly property var resolvedConfig: catalog.cloneConfig(componentType, config)
    readonly property bool showInCompact: resolvedConfig.showInCompact !== false
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool isCompact: !previewMode && collapseProgress >= 0.56

    readonly property var loadedWidget: compLoader.item
    readonly property real nativeLiveHeight: {
        if (!isNativeWidget || previewMode)
            return 0
        const it = compLoader.item
        if (it) {
            // Do NOT gate on it.visible (inherited from ancestor visibility during drag/init -> circular deadlock!)
            const isShown = ("shown" in it) ? !!it.shown : true
            const h = it.implicitHeight > 0.5 ? it.implicitHeight : it.height
            if (isShown && h > 0.5)
                return h
        }
        // When in edit mode, show a compact placeholder for auto-hiding widgets (Lyrics/Downloads/BT Battery) so user can drag or remove them
        if (editMode)
            return 44
        return 0
    }
    readonly property bool showingAutoPlaceholder: !previewMode && editMode && (
        (isNativeWidget && (!compLoader.item || (("shown" in compLoader.item) && !compLoader.item.shown)
            || ((compLoader.item.implicitHeight > 0.5 ? compLoader.item.implicitHeight : compLoader.item.height) <= 0.5)))
        || customAutoHidden
    )

    readonly property bool customAutoHidden: !isNativeWidget && !previewMode
        && compLoader.item !== null && ("shown" in compLoader.item) && !compLoader.item.shown
    readonly property bool handlesOwnInput: compLoader.item !== null && ("handlesOwnInput" in compLoader.item) && !!compLoader.item.handlesOwnInput

    readonly property real expandedHeight: templateMeta ? templateMeta.expandedHeight : 96
    readonly property real compactHeight: showInCompact ? (templateMeta ? templateMeta.compactHeight : 48) : 0
    readonly property real cardWidth: previewMode ? width : style.lerp(style.cardExpandedWidth, style.cardCollapsedWidth, widthProgress)
    readonly property real targetHeight: {
        if (previewMode)
            return height
        if (isNativeWidget)
            return nativeLiveHeight
        if (customAutoHidden)
            return editMode ? ((showInCompact || !isCompact) ? 48 : 0) : 0
        return style.lerp(expandedHeight, compactHeight, heightProgress)
    }

    implicitWidth: previewMode ? 156 : cardWidth
    implicitHeight: targetHeight
    height: targetHeight
    // Keep root visible: true so child native widgets never inherit visible=false while measuring implicitHeight
    opacity: (previewMode || targetHeight > 0.5) ? 1 : 0
    enabled: previewMode || targetHeight > 0.5

    function resolveSource(type: string): url {
        if (catalog.isNativeWidget(type)) {
            if (previewMode)
                return Qt.resolvedUrl("WidgetPreviewCard.qml?rev=20261231_03")
            const wName = catalog.nativeWidgetName(type)
            return Qt.resolvedUrl(`../${wName}/${wName}.qml`)
        }
        if (type === "chronograph") return Qt.resolvedUrl("ChronographClock.qml")
        if (type === "rabbitClock") return Qt.resolvedUrl("RabbitClock.qml")
        if (type === "modernRing") return Qt.resolvedUrl("ModernRingClock.qml")
        if (type === "geometricClock") return Qt.resolvedUrl("GeometricClock.qml")
        if (type === "minimalDial") return Qt.resolvedUrl("MinimalDialClock.qml?rev=20261229_02")
        if (type === "classicAnalog") return Qt.resolvedUrl("ClassicAnalogClock.qml")
        if (type === "editorialWeather") return Qt.resolvedUrl("EditorialWeatherWidget.qml?rev=20261231_03")
        if (type === "gpuRadar") return Qt.resolvedUrl("GpuRadarWidget.qml?rev=20261229_02")
        if (type === "miniGauges") return Qt.resolvedUrl("MiniGaugesWidget.qml?rev=20261229_02")
        if (type === "isoCubes") return Qt.resolvedUrl("IsoCubesWidget.qml?rev=20261229_02")
        if (type === "pillBar") return Qt.resolvedUrl("PillBarWidget.qml?rev=20261229_02")
        if (type === "loopProgress") return Qt.resolvedUrl("LoopProgressWidget.qml?rev=20261229_02")
        if (type === "vineMetric") return Qt.resolvedUrl("VineMetricWidget.qml?rev=20261229_02")
        if (type === "pipeCross") return Qt.resolvedUrl("PipeCrossWidget.qml?rev=20261229_02")
        if (type === "pipeLoop") return Qt.resolvedUrl("PipeLoopWidget.qml?rev=20261229_02")
        return Qt.resolvedUrl("ChronographClock.qml")
    }

    function popupForMetric(metricKey: string): string {
        if (metricKey === "battery")
            return "battery"
        return ""
    }

    function resolvePopupAction(mx: real, my: real): string {
        if (isNativeWidget)
            return ""
        const cfg = resolvedConfig || ({})
        const w = Math.max(1, width)
        const h = Math.max(1, height)

        // Clocks -> open Calendar popup (with subdial/indicator battery hit-test when expanded)
        if (templateMeta && templateMeta.category === "clocks") {
            if (componentType === "chronograph" && !isCompact) {
                const size = Math.min(w, h)
                const cx = w / 2
                const cy = h / 2
                const r = size * 0.385
                const hitR = r * 0.25
                const subs = [
                    { x: cx - r * 0.37, y: cy + r * 0.005, m: cfg.dialLeft || "gpu" },
                    { x: cx + r * 0.37, y: cy + r * 0.005, m: cfg.dialRight || "cpu" },
                    { x: cx,            y: cy + r * 0.435, m: cfg.dialBottom || "ram" }
                ]
                for (let i = 0; i < subs.length; i++) {
                    const dx = mx - subs[i].x
                    const dy = my - subs[i].y
                    if (dx * dx + dy * dy <= hitR * hitR) {
                        const act = popupForMetric(subs[i].m)
                        if (act !== "")
                            return act
                    }
                }
            } else if (componentType === "minimalDial" && !isCompact) {
                const size = Math.min(w, h)
                const cx = w / 2
                const cy = h / 2
                const r = size * 0.385
                const dx = mx - cx
                const dy = my - (cy + r * 0.625)
                if (dx * dx + dy * dy <= 144) {
                    const act = popupForMetric(cfg.metric || "battery")
                    if (act !== "")
                        return act
                }
            }
            return "calendar"
        }

        // Single-metric utility widgets
        if (componentType === "loopProgress" || componentType === "pillBar" || componentType === "gpuRadar" || componentType === "vineMetric")
            return popupForMetric(cfg.metric || "")

        // Trio-slot utility widgets
        if (componentType === "miniGauges") {
            const slots = [cfg.slot1 || "cpu", cfg.slot2 || "gpu", cfg.slot3 || "ram"]
            const idx = isCompact
                ? Math.max(0, Math.min(2, Math.floor((my / h) * 3)))
                : Math.max(0, Math.min(2, Math.floor((mx / w) * 3)))
            return popupForMetric(slots[idx])
        }
        if (componentType === "isoCubes") {
            const slots = [cfg.slot1 || "cpu", cfg.slot2 || "gpu", cfg.slot3 || "ram"]
            if (isCompact)
                return popupForMetric(slots[0])
            const idx = Math.max(0, Math.min(2, Math.floor((mx / w) * 3)))
            return popupForMetric(slots[idx])
        }

        // Dual-pipe utility widgets
        if (componentType === "pipeCross" || componentType === "pipeLoop") {
            const leftMetric = cfg.slot1 || "cpu"
            const rightMetric = cfg.slot2 || (componentType === "pipeCross" ? "gpu" : "ram")
            return popupForMetric(mx < w * 0.5 ? leftMetric : rightMetric)
        }

        return ""
    }

    // Native Pond widgets already draw their own PondCard; custom templates use this shared PondCard
    PondCard {
        id: surfaceCard
        visible: !root.previewMode && (!root.isNativeWidget || root.showingAutoPlaceholder)
        anchors.fill: parent
        style: root.style
        collapseWidthProgress: root.widthProgress
        interactiveHover: !root.previewMode && !root.isNativeWidget && !root.editMode && liveMouse.hoverAction !== ""
    }

    // Label shown ONLY during Edit Mode when an auto-hide widget (e.g. Lyrics/Downloads/BT Battery) is currently idle
    Text {
        visible: root.showingAutoPlaceholder
        anchors.centerIn: parent
        width: parent.width - 20
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: root.isCompact
            ? (root.templateMeta ? root.templateMeta.name.slice(0, 3) : "")
            : `${root.templateMeta ? root.templateMeta.name : root.nativeWidgetName} (auto)`
        color: root.style.text
        opacity: 0.65
        font.family: root.style.bodyFontFamily
        font.pixelSize: 11
    }

    Loader {
        id: compLoader
        x: 0
        y: 0
        width: root.width
        height: root.isNativeWidget && !root.previewMode ? (item ? item.implicitHeight : 0) : root.height
        visible: !root.customAutoHidden

        Component.onCompleted: reloadComponent()

        function reloadComponent() {
            const url = root.resolveSource(root.componentType)
            if (!url)
                return
            if (root.isNativeWidget && !root.previewMode) {
                if (root.bar) {
                    const props = { bar: root.bar }
                    if (root.componentType === "widget:Lyrics")
                        props.config = root.resolvedConfig
                    setSource(url, props)
                }
            } else if (root.isNativeWidget && root.previewMode) {
                setSource(url, {
                    style: root.style,
                    telemetry: root.telemetry,
                    widgetName: root.nativeWidgetName,
                    config: root.resolvedConfig
                })
            } else {
                const props = {
                    style: root.style,
                    telemetry: root.telemetry,
                    config: root.resolvedConfig,
                    compact: root.isCompact
                }
                if (root.componentType === "editorialWeather") {
                    props.previewMode = root.previewMode
                    props.editMode = root.editMode
                    props.bar = root.bar
                }
                setSource(url, props)
            }
        }

        Connections {
            target: root
            function onComponentTypeChanged() { compLoader.reloadComponent() }
        }

        Connections {
            target: compLoader.item && ("editRequested" in compLoader.item) ? compLoader.item : null
            ignoreUnknownSignals: true
            function onEditRequested() { root.editRequested(root.instanceId) }
        }
    }

    Binding {
        target: compLoader.item
        property: "bar"
        value: root.bar
        when: compLoader.item !== null && ("bar" in compLoader.item) && !root.isNativeWidget
    }
    Binding {
        target: compLoader.item
        property: "style"
        value: root.style
        when: compLoader.item !== null && ("style" in compLoader.item) && (!root.isNativeWidget || root.previewMode)
    }
    Binding {
        target: compLoader.item
        property: "telemetry"
        value: root.telemetry
        when: compLoader.item !== null && ("telemetry" in compLoader.item) && (!root.isNativeWidget || root.previewMode)
    }
    Binding {
        target: compLoader.item
        property: "config"
        value: root.resolvedConfig
        when: compLoader.item !== null && ("config" in compLoader.item) && (!root.isNativeWidget || root.previewMode || root.componentType === "widget:Lyrics")
    }
    Binding {
        target: compLoader.item
        property: "compact"
        value: root.isCompact
        when: compLoader.item !== null && ("compact" in compLoader.item) && !root.isNativeWidget
    }
    Binding {
        target: compLoader.item
        property: "previewMode"
        value: root.previewMode
        when: compLoader.item !== null && ("previewMode" in compLoader.item) && !root.isNativeWidget
    }
    Binding {
        target: compLoader.item
        property: "editMode"
        value: root.editMode
        when: compLoader.item !== null && ("editMode" in compLoader.item) && !root.isNativeWidget
    }
    Binding {
        target: compLoader.item
        property: "widgetName"
        value: root.nativeWidgetName
        when: compLoader.item !== null && ("widgetName" in compLoader.item) && root.isNativeWidget && root.previewMode
    }

    // Left-click opens matching data-source popup (e.g. Calendar for clocks, Battery for battery-backed utility);
    // Right-click opens its editor directly (only when live on sidebar and not in edit/customizer mode)
    MouseArea {
        id: liveMouse
        property string hoverAction: ""

        visible: !root.previewMode && !root.isNativeWidget && !root.editMode && !root.handlesOwnInput
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: hoverAction !== "" ? Qt.PointingHandCursor : Qt.ArrowCursor

        onEntered: hoverAction = root.resolvePopupAction(mouseX, mouseY)
        onPositionChanged: mouse => hoverAction = root.resolvePopupAction(mouse.x, mouse.y)
        onExited: hoverAction = ""
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.editRequested(root.instanceId)
                return
            }
            if (mouse.button === Qt.LeftButton) {
                const act = root.resolvePopupAction(mouse.x, mouse.y)
                if (act !== "" && root.bar && ("requestCustomPopup" in root.bar))
                    root.bar.requestCustomPopup(act, root)
            }
        }
    }
}
