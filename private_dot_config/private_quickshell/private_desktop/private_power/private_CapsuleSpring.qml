import QtQuick

// a damped spring stepped by its engine, so all of the menu moves on one clock
QtObject {
    required property var engine
    property real value: 0
    property real target: 0
    property real v: 0
    property real stiffness: 260
    property real damping: 0.72
    property real eps: 0.05

    onTargetChanged: engine.wake()

    // true while it still moves
    function step(dt) {
        if (Math.abs(value - target) < eps && Math.abs(v) < eps * 4) {
            value = target;
            v = 0;
            return false;
        }
        const c = 2 * damping * Math.sqrt(stiffness);
        const n = Math.ceil(dt / 0.002);
        const h = dt / n;
        let x = value, u = v;
        for (let j = 0; j < n; j++) {
            u += (-stiffness * (x - target) - c * u) * h;
            x += u * h;
        }
        v = u;
        value = x;
        return true;
    }

    Component.onCompleted: engine.springs.push(this)
}
