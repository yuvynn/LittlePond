import QtQuick
import Yasb

Item {
    id: root

    property bool fastSweep: false
    property var now: new Date()
    property int tick: 0

    readonly property real cpuPercent: (cpuMon.data && cpuMon.data.percent) ? Number(cpuMon.data.percent.total || 0) : 0
    readonly property real gpuPercent: (gpuMon.available && gpuMon.data) ? Number(gpuMon.data.utilization || 0) : 0
    readonly property int gpuTemp: (gpuMon.available && gpuMon.data) ? Math.round(Number(gpuMon.data.temp || 0)) : 0
    readonly property real ramPercent: (memMon.data && memMon.data.virtual) ? Number(memMon.data.virtual.percent || 0) : 0
    readonly property real batteryPercent: (batMon.available && batMon.data) ? Number(batMon.data.percent || 0) : 100
    readonly property bool batteryCharging: !!(batMon.available && batMon.data && batMon.data.charging)

    readonly property real hours: now.getHours()
    readonly property real minutes: now.getMinutes()
    readonly property real seconds: now.getSeconds()
    readonly property real millis: now.getMilliseconds()
    readonly property real smoothSeconds: seconds + millis / 1000.0

    function metricValue(key: string): real {
        if (key === "cpu") return Math.max(0, Math.min(100, cpuPercent))
        if (key === "gpu") return Math.max(0, Math.min(100, gpuPercent))
        if (key === "ram") return Math.max(0, Math.min(100, ramPercent))
        if (key === "battery") return Math.max(0, Math.min(100, batteryPercent))
        if (key === "seconds") return (seconds / 60.0) * 100.0
        return 0
    }

    function metricLabel(key: string): string {
        if (key === "cpu") return "CPU"
        if (key === "gpu") return "GPU"
        if (key === "ram") return "RAM"
        if (key === "battery") return "BAT"
        if (key === "seconds") return "SEC"
        return String(key || "").toUpperCase()
    }

    function metricShortNumber(key: string): string {
        return String(Math.round(metricValue(key)))
    }

    CpuMonitor {
        id: cpuMon
        updateInterval: 1500
    }

    GpuMonitor {
        id: gpuMon
        updateInterval: 2000
    }

    MemoryMonitor {
        id: memMon
        updateInterval: 2000
    }

    BatteryMonitor {
        id: batMon
        updateInterval: 5000
    }

    Timer {
        interval: root.fastSweep ? 50 : 1000
        running: true
        repeat: true
        onTriggered: {
            root.now = new Date()
            root.tick++
        }
    }
}
