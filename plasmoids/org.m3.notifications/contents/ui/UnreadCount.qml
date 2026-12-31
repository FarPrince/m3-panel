// The number of unread notifications, as KDE's own Notifications widget counts
// them for its tray badge. It is only a count: Plasma works it out in C++, and
// nothing here is ever shown in a list, because a list view over this model is
// what used to crash plasmashell (see CLAUDE.md). It follows the same history
// settings as KDE's widget, and opening KDE's panel marks everything read.
// Loaded through a Loader, so the setting can leave it out entirely.
import QtQuick
import org.kde.notificationmanager as NotificationManager

QtObject {
    id: unread
    readonly property int count: Math.min(99, history.unreadNotificationsCount)

    property NotificationManager.Settings settings: NotificationManager.Settings {}

    property NotificationManager.Notifications history: NotificationManager.Notifications {
        showExpired: true
        showDismissed: true
        showJobs: unread.settings.jobsInNotifications
        blacklistedDesktopEntries: unread.settings.historyBlacklistedApplications
        blacklistedNotifyRcNames: unread.settings.historyBlacklistedServices
        urgencies: {
            let u = NotificationManager.Notifications.CriticalUrgency | NotificationManager.Notifications.NormalUrgency;
            if (unread.settings.lowPriorityHistory) u |= NotificationManager.Notifications.LowUrgency;
            return u;
        }
    }
}
