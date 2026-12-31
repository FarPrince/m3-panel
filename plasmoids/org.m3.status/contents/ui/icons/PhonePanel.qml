// The phone's popup, after the m3-widgets phone widget: its name and battery,
// Ring / Browse / Share file, and its notifications (swipe one sideways to
// dismiss it on the phone too, or reply to a message). Files dropped on it go
// to the phone.
// It is the status widget's own Plasma popup (main.qml's fullRepresentation),
// so it sizes, pads and resizes like the other widgets' popups. Everything
// goes through KDE Connect's QML API, as its tray widget does.
import QtQuick
import QtQml.Models
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Dialogs as QtDialogs
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.kdeconnect as KDEConnect
import "../common"

Item {
    id: panel

    property var host: null               // the status widget's root, set on load
    readonly property string deviceId: host ? host.phoneId : ""
    readonly property string deviceName: host ? host.phoneName : ""
    readonly property var device: deviceId ? KDEConnect.DeviceDbusInterfaceFactory.create(deviceId) : null
    readonly property var battery: deviceId ? KDEConnect.DeviceBatteryDbusInterfaceFactory.create(deviceId) : null
    readonly property bool hasBattery: !!battery && battery.hasBattery
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize

    KDEConnect.PluginChecker { id: ringCheck; onDeviceChanged: pluginsChanged(); device: panel.device; pluginName: "findmyphone" }
    KDEConnect.PluginChecker { id: sftpCheck; onDeviceChanged: pluginsChanged(); device: panel.device; pluginName: "sftp" }
    KDEConnect.PluginChecker { id: shareCheck; onDeviceChanged: pluginsChanged(); device: panel.device; pluginName: "share" }
    KDEConnect.PluginChecker { id: notesCheck; onDeviceChanged: pluginsChanged(); device: panel.device; pluginName: "notifications" }

    function ring() { KDEConnect.FindMyPhoneDbusInterfaceFactory.create(deviceId).ring(); }
    function browse() { KDEConnect.SftpDbusInterfaceFactory.create(deviceId).startBrowsing(); host.expanded = false; }
    function share(urls) {
        const plugin = KDEConnect.ShareDbusInterfaceFactory.create(deviceId);
        for (const u of urls) plugin.shareUrl(String(u));
    }
    QtDialogs.FileDialog {
        id: picker
        title: "Send to " + panel.deviceName
        fileMode: QtDialogs.FileDialog.OpenFiles
        onAccepted: panel.share(selectedFiles)
    }

    // KDE Connect renamed isAnyDimissable (sic); read whichever this version has.
    readonly property bool canDismissAll: !!(notes.isAnyDismissable || notes.isAnyDimissable)

    // Phones send text with a little HTML in it (<br/>, &quot;): turn it
    // into plain lines. Tags go first and &amp; last, so "&amp;lt;" stays
    // the literal text "&lt;" instead of being decoded twice.
    function plain(s) {
        return String(s || "")
            .replace(/<br\s*\/?>/gi, "\n")
            .replace(/<\/p>\s*<p[^>]*>/gi, "\n")
            .replace(/<[^>]+>/g, "")
            .replace(/&nbsp;/g, " ").replace(/&quot;/g, "\"").replace(/&#0*39;|&apos;/g, "'")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">")
            .replace(/&#(\d+);/g, (m, n) => Number(n) <= 0x10FFFF ? String.fromCodePoint(Number(n)) : m)
            .replace(/&amp;/g, "&")
            .replace(/\n{3,}/g, "\n\n").trim();
    }

    KDEConnect.NotificationsModel { id: notes; deviceId: panel.deviceId }
    // Leaves out empty notifications (group summaries) and repeats of one
    // already listed: phones often post the same message more than once.
    // The first row of each message is worked out in one pass whenever the
    // list changes, so filtering stays linear however many there are.
    property var keepRows: ({})
    // Reads each row's title, text and app through a delegate, so the roles
    // are found by name (KRoleNames.role() answers -1 for this model, which
    // used to hide every notification).
    Instantiator {
        id: scan
        model: notes
        delegate: QtObject {
            required property var model
            readonly property bool empty: !model.title && !model.notitext
            readonly property bool repliable: model.repliable === true
            onRepliableChanged: refilter.restart()
            readonly property string key: model.appName + "\u0001" + model.title + "\u0001" + model.notitext
            onKeyChanged: refilter.restart()
        }
        onObjectAdded: refilter.restart()
        onObjectRemoved: refilter.restart()
    }
    function rebuildFirstRows() {
        const first = {}, keep = {};
        for (let r = 0; r < scan.count; r++) {
            const o = scan.objectAt(r);
            if (!o || o.empty) continue;
            const before = first[o.key];
            // Of two copies, the one that can be answered wins.
            if (before === undefined || (o.repliable && !scan.objectAt(before).repliable)) {
                if (before !== undefined) delete keep[before];
                first[o.key] = r;
                keep[r] = true;
            }
        }
        keepRows = keep;
        shown.invalidateFilter();
    }
    KItemModels.KSortFilterProxyModel {
        id: shown
        sourceModel: notes
        filterRowCallback: (row, parent) => panel.keepRows[row] === true
    }
    Timer { id: refilter; interval: 0; onTriggered: panel.rebuildFirstRows() }

    // ---- replying -----------------------------------------------------------------
    //
    // The open reply and its draft live here, by notification id, not in the
    // list's rows: KDE Connect rebuilds its list when notifications change, and a
    // message coming in must not wipe what is being typed, nor move it to another
    // conversation.
    property string replyTo: ""
    property string draft: ""
    function openReply(id) { if (replyTo !== id) draft = ""; replyTo = id; }
    function closeReply() { replyTo = ""; draft = ""; }
    onDeviceIdChanged: closeReply()
    Connections {
        target: notes
        function onRowsInserted() { refilter.restart(); }
        function onRowsRemoved() { refilter.restart(); }
        function onModelReset() { refilter.restart(); }
        function onDataChanged() { refilter.restart(); }
    }

    DropArea {
        id: drop
        anchors.fill: parent
        enabled: shareCheck.available
        onDropped: event => { if (event.hasUrls) { panel.share(event.urls); event.accept(); } }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.largeSpacing

        // Name, then battery and how many notifications there are.
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 2.6
                Layout.preferredHeight: Layout.preferredWidth
                radius: width * 0.3
                color: M3.primaryContainer
                MIcon { anchors.centerIn: parent; name: "phone_android"; size: parent.width * 0.55; color: M3.textOnPrimaryContainer }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    Layout.fillWidth: true
                    text: panel.deviceName
                    textFormat: Text.PlainText
                    color: M3.textOnSurface
                    font.pointSize: panel.pt * 1.3
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    color: M3.textOnSurfaceVariant
                    font.pointSize: panel.pt * 0.9
                    elide: Text.ElideRight
                    text: [panel.hasBattery ? panel.battery.charge + "%" + (panel.battery.isCharging ? ", charging" : "") : "",
                           !notesCheck.available ? "Notification sync is off"
                           : list.count === 0 ? "No notifications"
                           : list.count === 1 ? "1 notification" : list.count + " notifications"]
                          .filter(s => s).join(" · ")
                }
            }
            PopupButton {
                visible: panel.canDismissAll
                icon: "clear_all"
                size: Kirigami.Units.gridUnit * 2
                tooltip: "Dismiss all"
                onClicked: notes.dismissAll()
            }
        }

        // Ring, browse, share: three tonal buttons sharing the width.
        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: [
                    { icon: "notifications_active", label: "Ring", ok: ringCheck.available, run: () => panel.ring() },
                    { icon: "folder_open", label: "Browse", ok: sftpCheck.available, run: () => panel.browse() },
                    { icon: "upload", label: "Share file", ok: shareCheck.available, run: () => { panel.host.expanded = false; picker.open(); } }
                ]
                PopupButton {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    size: Kirigami.Units.gridUnit * 2
                    wide: width
                    tone: "tonal"
                    icon: modelData.icon
                    text: width > Kirigami.Units.gridUnit * 6 ? modelData.label : ""
                    tooltip: modelData.label
                    enabled: modelData.ok
                    onClicked: modelData.run()
                }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 3
            boundsBehavior: Flickable.StopAtBounds
            model: shown
            WheelScroll { view: list }
            QQC2.ScrollBar.vertical: ScrollThumb {}

            add: Transition {
                ParallelAnimation {
                    NumberAnimation { property: "x"; from: 48; to: 0; duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial }
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: M3.durMedium }
                }
            }
            remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: M3.durFast } }
            displaced: Transition { NumberAnimation { properties: "x,y"; duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }

            // Nothing to list: say why.
            ColumnLayout {
                anchors.centerIn: parent
                visible: list.count === 0
                MIcon { Layout.alignment: Qt.AlignHCenter; name: notesCheck.available ? "notifications_none" : "notifications_off"; size: Kirigami.Units.gridUnit * 2.2; color: M3.textOnSurfaceVariant }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: notesCheck.available ? "No notifications" : "Turn on notification sync in KDE Connect"
                    color: M3.textOnSurfaceVariant
                    font.pointSize: panel.pt
                }
            }

            delegate: Item {
                id: note
                required property var model
                required property int index
                width: ListView.view.width
                height: noteText.implicitHeight + Kirigami.Units.largeSpacing * 2
                readonly property string noteId: note.model.notificationId || ""
                readonly property bool replying: noteId !== "" && noteId === panel.replyTo && note.model.repliable === true
                function send() {
                    const text = panel.draft.trim();
                    if (!text) return;
                    note.model.dbusInterface.sendReply(text);
                    panel.closeReply();
                }

                // Swipe sideways to dismiss; it follows the pointer and fades.
                Rectangle {
                    id: slide
                    width: parent.width
                    height: parent.height
                    // A connected M3 list: big corners outside, small inside.
                    topLeftRadius: note.index === 0 ? 16 : 4
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: note.index === list.count - 1 ? 16 : 4
                    bottomRightRadius: bottomLeftRadius
                    color: M3.container
                    opacity: 1 - Math.min(1, Math.abs(x) / width * 1.4)
                    Behavior on x { enabled: !swipe.active && !fling.running; NumberAnimation { duration: M3.durMedium; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.spatial } }

                    DragHandler {
                        id: swipe
                        enabled: !!note.model.dismissable && !note.replying
                        yAxis.enabled: false
                        onActiveChanged: if (!active) {
                            if (Math.abs(slide.x) > slide.width * 0.3) { fling.to = slide.x > 0 ? slide.width : -slide.width; fling.start(); }
                            else slide.x = 0;
                        }
                    }
                    SequentialAnimation {
                        id: fling
                        property real to: 0
                        NumberAnimation { target: slide; property: "x"; to: fling.to; duration: M3.durFast; easing.type: Easing.OutCubic }
                        ScriptAction { script: note.model.dbusInterface.dismiss() }
                    }

                    Kirigami.Icon {
                        id: appIcon
                        x: Kirigami.Units.largeSpacing
                        y: Kirigami.Units.largeSpacing
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        source: note.model.appIcon || ""
                        visible: !!note.model.appIcon
                    }
                    ColumnLayout {
                        id: noteText
                        anchors {
                            left: appIcon.visible ? appIcon.right : parent.left
                            leftMargin: Kirigami.Units.largeSpacing
                            right: parent.right
                            rightMargin: Kirigami.Units.largeSpacing + (replyButton.visible ? replyButton.width : 0)
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: 1
                        Text { Layout.fillWidth: true; text: panel.plain(note.model.appName); textFormat: Text.PlainText; color: M3.primary; font.pointSize: panel.pt * 0.8; font.weight: Font.DemiBold; elide: Text.ElideRight }
                        Text { Layout.fillWidth: true; visible: text !== ""; text: panel.plain(note.model.title); textFormat: Text.PlainText; color: M3.textOnSurface; font.pointSize: panel.pt; font.weight: Font.Medium; elide: Text.ElideRight }
                        Text {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: panel.plain(note.model.notitext)
                            textFormat: Text.PlainText
                            color: M3.textOnSurfaceVariant
                            font.pointSize: panel.pt * 0.9
                            wrapMode: Text.Wrap
                            maximumLineCount: 4
                            elide: Text.ElideRight
                        }
                        // The reply: type it and press Enter (or the arrow); Escape drops it.
                        Loader {
                            Layout.fillWidth: true
                            Layout.topMargin: active ? Kirigami.Units.smallSpacing : 0
                            active: note.replying
                            visible: active
                            sourceComponent: RowLayout {
                                spacing: Kirigami.Units.smallSpacing
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: Kirigami.Units.gridUnit * 1.8
                                    radius: height / 2
                                    color: "transparent"
                                    border.width: 1
                                    border.color: M3.primary
                                    TextInput {
                                        id: field
                                        anchors.fill: parent
                                        anchors.leftMargin: Kirigami.Units.largeSpacing
                                        anchors.rightMargin: Kirigami.Units.largeSpacing
                                        verticalAlignment: TextInput.AlignVCenter
                                        color: M3.textOnSurface
                                        selectionColor: M3.primary
                                        selectedTextColor: M3.textOnPrimary
                                        selectByMouse: true
                                        font.family: Kirigami.Theme.defaultFont.family
                                        font.pointSize: panel.pt * 0.95
                                        clip: true
                                        text: panel.draft
                                        onTextEdited: panel.draft = text
                                        onAccepted: note.send()
                                        Keys.onEscapePressed: panel.closeReply()
                                        Component.onCompleted: { cursorPosition = text.length; forceActiveFocus(); }
                                        Text {
                                            anchors.fill: parent
                                            verticalAlignment: Text.AlignVCenter
                                            visible: !field.text && !field.preeditText
                                            text: "Reply"
                                            color: M3.textOnSurfaceVariant
                                            font: field.font
                                        }
                                    }
                                }
                                PopupButton {
                                    tone: "filled"
                                    icon: "send"
                                    size: Kirigami.Units.gridUnit * 1.8
                                    tooltip: "Send"
                                    enabled: panel.draft.trim() !== ""
                                    onClicked: note.send()
                                }
                            }
                        }
                    }
                    PopupButton {
                        id: replyButton
                        anchors { right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
                        visible: note.model.repliable === true && note.noteId !== ""
                        icon: note.replying ? "close" : "reply"
                        size: Kirigami.Units.gridUnit * 1.8
                        tooltip: note.replying ? "Cancel" : "Reply"
                        onClicked: note.replying ? panel.closeReply() : panel.openReply(note.noteId)
                    }
                }
            }
        }
    }

    // Shown while files are dragged over the popup.
    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.gridUnit
        visible: drop.containsDrag
        color: Qt.alpha(M3.primaryContainer, 0.95)
        ColumnLayout {
            anchors.centerIn: parent
            MIcon { Layout.alignment: Qt.AlignHCenter; name: "upload"; size: Kirigami.Units.gridUnit * 2.5; color: M3.textOnPrimaryContainer }
            Text { Layout.alignment: Qt.AlignHCenter; text: "Send to " + panel.deviceName; textFormat: Text.PlainText; color: M3.textOnPrimaryContainer; font.pointSize: panel.pt * 1.2; font.weight: Font.Medium }
        }
    }
}
