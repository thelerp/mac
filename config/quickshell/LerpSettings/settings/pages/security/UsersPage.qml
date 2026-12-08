import QtQuick
import UI
import Quickshell
import Quickshell.Io
import "../.."
import "../../PageHelpers.js" as Helpers
import LerpCore
import LerpCore.I18n

PageBase {
    id: page
    title: I18n.tr("Users & Groups")
    description: I18n.tr("Accounts on this computer.")
    helpLabel: I18n.tr("Users & Groups Help")

    readonly property string infoScript: Paths.asset("users-info.sh")

    property string picError: ""
    property string actionError: ""
    property string selfUser: Quickshell.env("USER") || ""
    property string autoLoginUser: ""
    property string autoLoginSrc: ""
    property var users: []
    property var selectedUser: null
    readonly property string selectedName: page.selectedUser ? (page.selectedUser.fullName || page.selectedUser.user) : ""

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
                + "gdbus call --system --dest org.freedesktop.Accounts --object-path /org/freedesktop/Accounts/User$(id -u) "
                + "--method org.freedesktop.Accounts.User.SetIconFile \"$HOME/.face.icon\" >/dev/null 2>&1 || true; "
                + "echo ok; else rm -f \"$tmp\"; echo fail; fi",
                "_", filePath];
            picProc.running = true;
        }, page);
    }

    function openUserSheet(u) {
        page.selectedUser = u;
        page.actionError = "";
        userSheet.open();
    }

    function parseUsers(raw) {
        var kv = Helpers.parseKeyValues(raw, ["user"]);
        if (kv.self !== undefined) page.selfUser = kv.self;
        if (kv.autologin_user !== undefined) page.autoLoginUser = kv.autologin_user;
        if (kv.autologin_src !== undefined) page.autoLoginSrc = kv.autologin_src;
        var list = [];
        for (var i = 0; i < kv.user.length; i++) {
            var p = kv.user[i].split("\t");
            if (p.length >= 8) {
                list.push({
                    isSelf: p[0] === "1", user: p[1], uid: Number(p[2]),
                    fullName: p[3], isAdmin: p[4] === "1",
                    home: p[5], shell: p[6], icon: p[7]
                });
            }
        }
        page.users = list;
        if (page.selectedUser) {
            var refreshed = list.find(u => u.user === page.selectedUser.user);
            if (refreshed) page.selectedUser = refreshed;
        }
    }

    function validAccountName(name) {
        return /^[a-z_][a-z0-9_-]{0,31}$/.test(String(name || ""));
    }

    function createUser() {
        var acct = page.newAccountName.trim();
        var full = page.newFullName.trim();
        if (!page.validAccountName(acct)) {
            page.actionError = I18n.tr("Account name must start with a lowercase letter and contain only lowercase letters, digits, hyphens or underscores.");
            return;
        }
        page.actionError = "";
        var args = ["pkexec", "useradd", "-m"];
        if (full !== "") args.push("-c", full);
        if (page.newUserRole === 1) args.push("-G", "wheel");
        args.push(acct);
        adminProc.actionLabel = I18n.tr("Could not create the user account.");
        adminProc.command = args;
        adminProc.running = true;
    }

    function deleteSelectedUser() {
        if (!page.selectedUser || page.selectedUser.isSelf) return;
        page.actionError = "";
        adminProc.actionLabel = I18n.tr("Could not delete the user account.");
        adminProc.command = ["pkexec", "userdel", "-r", page.selectedUser.user];
        adminProc.running = true;
    }

    Component.onCompleted: usersProc.running = true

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

    Process {
        id: usersProc
        command: ["sh", page.infoScript]
        stdout: StdioCollector { onStreamFinished: page.parseUsers(text) }
    }

    Process {
        id: adminProc
        property string actionLabel: ""
        stderr: StdioCollector {
            onStreamFinished: {
                var e = String(text || "").trim();
                if (e !== "") page.actionError = e;
            }
        }
        onExited: code => {
            if (code !== 0 && page.actionError === "")
                page.actionError = adminProc.actionLabel;
            else if (code === 0) {
                page.actionError = "";
                userSheet.close();
            }
            usersProc.running = true;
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
                    usersProc.running = true;
                } else if (text.indexOf("fail") >= 0) {
                    page.picError = I18n.tr("Could not use that picture. Install ImageMagick or GraphicsMagick, or choose a PNG or JPEG image.");
                }
            }
        }
    }

    Card {
        Field {
            visible: page.users.length === 0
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
            model: page.users
            delegate: Field {
                required property var modelData
                readonly property string displayName: modelData.fullName !== "" ? modelData.fullName : modelData.user
                title: displayName
                subtitle: modelData.isAdmin ? I18n.tr("Admin") : I18n.tr("Standard")
                leading: Avatar {
                    anchors.horizontalCenter: parent.horizontalCenter
                    size: 26
                    source: modelData.isSelf ? page.faceUrl : (modelData.icon !== "" ? "file://" + modelData.icon : "")
                    fallback: displayName.charAt(0).toUpperCase()
                }
                InfoButton {
                    label: I18n.tr("Details for ") + displayName
                    onClicked: page.openUserSheet(modelData)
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
        leftText: page.selectedUser && !page.selectedUser.isSelf ? I18n.tr("Delete User\u2026") : ""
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
                Label { width: implicitWidth; text: page.selectedName }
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
                Label {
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
    }

    Sheet {
        id: addUserSheet
        title: I18n.tr("New Account")
        primaryText: I18n.tr("Create User")
        secondaryText: I18n.tr("Cancel")
        primaryEnabled: page.validAccountName(page.newAccountName.trim())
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
            text: I18n.tr("Creating an account uses pkexec useradd. You can set the new user's password afterwards with passwd.")
        }
    }

    Sheet {
        id: deleteConfirmSheet
        title: I18n.tr("Delete User Account")
        primaryText: I18n.tr("Delete User")
        primaryVariant: "destructive"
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
