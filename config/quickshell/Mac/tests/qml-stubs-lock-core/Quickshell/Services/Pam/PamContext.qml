import QtQuick
import "../../../testlib/Fixture.js" as F
import "../../../testlib/Registry.js" as Reg

Item {
    id: pam
    property string config: ""
    property string configDirectory: ""
    property bool responseRequired: false
    property var responses: []

    signal pamMessage()
    signal completed(int result)
    signal error(int error)

    Component.onCompleted: Reg.pam = pam

    function start() {
        Reg.record("pam", ["start", config, configDirectory]);
        if (F.fixture.pam.start === false) return false;
        responses = [];
        prompt.start();
        return true;
    }

    function respond(text) {
        responses.push(text);
        Reg.record("pam", ["respond"]);
    }

    function abort() {
        prompt.stop();
        done.stop();
        Reg.record("pam", ["abort"]);
    }

    function finish() {
        var r = F.fixture.pam.result;
        if (r === "hang") return;
        if (r === "error") pam.error(1);
        else if (r === "maxtries") pam.completed(3);
        else pam.completed(r === "success" ? 0 : 1);
    }

    Timer {
        id: prompt
        interval: 20
        onTriggered: {
            pam.responseRequired = true;
            pam.pamMessage();
            pam.responseRequired = false;
            done.start();
        }
    }

    Timer {
        id: done
        interval: 20
        onTriggered: pam.finish()
    }
}
