pragma Singleton
import QtQml
import Quickshell.Io

QtObject {
    function write(path, text) {
        FileDisk.write(path, text);
        return true;
    }
}
