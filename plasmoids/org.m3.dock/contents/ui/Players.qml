// The media player behind a dock entry, for the Play/Pause and track items in
// its menu. Plasma's player list matches a player to an app the way KDE's
// task manager does, by launcher and process. It is a private module, so it
// is kept in this file, behind a Loader: if it breaks, the menu only loses
// those items.
import QtQuick
import org.kde.plasma.private.mpris as Mpris

Item {
    Mpris.Mpris2Model { id: mpris }

    function playerFor(url, pid) {
        return url || pid > 0 ? mpris.playerForLauncherUrl(url, Math.max(0, pid)) : null;
    }
    function isPlaying(player) {
        return !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing;
    }
    function isStopped(player) {
        return !player || player.playbackStatus === Mpris.PlaybackStatus.Stopped;
    }
}
