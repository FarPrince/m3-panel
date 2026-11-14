// KDE's own timer event: its sound and popup, and the user can change them
// under System Settings → Notifications → Timer. In its own file so the clock
// creates it only when a timer finishes: without the notification module the
// timer still counts and shows "Done", it just can't ring.
import QtQuick
import org.kde.notification

Notification {
    componentName: "plasma_applet_timer"
    eventId: "timerFinished"
    title: "Timer finished"
    iconName: "chronometer"
    urgency: Notification.HighUrgency
}
