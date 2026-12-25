pragma ComponentBehavior: Bound
import QtQuick

BarPopover {
    id: pop
    popKey: "wifi"
    fallbackHeight: 120
    bodyComponent: Component { WifiContent { host: pop.host; panel: pop.panel; pp: pop.barPal } }
}
