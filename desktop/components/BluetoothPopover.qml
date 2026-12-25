pragma ComponentBehavior: Bound
import QtQuick

BarPopover {
    id: pop
    popKey: "bt"
    bodyComponent: Component { BluetoothContent { host: pop.host; panel: pop.panel; pp: pop.barPal } }
}
