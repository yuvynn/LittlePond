pragma Singleton

import QtQuick

QtObject {
    id: winAccentState

    property color accentDark: "#94B5AF"
    property color accentLight: "#3D5A52"
    property color accentBase: "#486860"

    function contrastOn(c: color): color {
        const lum = 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
        return lum > 0.50 ? "#141414" : "#FFFFFF"
    }
}
