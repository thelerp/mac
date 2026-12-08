pragma Singleton
// The service copies this module; backend-display.test.sh replaces the token
// with its own temporary directory. FileView is faked, so the path is only an
// identifier and no directory needs to exist.
import QtQml

QtObject {
    readonly property string configHome: "__LERP_TEST_CONFIG_DIR__"
    readonly property string stateHome: "__LERP_TEST_CONFIG_DIR__/state"

    function config(relative) {
        return configHome + "/" + relative;
    }

    function state(relative) {
        return stateHome + "/" + relative;
    }
}
