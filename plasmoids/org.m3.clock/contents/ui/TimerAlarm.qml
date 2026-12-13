// The timer's alarm sound: the freedesktop alarm-clock tone, played a few
// times. KDE's "Timer finished" event ships with no sound of its own, so the
// notification alone is silent. In its own file, behind a Lazy, so a system
// without QtMultimedia only loses the sound and the timer carries on.
import QtQuick
import QtMultimedia

Item {
    id: alarm
    visible: false

    readonly property var candidates: [
        "file:///usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga",
        "file:///usr/share/sounds/freedesktop/stereo/complete.oga",
        "file:///usr/share/sounds/freedesktop/stereo/bell.oga"
    ]
    property int tried: 0

    function ring() {
        tried = 0;
        player.source = candidates[0];
        player.play();
    }
    function hush() { player.stop(); }

    MediaPlayer {
        id: player
        loops: 4
        audioOutput: AudioOutput { volume: 1.0 }
        // A missing file falls through to the next tone.
        onErrorOccurred: (error, message) => {
            console.warn("m3-clock: alarm sound failed:", message);
            if (++alarm.tried < alarm.candidates.length) {
                player.source = alarm.candidates[alarm.tried];
                player.play();
            }
        }
    }
}
