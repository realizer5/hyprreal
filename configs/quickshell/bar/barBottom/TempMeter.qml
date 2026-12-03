import QtQuick
import "../../theme"
import "../../services"

// Hottest thermal zone, in the same ring style as CPU and RAM. Hovering shows
// just the number (the unit is implied), so it stays inside the small gauge.
Gauge {
    value:      TempService.celsius
    maxValue:   100
    suffix:     ""
    icon:       ""

    // Softened Solarized pink: sits between the cyan and red meters.
    trackColor: Theme.accentPurple
    fillColor:  Theme.highlightPurple

    visible: TempService.available
}
