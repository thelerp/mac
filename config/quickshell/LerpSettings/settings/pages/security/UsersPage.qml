import QtQuick
import UI
import Quickshell
import Quickshell.Io
import "../.."
import LerpCore
import LerpCore.I18n
import LerpSettingsBackend

PageBase {
    id: page
    title: I18n.tr("Users & Groups")
    description: I18n.tr("Accounts on this computer.")
    helpLabel: I18n.tr("Users & Groups Help")

    property bool accountsServiceAvailable: false
    property bool actionBusy: false
    property string picError: ""
    property string actionError: ""
    property string selfUser: Quickshell.env("USER") || ""
    property int selfUid: -1
    property string autoLoginUser: ""
    property string autoLoginSrc: ""
    property var users: []
    property var selectedUser: null
    readonly property string selectedName: page.selectedUser ? (page.selectedUser.fullName || page.selectedUser.user) : ""
    readonly property int adminCount: {
        var count = 0;
        for (var i = 0; i < page.users.length; i++) {
            if (page.users[i] && page.users[i].isAdmin) count++;
        }
        return count;
    }
    readonly property bool selectedIsSoleAdmin: !!(page.selectedUser && page.selectedUser.isAdmin && page.adminCount <= 1)
    readonly property bool canEditSelectedAccountType: page.accountsServiceAvailable
                                                       && !page.actionBusy
                                                       && !!page.selectedUser
                                                       && !page.selectedUser.isSelf
                                                       && !page.selectedIsSoleAdmin

    property string editFullName: ""
    property bool _syncEditFullName: false
    property int newUserRole: 0         // 0 Standard, 1 Administrator
    property string newFullName: ""
    property string newAccountName: ""

    readonly property string homeDir: Quickshell.env("HOME")
    readonly property string faceUrl: page.homeDir !== ""
                                      ? "file://" + page.homeDir + "/.face?" + (page.ctx ? page.ctx.faceVersion : 0)
                                      : ""
    // Mirror Avatar's alpha check so a transparent ~/.face doesn't report as loaded.
    readonly property bool hasFacePicture: faceAvatar.hasImage
    property int faceStatus: Image.Null
    readonly property string pictureState: {
        if (page.faceUrl === "") return I18n.tr("No picture set. Choose one to show on the lock screen.");
        if (page.faceStatus === Image.Loading) return I18n.tr("Reading the picture\u2026");
        if (page.hasFacePicture) return I18n.tr("Picture loaded from ~/.face");
        if (page.faceStatus === Image.Error || page.faceStatus === Image.Ready)
            return I18n.tr("No usable picture at ~/.face. Choose a PNG or JPEG.");
        return I18n.tr("No picture set. Choose one to show on the lock screen.");
    }

    function pick() {
        if (!page.ctx) return;
        page.picError = "";
        page.ctx.pickFile(I18n.tr("Choose a picture"), {
            zenity: "Images | *.png *.jpg *.jpeg *.webp",
            kdialog: "image/png image/jpeg image/webp",
            startDir: Paths.home + "/Pictures"
        }, function(filePath, err) {
            if (err === "nopicker") {
                page.picError = I18n.tr("No file picker is installed. Install zenity or kdialog to change the picture.");
                return;
            }
            if (filePath === "") return;
            picProc.command = ["sh", "-c",
                "f=\"$1\"; tmp=\"$HOME/.face.tmp\"; rm -f \"$tmp\"; "
                + "if command -v magick >/dev/null 2>&1; then magick \"$f\" -resize 512x512^ -gravity center -extent 512x512 png:\"$tmp\"; "
                + "elif command -v convert >/dev/null 2>&1; then convert \"$f\" -resize 512x512^ -gravity center -extent 512x512 png:\"$tmp\"; "
                + "elif command -v gm >/dev/null 2>&1; then gm convert \"$f\" -resize 512x512^ -gravity center -extent 512x512 png:\"$tmp\"; "
                + "elif command -v ffmpeg >/dev/null 2>&1; then ffmpeg -y -loglevel error -i \"$f\" -vf \"scale=512:512:force_original_aspect_ratio=increase,crop=512:512\" -frames:v 1 -f image2 -vcodec png \"$tmp\"; fi; "
                + "if [ -s \"$tmp\" ]; then mv -f \"$tmp\" \"$HOME/.face\"; cp -f \"$HOME/.face\" \"$HOME/.face.icon\"; "
                + "echo ok; else rm -f \"$tmp\"; echo fail; fi",
                "_", filePath];
            picProc.running = true;
        }, page);
    }

    function openUserSheet(u) {
        page.selectedUser = u;
        page.editFullName = u ? (u.fullName || "") : "";
        page.actionError = "";
        userSheet.open();
    }

    function applyUsers(info) {
        if (!info) return;
        page.accountsServiceAvailable = info.accountsServiceAvailable === true;
        if (info.self !== undefined && info.self !== "") page.selfUser = info.self;
        if (info.selfUid !== undefined) page.selfUid = Number(info.selfUid);
        page.autoLoginUser = info.autoLoginUser || "";
        page.autoLoginSrc = info.autoLoginSrc || "";
        var list = info.users || [];
        page.users = list;
        if (page.selectedUser) {
            var refreshed = null;
            for (var i = 0; i < list.length; i++) {
                if (list[i].user === page.selectedUser.user) {
                    refreshed = list[i];
                    break;
                }
            }
            page.selectedUser = refreshed;
            if (page._syncEditFullName && refreshed) {
                page._syncEditFullName = false;
                page.editFullName = refreshed.fullName || "";
            }
        } else {
            page._syncEditFullName = false;
        }
    }

    function refreshUsers() {
        AccountsBridge.refreshUsers();
    }

    function validAccountName(name) {
        return /^[a-z_][a-z0-9_-]{0,31}$/.test(String(name || ""));
    }

    function createUser() {
        if (!page.accountsServiceAvailable || page.actionBusy) return;
        var acct = page.newAccountName.trim();
        var full = page.newFullName.trim();
        if (!page.validAccountName(acct)) {
            page.actionError = I18n.tr("Account name must start with a lowercase letter and contain only lowercase letters, digits, hyphens or underscores.");
            return;
        }
        page.actionError = "";
        page.actionBusy = true;
        AccountsBridge.createUser(acct, full, page.newUserRole === 1);
    }

    function deleteSelectedUser() {
        if (!page.accountsServiceAvailable || page.actionBusy || !page.selectedUser || page.selectedUser.isSelf) return;
        page.actionError = "";
        page.actionBusy = true;
        AccountsBridge.deleteUser(page.selectedUser.uid, true);
    }

    function saveSelectedFullName() {
        if (!page.accountsServiceAvailable || page.actionBusy || !page.selectedUser) return;
        var next = page.editFullName.trim();
        var current = String(page.selectedUser.fullName || "").trim();
        if (next === current) return;
        page.actionError = "";
        page.actionBusy = true;
        AccountsBridge.setRealName(page.selectedUser.uid, next);
    }

    function setSelectedAccountType(isAdmin) {
        if (!page.canEditSelectedAccountType || !page.selectedUser) return;
        if (!!page.selectedUser.isAdmin === isAdmin) return;
        page.actionError = "";
        page.actionBusy = true;
        AccountsBridge.setAccountType(page.selectedUser.uid, isAdmin);
    }

    Component.onCompleted: page.refreshUsers()
    Component.onDestruction: AccountsBridge.cancelPending()

    // 1 px and transparent: only the alpha-aware hasImage is read.
    Avatar {
        id: faceAvatar
        size: 1
        opacity: 0
        source: page.faceUrl
    }

    Image {
        id: faceProbe
        visible: false
        source: page.faceUrl
        sourceSize: Qt.size(1, 1)
        onStatusChanged: page.faceStatus = status
    }

    Connections {
        target: AccountsBridge
        function onUsersReady(info) {
            page.applyUsers(info);
        }
        function onUsersChanged() {
            page.refreshUsers();
        }
        function onOperationFinished(op, ok, error) {
            if (op === "setIconFile") {
                if (ok) {
                    page.picError = "";
                    page.refreshUsers();
                } else {
                    page.picError = (error && error !== "")
                        ? error
                        : I18n.tr("Could not update the account picture.");
                }
                return;
            }
            if (op !== "createUser" && op !== "deleteUser" && op !== "setRealName" && op !== "setAccountType")
                return;
            page.actionBusy = false;
            if (ok) {
                page.actionError = "";
                if (op === "deleteUser") userSheet.close();
            } else {
                page.actionError = (error && error !== "")
                    ? error
                    : (op === "createUser"
                       ? I18n.tr("Could not create the user account.")
                       : (op === "deleteUser"
                          ? I18n.tr("Could not delete the user account.")
                          : (op === "setRealName"
                             ? I18n.tr("Could not update the full name.")
                             : I18n.tr("Could not change the account type."))));
            }
            if (op === "setRealName" && ok) {
                page._syncEditFullName = true;
            }
            page.refreshUsers();
        }
    }

    Process {
        id: picProc
        command: []
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.indexOf("ok") >= 0) {
                    page.picError = "";
                    if (page.ctx) page.ctx.bumpFace();
                    if (page.accountsServiceAvailable && page.selfUid >= 1000 && page.homeDir !== "") {
                        AccountsBridge.setIconFile(page.selfUid, page.homeDir + "/.face.icon");
                    }
                    page.refreshUsers();
                } else if (text.indexOf("fail") >= 0) {
                    page.picError = I18n.tr("Could not use that picture. Install ImageMagick or GraphicsMagick, or choose a PNG or JPEG image.");
                }
            }
        }
    }

    Card {
        Field {
            visible: usersRepeater.count === 0
            title: page.ctx && page.ctx.dock && page.ctx.dock.userName ? page.ctx.dock.userName : page.selfUser
            subtitle: I18n.tr("Current account")
            leading: Avatar {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 26
                source: page.faceUrl
                fallback: (page.selfUser || "U").charAt(0).toUpperCase()
            }
        }
        Repeater {
            id: usersRepeater
            model: AccountsBridge.usersModel
            delegate: Field {
                required property var modelData
                readonly property string displayName: modelData
                    ? (modelData.fullName ? String(modelData.fullName) : String(modelData.user || ""))
                    : ""
                title: displayName
                subtitle: modelData && modelData.isAdmin ? I18n.tr("Admin") : I18n.tr("Standard")
                leading: Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 26
                    source: !modelData ? "" : (modelData.isSelf ? page.faceUrl : (modelData.icon ? "file://" + modelData.icon : ""))
                    fallback: (displayName || "U").charAt(0).toUpperCase()
                }
                InfoButton {
                    label: I18n.tr("Details for ") + displayName
                    onClicked: if (modelData) page.openUserSheet(modelData)
                }
            }
        }
    }

    Item {
        width: parent.width
        height: 26
        Row {
            anchors.right: parent.right
            spacing: 8
            Button {
                enabled: page.accountsServiceAvailable && !page.actionBusy
                text: I18n.tr("Add User\u2026")
                onClicked: {
                    page.newUserRole = 0;
                    page.newFullName = "";
                    page.newAccountName = "";
                    page.actionError = "";
                    addUserSheet.open();
                }
            }
        }
    }

    Label {
        visible: !page.accountsServiceAvailable
        width: parent.width
        secondary: true
        text: I18n.tr("AccountsService is unavailable in this session. Creating or deleting accounts is disabled.")
        font.pixelSize: Theme.type.footnote
    }

    Card {
        Field {
            title: I18n.tr("Automatically log in as")
            subtitle: page.autoLoginSrc !== ""
                      ? I18n.tr("Configured in ") + page.autoLoginSrc
                      : I18n.tr("Read from display manager configuration")
            Label {
                width: implicitWidth
                text: page.autoLoginUser !== "" ? page.autoLoginUser : I18n.tr("Off")
                color: Theme.colors.text2
            }
        }
        Field {
            title: I18n.tr("Account picture")
            subtitle: page.pictureState
            Button {
                text: I18n.tr("Change\u2026")
                onClicked: page.pick()
            }
        }
    }

    Label {
        visible: page.picError !== ""
        width: parent.width
        text: page.picError
        color: Theme.colors.danger
    }
    Label {
        visible: page.actionError !== ""
        width: parent.width
        text: page.actionError
        color: Theme.colors.danger
    }

    Sheet {
        id: userSheet
        title: page.selectedName
        primaryText: I18n.tr("Done")
        leftText: page.accountsServiceAvailable && page.selectedUser && !page.selectedUser.isSelf && !page.actionBusy ? I18n.tr("Delete User\u2026") : ""
        leftVariant: "destructive"
        onLeftClicked: deleteConfirmSheet.open()

        Item {
            width: parent.width
            height: 92
            AvatarButton {
                visible: !!(page.selectedUser && page.selectedUser.isSelf)
                anchors.horizontalCenter: parent.horizontalCenter
                size: 76
                source: page.faceUrl
                fallback: page.selectedName.charAt(0).toUpperCase()
                tip: I18n.tr("Change picture")
                onClicked: page.pick()
            }
            Avatar {
                visible: !!(page.selectedUser && !page.selectedUser.isSelf)
                anchors.horizontalCenter: parent.horizontalCenter
                size: 76
                source: page.selectedUser && page.selectedUser.icon !== "" ? "file://" + page.selectedUser.icon : ""
                fallback: page.selectedName.charAt(0).toUpperCase()
            }
        }

        Card {
            Field {
                title: I18n.tr("Full name")
                Row {
                    visible: page.accountsServiceAvailable
                    spacing: 6
                    TextField {
                        width: 170
                        enabled: !page.actionBusy
                        placeholder: page.selectedUser ? page.selectedUser.user : ""
                        text: page.editFullName
                        onTextChanged: if (text !== page.editFullName) page.editFullName = text
                        onAccepted: page.saveSelectedFullName()
                    }
                    Button {
                        enabled: !page.actionBusy
                                 && !!page.selectedUser
                                 && page.editFullName.trim() !== String(page.selectedUser.fullName || "").trim()
                        text: I18n.tr("Save")
                        onClicked: page.saveSelectedFullName()
                    }
                }
                Label {
                    visible: !page.accountsServiceAvailable
                    width: implicitWidth
                    text: page.selectedName
                }
            }
            Field {
                title: I18n.tr("Account name")
                Label {
                    width: implicitWidth
                    text: page.selectedUser ? page.selectedUser.user : ""
                    color: Theme.colors.text2
                }
            }
            Field {
                title: I18n.tr("Account type")
                SPopUp {
                    visible: page.accountsServiceAvailable
                    enabled: page.canEditSelectedAccountType
                    opacity: enabled ? 1.0 : 0.5
                    model: [I18n.tr("Standard"), I18n.tr("Administrator")]
                    current: page.selectedUser && page.selectedUser.isAdmin ? 1 : 0
                    onPicked: i => page.setSelectedAccountType(i === 1)
                }
                Label {
                    visible: !page.accountsServiceAvailable
                    width: implicitWidth
                    text: page.selectedUser && page.selectedUser.isAdmin ? I18n.tr("Admin") : I18n.tr("Standard")
                    color: Theme.colors.text2
                }
            }
            Field {
                title: I18n.tr("Home folder")
                Label {
                    width: implicitWidth
                    text: page.selectedUser ? page.selectedUser.home : ""
                    color: Theme.colors.text2
                }
            }
            Field {
                title: I18n.tr("Login shell")
                Label {
                    width: implicitWidth
                    text: page.selectedUser ? page.selectedUser.shell : ""
                    color: Theme.colors.text2
                }
            }
            Field {
                visible: !!(page.selectedUser && page.selectedUser.isSelf)
                title: I18n.tr("Picture")
                subtitle: page.pictureState
                Button {
                    text: I18n.tr("Change\u2026")
                    onClicked: page.pick()
                }
            }
        }

        Label {
            visible: page.actionError !== ""
            width: parent.width
            text: page.actionError
            color: Theme.colors.danger
        }
    }

    Sheet {
        id: addUserSheet
        title: I18n.tr("New Account")
        primaryText: I18n.tr("Create User")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.accountsServiceAvailable && !page.actionBusy && page.validAccountName(page.newAccountName.trim())
        onAccepted: page.createUser()

        Card {
            Field {
                title: I18n.tr("New Account")
                SPopUp {
                    model: [I18n.tr("Standard"), I18n.tr("Administrator")]
                    current: page.newUserRole
                    onActivated: i => { page.newUserRole = i; }
                }
            }
            Field {
                title: I18n.tr("Full Name")
                TextField {
                    width: 210
                    placeholder: I18n.tr("Optional")
                    text: page.newFullName
                    onTextChanged: if (text !== page.newFullName) page.newFullName = text
                }
            }
            Field {
                title: I18n.tr("Account Name")
                TextField {
                    width: 210
                    placeholder: I18n.tr("lowercase, e.g. alex")
                    text: page.newAccountName
                    onTextChanged: if (text !== page.newAccountName) page.newAccountName = text
                }
            }
        }

        Label {
            width: parent.width
            text: page.accountsServiceAvailable
                  ? I18n.tr("Creating an account requires administrator authorization via AccountsService. You can set the new user's password afterwards with passwd.")
                  : I18n.tr("AccountsService is unavailable in this session. User accounts cannot be created.")
        }
    }

    Sheet {
        id: deleteConfirmSheet
        title: I18n.tr("Delete User Account")
        primaryText: I18n.tr("Delete User")
        primaryVariant: "destructive"
        primaryEnabled: page.accountsServiceAvailable && !page.actionBusy && !!(page.selectedUser && !page.selectedUser.isSelf)
        secondaryText: I18n.tr("Cancel")
        onAccepted: page.deleteSelectedUser()

        Label {
            width: parent.width
            text: page.selectedUser
                  ? I18n.tr("Delete account ") + page.selectedUser.user + I18n.tr(" and remove its home folder? This cannot be undone.")
                  : ""
        }
    }
}
