import QtQuick

QtObject {
    id: sel

    property list<var> items: []
    property var selection: ({})
    readonly property int selectionCount: Object.keys(selection).length

    function isSelected(path: string): bool { return selection[path] === true; }

    function selectOnly(path: string): void {
        var m = {};
        m[path] = true;
        selection = m;
    }

    function selectAll(): void {
        var m = {};
        for (var i = 0; i < items.length; i++) m[items[i].path] = true;
        selection = m;
    }

    function clearSelection(): void {
        if (selectionCount > 0) selection = ({});
    }

    function toggleSelect(path: string): void {
        var src = selection;
        var had = Boolean(src[path]);
        var m = {};
        for (var k in src) {
            if (!had || k !== path) m[k] = src[k];
        }
        if (!had) m[path] = true;
        selection = m;
    }

    function selectedItems(): list<var> {
        var out = [];
        for (var i = 0; i < items.length; i++)
            if (selection[items[i].path] === true) out.push(items[i]);
        return out;
    }

    function pruneForItems(list: list<var>): void {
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
