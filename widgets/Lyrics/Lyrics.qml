pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "../Shared"

// PondOS Synced Lyrics sidebar widget:
// - Appears below Media ONLY when active media is a song with synced lyrics
// - Fetches synced LRC from free/open-source APIs (LRCLIB, NetEase, KuGou) via fetch_lyrics.py
// - Click to open LyricsPopup with synced lines and per-track sync delay control
Item {
    id: pondLyrics

    component Settings: QtObject {
        required property Theme theme
        property int popupGap: 10
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
    }

    required property BarBase bar
    property var config: ({})
    readonly property string colorId: (config && config.color) ? String(config.color) : "white"
    readonly property color lyricTextColor: {
        switch (colorId) {
        case "dark":   return "#E7E7EC"
        case "gold":   return "#E7C46D"
        case "accent": return "#CBA6F7"
        case "mint":   return "#A6E3A1"
        case "coral":  return "#FAB387"
        default:       return style.sidebarForeground
        }
    }
    readonly property color popupLyricTextColor: colorId === "white" ? style.text : lyricTextColor
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: pondLyrics.theme
    }
    readonly property PondStyle style: PondStyle {
        theme: pondLyrics.theme
        overrideName: ("activePondTheme" in pondLyrics.bar) ? pondLyrics.bar.activePondTheme : ""
    }

    readonly property real cardWidth: ("cardWidth" in bar) ? bar.cardWidth : style.cardExpandedWidth
    readonly property real collapseProgress: ("collapseProgress" in bar) ? bar.collapseProgress : 0
    readonly property real widthProgress: style.collapseWidth(collapseProgress)
    readonly property real heightProgress: style.collapseHeight(collapseProgress)
    readonly property bool collapsed: collapseProgress >= 0.56

    readonly property var _installedFontSet: {
        const set = ({})
        const fams = Qt.fontFamilies()
        for (let i = 0; i < fams.length; ++i)
            set[fams[i]] = true
        return set
    }
    readonly property string lyricLatinFont: _installedFontSet["IBM Plex Sans"] ? "IBM Plex Sans" : style.bodyFontFamily
    readonly property string lyricKrFont: _installedFontSet["IBM Plex Sans KR"] ? "IBM Plex Sans KR" : (_installedFontSet["Pretendard"] ? "Pretendard" : "Malgun Gothic")
    readonly property string lyricJpFont: _installedFontSet["IBM Plex Sans JP"] ? "IBM Plex Sans JP" : (_installedFontSet["Pretendard JP"] ? "Pretendard JP" : "Yu Gothic UI")
    readonly property string lyricScFont: _installedFontSet["IBM Plex Sans SC"] ? "IBM Plex Sans SC" : (_installedFontSet["Noto Sans SC"] ? "Noto Sans SC" : "Microsoft YaHei UI")

    function lyricFontFamily(text: string): string {
        if (!text || text.length === 0)
            return lyricLatinFont
        if (/[\uAC00-\uD7AF\u1100-\u11FF\u3130-\u318F]/.test(text))
            return lyricKrFont
        if (/[\u3040-\u30FF\u31F0-\u31FF]/.test(text))
            return lyricJpFont
        if (/[\u4E00-\u9FFF\u3400-\u4DBF]/.test(text))
            return lyricScFont
        return lyricLatinFont
    }

    function lyricFontWeight(text: string, latinWeight: int, cjkWeight: int): int {
        if (text && /[\uAC00-\uD7AF\u1100-\u11FF\u3130-\u318F\u3040-\u30FF\u31F0-\u31FF\u4E00-\u9FFF\u3400-\u4DBF]/.test(text))
            return cjkWeight
        return latinWeight
    }

    DataFolder {
        id: dataFolder
    }

    readonly property string offsetsPath: dataFolder.file("offsets.json")
    readonly property string cacheDirPath: dataFolder.file("cache")
    property var savedOffsets: readSavedOffsets()

    function readSavedOffsets(): var {
        const raw = FileStore.read(offsetsPath)
        if (raw && raw.trim().length > 0) {
            try {
                const parsed = JSON.parse(raw)
                if (parsed && typeof parsed === "object")
                    return parsed
            } catch (e) {}
        }
        return ({})
    }

    function saveOffsetsToDisk() {
        try {
            FileStore.write(offsetsPath, JSON.stringify(savedOffsets, null, 2))
        } catch (e) {}
    }

    function trackOffsetKey(): string {
        return `${(player.artist || "").trim().toLowerCase()}|${(player.title || "").trim().toLowerCase()}`
    }

    NowPlaying {
        id: player
        positionInterval: 200
    }

    property bool lyricFound: false
    property string lyricSource: ""
    property string matchedTitle: ""
    property string matchedArtist: ""
    property var lines: []
    property bool wordSynced: false
    property real syncOffsetSec: 0
    property string activeTrackKey: ""
    property string pendingFetchKey: ""
    property var lyricsPopup: null
    property real smoothPosition: 0
    property real lineEnterFade: 1
    property int syncedLineIndex: -1

    readonly property real effectivePosition: Math.max(0, smoothPosition + syncOffsetSec)

    readonly property bool isInstrumentalNow: {
        if (!lyricFound || !lines || lines.length === 0)
            return false
        if (activeLineIndex < 0)
            return true
        const cur = lines[activeLineIndex]
        const txt = (cur.text || "").trim()
        if (!txt || /^[\s♪♫~•.…\-*()\[\]]+$/.test(txt) || /^\[?\s*instrumental\s*\]?$/i.test(txt))
            return true
        const hasExplicitDuration = !!(cur.duration && cur.duration > 0.25)
        const curEnd = cur.time + estimatedSingDuration(activeLineIndex)
        const nextStart = (activeLineIndex + 1 < lines.length)
            ? lines[activeLineIndex + 1].time
            : (player.duration > curEnd ? player.duration : curEnd + 10)
        // Require a genuine instrumental break so normal vocal holds/pauses don't flip to notes
        const minInstrumentalGap = hasExplicitDuration ? 5.0 : 8.0
        return (nextStart - curEnd >= minInstrumentalGap)
            && effectivePosition >= (curEnd + 1.0)
            && effectivePosition < (nextStart - 0.2)
    }

    function estimatedSingDuration(idx: int): real {
        if (!lines || idx < 0 || idx >= lines.length)
            return 2.0
        const curLine = lines[idx]
        if (curLine.duration && curLine.duration > 0.25)
            return curLine.duration
        const nextLine = (idx + 1 < lines.length) ? lines[idx + 1] : null
        const gap = nextLine
            ? Math.max(0.45, nextLine.time - curLine.time)
            : Math.max(1.5, (player.duration > curLine.time ? Math.min(5.0, player.duration - curLine.time) : 3.5))
        const charCount = (curLine.text || "").trim().length
        const vocalEstimate = Math.max(0.75, charCount * 0.068)
        if (gap <= 0.8)
            return gap * 0.92
        return Math.max(0.65, Math.min(gap * 0.88, vocalEstimate))
    }

    FrameAnimation {
        running: pondLyrics.shown && player.available && player.playing
        onTriggered: {
            pondLyrics.smoothPosition += frameTime
        }
    }

    // Replaced direct scroll handler in onActiveLineIndexChanged above
    NumberAnimation {
        id: cardScrollAnim
        target: cardLyricsList
        property: "contentY"
        duration: 360
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: lineEnterAnim
        target: pondLyrics
        property: "lineEnterFade"
        from: 0.35
        to: 1.0
        duration: 220
        easing.type: Easing.OutCubic
    }

    function buildWordTokensForLine(idx: int): var {
        if (!lines || idx < 0 || idx >= lines.length)
            return []
        const curLine = lines[idx]
        const lineStart = curLine.time
        const lineDur = estimatedSingDuration(idx)
        const wordsList = (curLine.words && curLine.words.length > 0) ? curLine.words : null

        if (wordsList) {
            const grouped = []
            let bufText = ""
            let bufStart = -1
            let bufEnd = 0

            for (let i = 0; i < wordsList.length; i++) {
                const w = wordsList[i]
                const txt = String(w.text || "")
                const ws = Number(w.time || lineStart)
                const we = ws + Math.max(0.04, Number(w.duration || 0.08))
                if (bufStart < 0)
                    bufStart = ws
                bufText += txt
                bufEnd = Math.max(bufEnd, we)
                if (/\s$/.test(txt)) {
                    grouped.push({ text: bufText, time: bufStart, endTime: bufEnd })
                    bufText = ""
                    bufStart = -1
                    bufEnd = 0
                }
            }
            if (bufText.length > 0) {
                grouped.push({ text: bufText, time: bufStart < 0 ? lineStart : bufStart, endTime: Math.max(bufEnd, (bufStart < 0 ? lineStart : bufStart) + 0.08) })
            }
            if (grouped.length > 0)
                return grouped
        }

        // Fallback for line-level LRC: split into words with proportional timing across lineDur
        const rawText = String(curLine.text || "").trim()
        if (!rawText)
            return []
        const parts = rawText.split(/\s+/)
        let totalChars = 0
        for (let i = 0; i < parts.length; i++)
            totalChars += Math.max(1, parts[i].length)
        const out = []
        let cursor = lineStart
        for (let i = 0; i < parts.length; i++) {
            const wordStr = (i < parts.length - 1) ? (parts[i] + " ") : parts[i]
            const wDur = Math.max(0.08, (Math.max(1, parts[i].length) / Math.max(1, totalChars)) * lineDur)
            out.push({ text: wordStr, time: cursor, endTime: cursor + wDur })
            cursor += wDur
        }
        return out
    }

    readonly property var activeWordTokens: buildWordTokensForLine(activeLineIndex)

    function wordFadeOpacity(wordData: var): real {
        if (activeLineIndex < 0 || !wordData)
            return 0
        const t = effectivePosition
        const leadIn = 0.06
        const startT = wordData.time - leadIn
        const endT = Math.max(wordData.time + 0.06, wordData.endTime)
        if (t <= startT)
            return 0
        if (t >= endT)
            return 1
        const p = (t - startT) / (endT - startT)
        return p * p * (3 - 2 * p)
    }

    readonly property string displayTitle: matchedTitle !== "" ? matchedTitle : (player.title || "Unknown Track")
    readonly property string displayArtist: matchedArtist !== "" ? matchedArtist : (player.artist || "")
    readonly property bool canSeek: player.canSeek

    readonly property string formattedOffset: {
        const v = Math.round(syncOffsetSec * 100) / 100
        const sign = v > 0.001 ? "+" : (v < -0.001 ? "-" : "")
        return `${sign}${Math.abs(v).toFixed(2)} s`
    }

    readonly property int activeLineIndex: {
        if (!lyricFound || !lines || lines.length === 0)
            return -1
        const eff = effectivePosition
        let idx = -1
        for (let i = 0; i < lines.length; i++) {
            if (lines[i].time <= eff + 0.03)
                idx = i
            else
                break
        }
        return idx
    }

    readonly property string currentLineText: {
        if (!lyricFound || !lines || lines.length === 0)
            return ""
        if (activeLineIndex >= 0 && activeLineIndex < lines.length)
            return lines[activeLineIndex].text
        return lines[0].text
    }

    readonly property string nextLineText: {
        if (!lyricFound || !lines || lines.length === 0)
            return ""
        const nextIdx = activeLineIndex < 0 ? (lines.length > 1 ? 1 : -1) : activeLineIndex + 1
        if (nextIdx >= 0 && nextIdx < lines.length)
            return lines[nextIdx].text
        return ""
    }

    function adjustOffset(delta: real) {
        const next = Math.max(-15, Math.min(15, Math.round((syncOffsetSec + delta) * 100) / 100))
        syncOffsetSec = next
        const k = trackOffsetKey()
        if (k !== "|") {
            const copy = Object.assign({}, savedOffsets)
            if (Math.abs(next) < 0.001)
                delete copy[k]
            else
                copy[k] = next
            savedOffsets = copy
            saveOffsetsToDisk()
        }
    }

    function resetOffset() {
        syncOffsetSec = 0
        const k = trackOffsetKey()
        if (k !== "|" && (k in savedOffsets)) {
            const copy = Object.assign({}, savedOffsets)
            delete copy[k]
            savedOffsets = copy
            saveOffsetsToDisk()
        }
    }

    function seekToLine(lineTimeSec: real) {
        if (player.canSeek)
            player.seek(Math.max(0, lineTimeSec - syncOffsetSec))
    }

    function scriptPath(): string {
        let p = Qt.resolvedUrl("fetch_lyrics.py").toString()
        if (p.startsWith("file:///"))
            p = p.slice(8)
        else if (p.startsWith("file://"))
            p = p.slice(7)
        return decodeURIComponent(p).replace(/\//g, "\\")
    }

    function triggerTrackLookup() {
        const key = trackOffsetKey()
        if (key === activeTrackKey && key !== "")
            return
        activeTrackKey = key
        lyricFound = false
        wordSynced = false
        lyricSource = ""
        matchedTitle = ""
        matchedArtist = ""
        lines = []
        smoothPosition = player.position || 0
        syncOffsetSec = (key in savedOffsets) ? Number(savedOffsets[key] || 0) : 0

        if (!player.available || player.title.trim() === "") {
            fetchDebounce.stop()
            if (fetchProc.running)
                fetchProc.kill()
            if (lyricsPopup && lyricsPopup.visible)
                lyricsPopup.close()
            return
        }
        fetchDebounce.restart()
    }

    Timer {
        id: fetchDebounce
        interval: 280
        onTriggered: {
            if (!player.available || player.title.trim() === "")
                return
            if (fetchProc.running)
                fetchProc.kill()
            pondLyrics.pendingFetchKey = pondLyrics.activeTrackKey
            fetchProc.command = [
                "python",
                pondLyrics.scriptPath(),
                "--title", player.title || "",
                "--artist", player.artist || "",
                "--album", player.albumTitle || "",
                "--duration", String(player.duration || 0),
                "--cache-dir", pondLyrics.cacheDirPath
            ]
            fetchProc.run()
        }
    }

    Process {
        id: fetchProc
        format: "json"
        encoding: "utf-8"
        onFailed: err => {
            console.warn("Lyrics fetchProc failed:", err, "errOut:", fetchProc.errorOutput)
        }
        onFinished: {
            if (pondLyrics.pendingFetchKey !== pondLyrics.activeTrackKey)
                return
            const res = fetchProc.data
            if (!res || !res.found || !res.lines || res.lines.length === 0) {
                pondLyrics.lyricFound = false
                pondLyrics.wordSynced = false
                pondLyrics.lines = []
                if (pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible)
                    pondLyrics.lyricsPopup.close()
                return
            }
            const parsedLines = []
            for (let i = 0; i < res.lines.length; i++) {
                const it = res.lines[i]
                if (it && it.text !== undefined) {
                    parsedLines.push({
                        time: Number(it.time || 0),
                        duration: Number(it.duration || 0),
                        text: String(it.text),
                        words: Array.isArray(it.words) ? it.words : []
                    })
                }
            }
            if (parsedLines.length === 0) {
                pondLyrics.lyricFound = false
                pondLyrics.wordSynced = false
                pondLyrics.lines = []
                return
            }
            pondLyrics.lyricSource = String(res.source || "")
            pondLyrics.wordSynced = Boolean(res.wordSynced)
            pondLyrics.matchedTitle = String(res.title || "")
            pondLyrics.matchedArtist = String(res.artist || "")
            pondLyrics.lines = parsedLines
            pondLyrics.smoothPosition = player.position || 0
            pondLyrics.lyricFound = true
        }
    }

    Connections {
        target: player
        function onAvailableChanged() { pondLyrics.triggerTrackLookup() }
        function onTitleChanged() { pondLyrics.triggerTrackLookup() }
        function onArtistChanged() { pondLyrics.triggerTrackLookup() }
        function onAlbumTitleChanged() { pondLyrics.triggerTrackLookup() }
        function onDurationChanged() { pondLyrics.triggerTrackLookup() }
        function onPlayingChanged() {
            pondLyrics.smoothPosition = player.position || 0
        }
        function onPositionChanged() {
            const pos = player.position || 0
            const diff = pos - pondLyrics.smoothPosition
            if (!player.playing || Math.abs(diff) > 0.45)
                pondLyrics.smoothPosition = pos
            else
                pondLyrics.smoothPosition += diff * 0.25
        }
    }

    function placePopup(pop: var) {
        const start = mapToGlobal(0, 0)
        const screen = pondLyrics.Screen
        const margin = 10
        const px = bar.edge === "right"
            ? start.x - pop.width - settings.popupGap
            : start.x + cardWidth + settings.popupGap
        let py = start.y - pop.topInset
        py = Math.max(screen.virtualY + margin, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - pop.height - margin))
        pop.x = Math.round(Math.max(screen.virtualX + margin, Math.min(px, screen.virtualX + screen.width - pop.width - margin)))
        pop.y = Math.round(py)
    }

    function ensurePopup() {
        if (lyricsPopup)
            return lyricsPopup
        const comp = Qt.createComponent(Qt.resolvedUrl("LyricsPopup.qml"))
        if (comp.status !== Component.Ready) {
            console.warn("LyricsPopup load error:", comp.errorString())
            return null
        }
        lyricsPopup = comp.createObject(pondLyrics, {
            anchor: pondLyrics,
            theme: pondLyrics.theme,
            font: pondLyrics.theme.popup.font,
            style: pondLyrics.style,
            lyricsWidget: pondLyrics,
            openDuration: pondLyrics.settings.popupOpenDuration,
            closeDuration: pondLyrics.settings.popupCloseDuration
        })
        return lyricsPopup
    }

    function togglePopup() {
        if (!shown)
            return
        const pop = ensurePopup()
        if (!pop)
            return
        if (pop.visible) {
            pop.close()
            if ("activePopup" in bar && bar.activePopup === "lyrics")
                bar.activePopup = ""
            return
        }
        if ("activePopup" in bar)
            bar.activePopup = "lyrics"
        placePopup(pop)
        pop.open()
    }

    readonly property bool shown: player.available && lyricFound && lines.length > 0
    property real expandedTargetHeight: shown ? style.cardExpandedWidth : 0
    property real collapsedTargetHeight: shown ? 48 : 0

    function scrollCardToActive(immediate: bool) {
        if (!cardLyricsList || lines.length === 0)
            return
        const idx = Math.max(0, activeLineIndex)
        const item = cardLyricsList.itemAtIndex(idx)
        let targetY = cardLyricsList.contentY
        if (item) {
            targetY = item.y - Math.max(0, (cardLyricsList.height - item.height) * 0.5)
        } else {
            cardLyricsList.positionViewAtIndex(idx, ListView.Center)
            return
        }
        const minY = -cardLyricsList.topMargin
        const maxY = Math.max(minY, cardLyricsList.contentHeight + cardLyricsList.bottomMargin - cardLyricsList.height)
        const clamped = Math.max(minY, Math.min(maxY, targetY))
        cardScrollAnim.stop()
        if (immediate) {
            cardLyricsList.contentY = clamped
        } else {
            cardScrollAnim.to = clamped
            cardScrollAnim.restart()
        }
    }

    onActiveLineIndexChanged: {
        if (activeLineIndex !== syncedLineIndex) {
            syncedLineIndex = activeLineIndex
            if (activeLineIndex >= 0) {
                lineEnterFade = 0.35
                lineEnterAnim.restart()
            }
        }
        Qt.callLater(() => pondLyrics.scrollCardToActive(false))
    }

    onLinesChanged: Qt.callLater(() => pondLyrics.scrollCardToActive(true))

    implicitWidth: cardWidth
    implicitHeight: shown ? Math.round(style.lerp(expandedTargetHeight, collapsedTargetHeight, heightProgress)) : 0
    width: implicitWidth
    height: implicitHeight
    visible: height > 0

    Component.onCompleted: {
        ensurePopup()
        triggerTrackLookup()
    }
    Component.onDestruction: {
        if (lyricsPopup) {
            lyricsPopup.hide()
            lyricsPopup.destroy()
            lyricsPopup = null
        }
    }

    Connections {
        target: pondLyrics.bar
        ignoreUnknownSignals: true
        function onActivePopupChanged() {
            if ("activePopup" in pondLyrics.bar && pondLyrics.bar.activePopup !== "lyrics" && pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible)
                pondLyrics.lyricsPopup.close()
        }
    }

    Connections {
        target: pondLyrics.Window.window
        function onVisibleChanged() {
            if (!pondLyrics.Window.window?.visible && pondLyrics.lyricsPopup)
                pondLyrics.lyricsPopup.hide()
        }
        function onXChanged() { if (pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible) pondLyrics.placePopup(pondLyrics.lyricsPopup) }
        function onYChanged() { if (pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible) pondLyrics.placePopup(pondLyrics.lyricsPopup) }
    }

    Connections {
        target: pondLyrics.lyricsPopup
        function onVisibleChanged() {
            if (pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible)
                pondLyrics.placePopup(pondLyrics.lyricsPopup)
            else if (pondLyrics.lyricsPopup && !pondLyrics.lyricsPopup.visible && "activePopup" in pondLyrics.bar && pondLyrics.bar.activePopup === "lyrics")
                pondLyrics.bar.activePopup = ""
        }
    }

    PondCard {
        id: card

        x: 0
        y: 0
        width: pondLyrics.cardWidth
        height: parent.height
        style: pondLyrics.style
        collapseWidthProgress: pondLyrics.widthProgress
        visible: pondLyrics.shown

        // Expanded square card (156x156): scrollable synced lyrics with top & bottom edge gradient fade + blur
        Item {
            id: expandedCol

            x: 10
            y: 4
            width: Math.max(0, card.width - 20)
            height: Math.max(0, card.height - 8)
            visible: !pondLyrics.collapsed
            opacity: pondLyrics.collapseProgress < 0.56 ? 1 : 0

            // Instrumental / non-lyric 3 eighth-note indicator centered in square
            Item {
                visible: pondLyrics.isInstrumentalNow
                anchors.fill: parent

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    Repeater {
                        model: 3
                        delegate: PondIcon {
                            id: instNote
                            required property int index
                            style: pondLyrics.style
                            size: 20
                            source: Qt.resolvedUrl("instrumental-note.svg")
                            tintColor: pondLyrics.style.sidebarForeground
                            tinted: true
                            forceTint: true
                            opacity: {
                                if (!player.playing)
                                    return 0.36
                                const phase = (pondLyrics.effectivePosition * 2.2 - instNote.index * 0.35) * Math.PI
                                return 0.30 + 0.25 * (0.5 + 0.5 * Math.sin(phase))
                            }
                        }
                    }
                }
            }

            // Static vertical alpha mask so top & bottom edges fade smoothly without harsh clipping
            Rectangle {
                id: cardEdgeMaskItem

                width: maskedLyricViewport.width
                height: maskedLyricViewport.height
                onWidthChanged: cardEdgeMask.scheduleUpdate()
                onHeightChanged: cardEdgeMask.scheduleUpdate()

                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.00; color: "#00FFFFFF" }
                    GradientStop { position: 0.18; color: "#FFFFFFFF" }
                    GradientStop { position: 0.82; color: "#FFFFFFFF" }
                    GradientStop { position: 1.00; color: "#00FFFFFF" }
                }
            }

            ShaderEffectSource {
                id: cardEdgeMask
                sourceItem: cardEdgeMaskItem
                hideSource: true
                live: false
                smooth: true
                visible: false
            }

            Item {
                id: maskedLyricViewport

                anchors.fill: parent
                visible: !pondLyrics.isInstrumentalNow
                layer.enabled: visible
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: cardEdgeMask
                }

                ListView {
                    id: cardLyricsList

                    anchors.fill: parent
                    topMargin: 32
                    bottomMargin: 32
                    spacing: 8
                    clip: true
                    interactive: false
                    boundsBehavior: Flickable.StopAtBounds
                    model: pondLyrics.lines

                    onHeightChanged: Qt.callLater(() => pondLyrics.scrollCardToActive(true))

                    delegate: Item {
                        id: cardLineItem

                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: index === pondLyrics.activeLineIndex
                        readonly property bool isPast: pondLyrics.activeLineIndex >= 0 && index < pondLyrics.activeLineIndex
                        readonly property var wordTokens: isCurrent
                            ? pondLyrics.buildWordTokensForLine(index)
                            : []

                        readonly property real viewH: Math.max(1, cardLyricsList.height)
                        readonly property real centerRel: (y - cardLyricsList.contentY + height * 0.5) / viewH
                        readonly property real edgeFactor: {
                            if (centerRel < 0.24) {
                                const t = Math.max(0, Math.min(1, (0.24 - centerRel) / 0.24))
                                return t * t * (3 - 2 * t)
                            }
                            if (centerRel > 0.76) {
                                const t = Math.max(0, Math.min(1, (centerRel - 0.76) / 0.24))
                                return t * t * (3 - 2 * t)
                            }
                            return 0
                        }
                        readonly property real edgeBlur: edgeFactor * 0.30

                        width: cardLyricsList.width
                        implicitHeight: (isCurrent ? cardWordWrap.implicitHeight : cardLineText.implicitHeight)
                        height: implicitHeight
                        opacity: 1.0 - edgeFactor * 0.55
                        layer.enabled: edgeBlur > 0.01
                        layer.effect: MultiEffect {
                            blurEnabled: true
                            blurMax: 6
                            blur: cardLineItem.edgeBlur
                        }

                        Text {
                            id: cardLineText
                            visible: !cardLineItem.isCurrent
                            width: parent.width
                            text: cardLineItem.modelData.text
                            wrapMode: Text.WordWrap
                            color: pondLyrics.lyricTextColor
                            opacity: cardLineItem.isPast ? 0.34 : 0.48
                            font.family: pondLyrics.lyricFontFamily(cardLineItem.modelData.text)
                            font.weight: pondLyrics.lyricFontWeight(cardLineItem.modelData.text, Font.Medium, Font.Normal)
                            font.pixelSize: 16
                        }

                        Item {
                            id: cardWordWrap
                            visible: cardLineItem.isCurrent
                            width: parent.width
                            implicitHeight: dimWordFlow.implicitHeight
                            height: implicitHeight

                            Flow {
                                id: dimWordFlow
                                width: parent.width
                                spacing: 0

                                Repeater {
                                    model: cardLineItem.isCurrent ? cardLineItem.wordTokens : []
                                    delegate: Text {
                                        required property var modelData
                                        text: modelData.text
                                        color: pondLyrics.lyricTextColor
                                        opacity: 0.34
                                        font.family: pondLyrics.lyricFontFamily(modelData.text)
                                        font.weight: pondLyrics.lyricFontWeight(modelData.text, Font.Medium, Font.Normal)
                                        font.pixelSize: 16
                                    }
                                }
                            }

                            MultiEffect {
                                anchors.fill: brightWordFlow
                                source: brightWordFlow
                                blurEnabled: true
                                blurMax: 6
                                blur: 0.42
                                colorization: 1.0
                                colorizationColor: pondLyrics.lyricTextColor
                                opacity: 0.42
                            }

                            Flow {
                                id: brightWordFlow
                                width: parent.width
                                spacing: 0

                                Repeater {
                                    model: cardLineItem.isCurrent ? cardLineItem.wordTokens : []
                                    delegate: Text {
                                        required property var modelData
                                        text: modelData.text
                                        color: pondLyrics.lyricTextColor
                                        opacity: pondLyrics.wordFadeOpacity(modelData) * 0.98
                                        font.family: pondLyrics.lyricFontFamily(modelData.text)
                                        font.weight: pondLyrics.lyricFontWeight(modelData.text, Font.Medium, Font.Normal)
                                        font.pixelSize: 16
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Compact mode: centered lyrics icon
        PondIcon {
            anchors.centerIn: parent
            visible: pondLyrics.collapsed
            opacity: pondLyrics.collapseProgress >= 0.56 ? 0.9 : 0
            style: pondLyrics.style
            size: 18
            source: Qt.resolvedUrl("lyrics.svg")
            tintColor: (pondLyrics.lyricsPopup && pondLyrics.lyricsPopup.visible)
                ? pondLyrics.style.accent
                : pondLyrics.style.sidebarForeground
            tinted: true
            forceTint: true
        }

        HoverHandler {
            id: cardHover
            enabled: pondLyrics.shown
            cursorShape: Qt.PointingHandCursor
        }

        ToolTip.visible: pondLyrics.collapsed && cardHover.hovered && pondLyrics.currentLineText !== ""
        ToolTip.delay: 350
        ToolTip.text: pondLyrics.currentLineText

        TapHandler {
            enabled: pondLyrics.shown
            onTapped: pondLyrics.togglePopup()
        }
    }
}
