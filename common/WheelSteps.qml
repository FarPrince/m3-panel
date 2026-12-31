// Turns wheel and touchpad scrolling into whole steps: a mouse notch is one
// step, and a touchpad's small deltas add up to one before anything happens,
// so a light swipe never fires a burst of steps. Reversing direction starts
// the count again. Use one per control: `const n = steps.add(wheel)`.
import QtQuick

QtObject {
    property real notch: 120     // angleDelta of one mouse-wheel notch
    property real acc: 0

    // Sideways, right counts as down (the next one along). Set this where right
    // should mean more instead, as for a volume.
    property bool rightIsUp: false

    // Positive steps for scrolling up (or left), negative for down (or right).
    // Qt reports a scroll to the right as a negative x.
    function add(wheel) {
        const d = wheel.angleDelta.y || (rightIsUp ? -wheel.angleDelta.x : wheel.angleDelta.x);
        if (!d) return 0;
        if (acc !== 0 && Math.sign(acc) !== Math.sign(d)) acc = 0;
        acc += d;
        const n = Math.trunc(acc / notch);
        acc -= n * notch;
        return n;
    }
}
