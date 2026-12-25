pragma ComponentBehavior: Bound
import QtQuick

BarPopover {
    id: pop
    popKey: "vol"
    anchorOffset: 0
    minHeight: 120
    fallbackHeight: 162
    clampToPanelHeight: true
    bodyComponent: Component { SoundContent { host: pop.host; panel: pop.panel; pp: pop.barPal; gx: pop.glassCtx } }
}
