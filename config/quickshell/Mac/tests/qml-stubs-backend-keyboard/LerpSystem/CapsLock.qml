pragma Singleton
import QtQml

QtObject {
    property bool available: false
    property bool active: false

    function reset() {
        available = false;
        active = false;
    }
}
