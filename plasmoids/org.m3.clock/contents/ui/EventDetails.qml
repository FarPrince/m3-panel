// One event in full, over the calendar view it was clicked in: its title, day
// and time, and its notes with working links. Read-only, like the calendar.
//
// Notes come from outside (anyone can send an invitation), and Google's are
// HTML. They are taken apart to plain text here, and only line breaks and web
// links are put back, so no picture or other markup of theirs is ever loaded.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import "common"

Item {
    id: details

    property var event: null          // the EventStore event to show, or null
    property var store
    property bool twelveHour: false
    readonly property real pt: Kirigami.Theme.defaultFont.pointSize
    // What is drawn: the event stays while the card fades out.
    property var shown: null
    onEventChanged: if (event) { shown = event; scroll.contentY = 0; }

    visible: opacity > 0
    enabled: event !== null
    opacity: event ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: M3.durFast } }

    readonly property string when: {
        const e = shown;
        if (!e) return "";
        const day = d => Qt.formatDate(d, d.getFullYear() === store.today.getFullYear() ? "dddd d MMMM" : "dddd d MMMM yyyy");
        const time = d => Qt.formatTime(d, twelveHour ? "h:mm AP" : "HH:mm");
        // A task may only have the day it is due.
        const from = isNaN(e.start) ? e.end : e.start, to = isNaN(e.end) ? from : e.end;
        const oneDay = store.sameDay(from, to);
        if (e.allDay || e.type !== "event") return oneDay || e.type === "todo" ? day(from) : day(from) + " – " + day(to);
        return oneDay ? day(from) + " · " + time(from) + " – " + time(to)
                      : day(from) + " " + time(from) + " – " + day(to) + " " + time(to);
    }

    // { html, links }: the notes as text with <br> and <a href="0">, where the
    // number is the link's place in `links`.
    readonly property var notes: read(shown ? String(shown.description || "") : "")
    function read(source) {
        const links = [];
        const escape = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        const decode = s => s.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, (all, name) => {
            const named = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: " ", ndash: "–", mdash: "—", hellip: "…" };
            if (name[0] !== "#") return named[name.toLowerCase()] ?? all;
            const code = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : parseInt(name.slice(1));
            return code > 31 && code < 0x110000 ? String.fromCodePoint(code) : " ";
        });
        const web = s => /^https?:\/\/[^\s]+$/i.test(s);
        const link = (url, label) => "<a href=\"" + (links.push(url) - 1) + "\">" + escape(label) + "</a>";

        let text = source.replace(/[\u0001\u0002]/g, "").replace(/\r\n?/g, "\n");
        const anchors = [];
        if (/<\/?(a|b|br|div|em|h\d|html|i|li|ol|p|span|strong|table|u|ul)\b[^>]*>|&(amp|lt|gt|quot|nbsp|#\d+);/i.test(text)) {
            const bare = s => decode(s.replace(/<[a-z\/!][^>]*>/gi, ""));
            text = text.replace(/<(style|script)\b[\s\S]*?<\/\1\s*>/gi, "")
                .replace(/<a\b([^>]*)>([\s\S]*?)<\/a\s*>/gi, (all, attrs, inner) => {
                    const m = /\bhref\s*=\s*("([^"]*)"|'([^']*)'|([^\s>]+))/i.exec(attrs);
                    const url = m ? decode(m[2] ?? m[3] ?? m[4]).trim() : "", label = bare(inner).trim();
                    if (!web(url)) return inner;
                    return "\u0001" + (anchors.push([url, label || url]) - 1) + "\u0002";
                })
                .replace(/<br\b[^>]*>/gi, "\n").replace(/<li\b[^>]*>/gi, "\n• ")
                .replace(/<\/(p|div|h\d|ul|ol|table|tr)\s*>/gi, "\n");
            text = bare(text);
        }
        // Google fences off its meeting details with long rows of -::~:~.
        text = text.replace(/^[-:~]{10,}$/gm, "").replace(/[ \t]+\n/g, "\n").replace(/\n+(?=• )/g, "\n").replace(/\n{3,}/g, "\n\n").trim();

        let html = "", at = 0;
        const parts = /\u0001(\d+)\u0002|https?:\/\/[^\s<>"\u0001]+/gi;
        for (let m; (m = parts.exec(text));) {
            let found = m[0], made;
            if (m[1] !== undefined) made = link(anchors[m[1]][0], anchors[m[1]][1]);
            else {
                // The full stop or bracket after an address isn't part of it.
                found = found.replace(/[.,;:!?'\]]+$/, "");
                while (found.endsWith(")") && found.split(")").length > found.split("(").length) found = found.slice(0, -1);
                made = link(found, found);
                parts.lastIndex = m.index + found.length;
            }
            html += escape(text.slice(at, m.index)) + made;
            at = m.index + found.length;
        }
        html += escape(text.slice(at));
        return { html: html.replace(/\n/g, "<br>"), links: links };
    }

    // Outside the card: closes it.
    Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.gridUnit
        color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.8)
        MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: details.event = null; onWheel: w => {} }
    }

    Rectangle {
        id: box
        anchors.centerIn: parent
        width: Math.min(parent.width - Kirigami.Units.gridUnit, Kirigami.Units.gridUnit * 24)
        height: Math.min(parent.height - Kirigami.Units.gridUnit, body.implicitHeight + Kirigami.Units.gridUnit * 2)
        radius: Kirigami.Units.gridUnit
        color: Kirigami.Theme.backgroundColor
        border.width: 1
        border.color: Qt.alpha(M3.textOnSurface, 0.12)
        scale: 0.94 + 0.06 * details.opacity
        Rectangle { anchors.fill: parent; radius: parent.radius; color: M3.container }
        MouseArea { anchors.fill: parent }        // a click on the card itself isn't one outside it

        ColumnLayout {
            id: body
            anchors.fill: parent
            anchors.margins: Kirigami.Units.gridUnit
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing
                Rectangle {
                    Layout.preferredWidth: 6
                    Layout.fillHeight: true
                    radius: 3
                    color: details.shown && details.shown.color ? details.shown.color : M3.primary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        Layout.fillWidth: true
                        text: details.shown ? details.shown.title : ""
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        color: M3.textOnSurface
                        font.pointSize: details.pt * 1.25
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        text: details.when
                        wrapMode: Text.Wrap
                        color: M3.textOnSurfaceVariant
                        font.pointSize: details.pt * 0.9
                    }
                }
                PopupButton {
                    Layout.alignment: Qt.AlignTop
                    icon: "close"
                    size: Kirigami.Units.gridUnit * 1.7
                    tooltip: "Close"
                    onClicked: details.event = null
                }
            }

            Flickable {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: contentHeight
                contentHeight: text.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                WheelScroll { view: scroll }
                QQC2.ScrollBar.vertical: ScrollThumb {}
                Text {
                    id: text
                    width: scroll.width - Kirigami.Units.largeSpacing
                    text: details.notes.html || "No notes"
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    color: details.notes.html ? M3.textOnSurface : M3.textOnSurfaceVariant
                    linkColor: M3.primary
                    font.pointSize: details.pt
                    onLinkActivated: n => { const url = details.notes.links[n]; if (url) Qt.openUrlExternally(url); }
                    HoverHandler { cursorShape: text.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
                }
            }
            // Where the link under the pointer really goes, as its text can
            // say anything. The line keeps its place, so nothing jumps.
            Text {
                Layout.fillWidth: true
                visible: details.notes.links.length > 0
                text: text.hoveredLink ? details.notes.links[text.hoveredLink] || "" : ""
                textFormat: Text.PlainText
                elide: Text.ElideMiddle
                color: M3.textOnSurfaceVariant
                font.pointSize: details.pt * 0.8
            }
        }
    }
}
