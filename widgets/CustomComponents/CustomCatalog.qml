import QtQuick

QtObject {
    id: cat

    readonly property var colorPresets: [
        { id: "dark",   label: "Obsidian", ring: "#58585E", accent: "#E7E7EC", dialBg: "#1A1A1E", dialFg: "#F4F4F6", handAccent: "#E0483E" },
        { id: "white",  label: "Ivory",    ring: "#F2F2F4", accent: "#FFFFFF", dialBg: "#F7F7F8", dialFg: "#151518", handAccent: "#E54434" },
        { id: "gold",   label: "Brass",    ring: "#DFB85A", accent: "#E7C46D", dialBg: "#C9A145", dialFg: "#2B210B", handAccent: "#D94C30" },
        { id: "accent", label: "Wisteria", ring: "#CBA6F7", accent: "#CBA6F7", dialBg: "#251E33", dialFg: "#F5EEFF", handAccent: "#CBA6F7" },
        { id: "mint",   label: "Sage",     ring: "#94E2D5", accent: "#A6E3A1", dialBg: "#1A2926", dialFg: "#E8FFF9", handAccent: "#94E2D5" },
        { id: "coral",  label: "Ember",    ring: "#F38BA8", accent: "#FAB387", dialBg: "#2B1C22", dialFg: "#FFF0F4", handAccent: "#F38BA8" }
    ]

    readonly property var metricOptions: [
        { id: "gpu",     label: "GPU" },
        { id: "cpu",     label: "CPU" },
        { id: "ram",     label: "RAM" },
        { id: "battery", label: "Battery" },
        { id: "seconds", label: "Seconds" }
    ]

    readonly property var utilityMetrics: [
        { id: "gpu",     label: "GPU" },
        { id: "cpu",     label: "CPU" },
        { id: "ram",     label: "RAM" },
        { id: "battery", label: "Battery" }
    ]

    readonly property var templates: [
        // --- ESSENTIALS (5 default PondOS widgets) ---
        {
            type: "widget:Clock",
            widgetName: "Clock",
            name: "Clock",
            category: "essentials",
            essential: true,
            subtitle: "Live digital time, date chip, calendar & battery bar",
            expandedHeight: 75,
            compactHeight: 155,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 3,
            defaultConfig: {
                hour24: false,
                showBatteryStrip: true,
                showInCompact: true
            }
        },
        {
            type: "widget:Minimap",
            widgetName: "Minimap",
            name: "Minimap",
            category: "essentials",
            essential: true,
            subtitle: "Virtual desktops, live window switcher & pinned apps",
            expandedHeight: 160,
            compactHeight: 134,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 4,
            defaultConfig: {
                pinnedAppsEnabled: true,
                minimumRows: 3,
                grouping: true,
                showInCompact: true
            }
        },
        {
            type: "widget:Media",
            widgetName: "Media",
            name: "Now Playing",
            category: "essentials",
            essential: true,
            subtitle: "Active media artwork, track marquee & playback controls",
            expandedHeight: 64,
            compactHeight: 48,
            autoHide: true,
            defaultSlot: "top",
            optionsCount: 2,
            defaultConfig: {
                hideEmpty: true,
                showInCompact: true
            }
        },
        {
            type: "widget:Notifications",
            widgetName: "Notifications",
            name: "Notifications",
            category: "essentials",
            essential: true,
            subtitle: "Notification counter badge, recent apps & center flyout",
            expandedHeight: 48,
            compactHeight: 48,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 2,
            defaultConfig: {
                inlinePreviewEnabled: true,
                showInCompact: true
            }
        },
        {
            type: "widget:Controls",
            widgetName: "Controls",
            name: "Controls",
            category: "essentials",
            essential: true,
            subtitle: "Quick Wi-Fi, volume slider, settings & compact toggle",
            expandedHeight: 48,
            compactHeight: 168,
            autoHide: false,
            defaultSlot: "bottom",
            optionsCount: 4,
            defaultConfig: {
                wifiHoverEnabled: true,
                soundHoverEnabled: true,
                osdEnabled: true,
                showInCompact: true
            }
        },
        // --- CLOCKS (6 templates matching full design showcase) ---
        {
            type: "chronograph",
            name: "Chronograph",
            category: "clocks",
            subtitle: "Analog chronograph with 3 live telemetry subdials",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 5,
            defaultConfig: {
                color: "white",
                showSecondHand: true,
                movement: "tick",
                dialLeft: "gpu",
                dialRight: "cpu",
                dialBottom: "ram",
                showInCompact: true
            }
        },
        {
            type: "rabbitClock",
            name: "Baroque Rabbit",
            category: "clocks",
            subtitle: "Ornate gilded medallion with stacked italic time & date",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 2,
            defaultConfig: {
                color: "gold",
                hour24: false,
                showInCompact: true
            }
        },
        {
            type: "modernRing",
            name: "Aura Ring",
            category: "clocks",
            subtitle: "Luminous conical gradient ring analog timepiece",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "accent",
                showSecondHand: true,
                movement: "sweep",
                showInCompact: true
            }
        },
        {
            type: "geometricClock",
            name: "Sacred Geometry",
            category: "clocks",
            subtitle: "Nested rotating polygons inside a 60-tick ring",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "white",
                hour24: false,
                movement: "sweep",
                showInCompact: true
            }
        },
        {
            type: "minimalDial",
            name: "Orbit Digital",
            category: "clocks",
            subtitle: "Minimal tick ring with centered digital dial",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "white",
                hour24: false,
                metric: "battery",
                showInCompact: true
            }
        },
        {
            type: "classicAnalog",
            name: "Bauhaus Dial",
            category: "clocks",
            subtitle: "Clean 12-3-6-9 analog face with precision ticks",
            expandedHeight: 156,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "dark",
                showSecondHand: true,
                movement: "tick",
                showInCompact: true
            }
        },
        // --- MEDIA (media player templates) ---
        {
            type: "widget:Lyrics",
            widgetName: "Lyrics",
            name: "Synced Lyrics",
            category: "media",
            subtitle: "Auto-shows synced song lyrics with delay sync popup",
            expandedHeight: 156,
            compactHeight: 48,
            autoHide: true,
            defaultSlot: "top",
            optionsCount: 1,
            defaultConfig: {
                color: "white"
            }
        },
        // --- WEATHER (editorial & typographic weather cards) ---
        {
            type: "editorialWeather",
            name: "Editorial Weather",
            category: "weather",
            subtitle: "Sans + serif conversational weather card matching LittlePond theme",
            expandedHeight: 156,
            compactHeight: 56,
            optionsCount: 4,
            defaultConfig: {
                color: "dark",
                units: "metric",
                showIcon: true,
                showInCompact: true
            }
        },
        // --- UTILITY (8 templates matching full design showcase) ---
        {
            type: "miniGauges",
            name: "Trio Gauges",
            category: "utility",
            subtitle: "Three sleek speedometer dials side by side",
            expandedHeight: 40,
            compactHeight: 74,
            optionsCount: 5,
            defaultConfig: {
                color: "white",
                slot1: "cpu",
                slot2: "gpu",
                slot3: "ram",
                showNumbers: false,
                showInCompact: true
            }
        },
        {
            type: "isoCubes",
            name: "Isometric Cubes",
            category: "utility",
            subtitle: "3D geometric vessels filled by live resource usage",
            expandedHeight: 78,
            compactHeight: 48,
            optionsCount: 4,
            defaultConfig: {
                color: "white",
                slot1: "cpu",
                slot2: "gpu",
                slot3: "ram",
                showInCompact: true
            }
        },
        {
            type: "pillBar",
            name: "Folded Track",
            category: "utility",
            subtitle: "Continuous folded stadium progress loop",
            expandedHeight: 40,
            compactHeight: 48,
            optionsCount: 2,
            defaultConfig: {
                color: "white",
                metric: "ram",
                showInCompact: true
            }
        },
        {
            type: "loopProgress",
            name: "Ribbon Meter",
            category: "utility",
            subtitle: "Looped ribbon progress track with percentage badge",
            expandedHeight: 56,
            compactHeight: 48,
            optionsCount: 2,
            defaultConfig: {
                color: "white",
                metric: "battery",
                showInCompact: true
            }
        },
        {
            type: "gpuRadar",
            name: "Radar Gauge",
            category: "utility",
            subtitle: "Semi-circular concentric radar sweep for system load",
            expandedHeight: 92,
            compactHeight: 48,
            optionsCount: 2,
            defaultConfig: {
                color: "white",
                metric: "gpu",
                showInCompact: true
            }
        },
        {
            type: "vineMetric",
            name: "Botanical Vine",
            category: "utility",
            subtitle: "Organic vine whose leaves bloom with live usage",
            expandedHeight: 38,
            compactHeight: 48,
            optionsCount: 2,
            defaultConfig: {
                color: "white",
                metric: "battery",
                showInCompact: true
            }
        },
        {
            type: "pipeCross",
            name: "Cross Pipes",
            category: "utility",
            subtitle: "Tall twin-branch architectural telemetry pipes",
            expandedHeight: 146,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "white",
                slot1: "cpu",
                slot2: "gpu",
                showInCompact: true
            }
        },
        {
            type: "pipeLoop",
            name: "Loop Pipes",
            category: "utility",
            subtitle: "Compact horizontal U-loop twin telemetry pipes",
            expandedHeight: 104,
            compactHeight: 48,
            optionsCount: 3,
            defaultConfig: {
                color: "white",
                slot1: "cpu",
                slot2: "ram",
                showInCompact: true
            }
        },
        // --- POND NATIVE WIDGETS (categorized into Media, Focus, Weather & Utility) ---
        {
            type: "widget:Weather",
            widgetName: "Weather",
            name: "Weather",
            category: "weather",
            subtitle: "Current weather, humidity & forecast popup",
            expandedHeight: 76,
            compactHeight: 60,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 0,
            defaultConfig: {}
        },
        {
            type: "widget:Obs",
            widgetName: "Obs",
            name: "OBS Studio",
            category: "media",
            subtitle: "Quick recording & streaming controls with live timer",
            expandedHeight: 48,
            compactHeight: 48,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 0,
            defaultConfig: {}
        },
        {
            type: "widget:Todo",
            widgetName: "Todo",
            name: "Todo",
            category: "focus",
            subtitle: "Quick task checklist popup right on your sidebar",
            expandedHeight: 72,
            compactHeight: 48,
            autoHide: false,
            defaultSlot: "top",
            optionsCount: 0,
            defaultConfig: {}
        },
        {
            type: "widget:BluetoothBattery",
            widgetName: "BluetoothBattery",
            name: "Bluetooth Battery",
            category: "utility",
            subtitle: "Auto-shows battery rings for connected Bluetooth devices",
            expandedHeight: 112,
            compactHeight: 48,
            autoHide: true,
            defaultSlot: "bottom",
            optionsCount: 0,
            defaultConfig: {}
        },
        {
            type: "widget:QuickBar",
            widgetName: "QuickBar",
            name: "Quick Bar",
            category: "utility",
            subtitle: "Quick Do Not Disturb toggle and battery status pill",
            expandedHeight: 48,
            compactHeight: 48,
            autoHide: false,
            defaultSlot: "bottom",
            optionsCount: 0,
            defaultConfig: {}
        },
        {
            type: "widget:Screenshot",
            widgetName: "Screenshot",
            name: "Screenshot",
            category: "utility",
            subtitle: "Auto-shows screenshot preview with Copy'd pill, re-copy & drag-and-drop",
            expandedHeight: 104,
            compactHeight: 48,
            autoHide: true,
            defaultSlot: "bottom",
            optionsCount: 0,
            defaultConfig: {}
        }
    ]

    function isNativeWidget(type: string): bool {
        return typeof type === "string" && type.indexOf("widget:") === 0
    }

    function isEssentialWidget(type: string): bool {
        if (!isNativeWidget(type))
            return false
        const tpl = getTemplate(type)
        return !!(tpl && tpl.type === type && tpl.category === "essentials")
    }

    function nativeWidgetName(type: string): string {
        return isNativeWidget(type) ? type.slice(7) : ""
    }

    function getTemplate(type: string): var {
        for (let i = 0; i < templates.length; i++) {
            if (templates[i].type === type)
                return templates[i]
        }
        return templates[0]
    }

    function getTemplatesByCategory(category: string): var {
        const out = []
        for (let i = 0; i < templates.length; i++) {
            if (templates[i].category === category)
                out.push(templates[i])
        }
        return out
    }

    function cloneConfig(type: string, overrides: var): var {
        const tpl = getTemplate(type)
        const base = ({})
        const def = tpl ? tpl.defaultConfig : ({})
        for (const k in def)
            base[k] = def[k]
        if (overrides && typeof overrides === "object") {
            for (const o in overrides)
                base[o] = overrides[o]
        }
        return base
    }

    function getColorPreset(colorId: string): var {
        for (let i = 0; i < colorPresets.length; i++) {
            if (colorPresets[i].id === colorId)
                return colorPresets[i]
        }
        return colorPresets[1]
    }

    function nextOptionId(list: var, currentId: string): string {
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === currentId)
                return list[(i + 1) % list.length].id
        }
        return list[0].id
    }

    function optionLabel(list: var, currentId: string): string {
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === currentId)
                return list[i].label
        }
        return String(currentId || "")
    }
}
