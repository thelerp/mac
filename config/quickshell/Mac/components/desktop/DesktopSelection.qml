import QtQuick
import "DesktopFormat.js" as DesktopFormat

QtObject {
    id: sel

    property var items: []
    property var selection: ({})
    readonly property int selectionCount: Object.keys(selection).length

    function isSelected(path) { return selection[path] === true; }

    function selectOnly(path) {
        var m = {};
        m[path] = true;
        selection = m;
    }

    function selectAll() {
        var m = {};
        for (var i = 0; i < items.length; i++) m[items[i].path] = true;
        selection = m;
    }

    function clearSelection() {
        if (selectionCount > 0) selection = ({});
    }

    function toggleSelect(path) {
        var m = DesktopFormat.cloneObj(selection);
        if (m[path]) delete m[path]; else m[path] = true;
        selection = m;
    }

    function selectedItems() {
        var out = [];
        for (var i = 0; i < items.length; i++)
            if (selection[items[i].path] === true) out.push(items[i]);
        return out;
    }

    function pruneForItems(list) {
        if (selectionCount === 0) return;
        var alive = {}, m = {}, changed = false;
        for (var i = 0; i < list.length; i++) alive[list[i].path] = true;
        for (var k in selection) {
            if (alive[k]) m[k] = true;
            else changed = true;
        }
        if (changed) selection = m;
    }
}
