import QtQuick
import Quickshell
import Quickshell.Io
import LerpCore
import "DesktopFormat.js" as DesktopFormat

Scope {
    id: store

    required property var app
    property var places: ({})

    FileView {
        id: placeFile
        path: Paths.config("lerp/desktop.json")
        watchChanges: true
        printErrors: false
        property bool writingPlaces: false
        property bool reloadPending: false
        onFileChanged: {
            if (writingPlaces) { reloadPending = true; return; }
            reload();
        }
        onLoaded: { try { store.places = JSON.parse(text()); } catch (e) { store.places = ({}); } }
    }

    Timer {
        id: placeWriteGuard
        interval: 600
        onTriggered: {
            placeFile.writingPlaces = false;
            if (placeFile.reloadPending) { placeFile.reloadPending = false; placeFile.reload(); }
        }
    }

    function savePlaces() {
        placeFile.writingPlaces = true;
        placeFile.setText(JSON.stringify(places, null, 2));
        placeWriteGuard.restart();
    }

    function setPlace(name, screenName, x, y) {
        var m = DesktopFormat.cloneObj(places);
        m[app.positionKey(screenName, name)] = { x: x, y: y };
        places = m;
        savePlaces();
    }

    function setPlaces(screenName, byName) {
        var m = DesktopFormat.cloneObj(places);
        for (var n in byName) m[app.positionKey(screenName, n)] = byName[n];
        places = m;
        savePlaces();
    }
}
