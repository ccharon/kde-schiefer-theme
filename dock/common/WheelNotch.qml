/*
 * Schiefer: turns wheel movement into whole notches (120); touchpads send many small steps.
 * SPDX-License-Identifier: GPL-2.0-or-later
 */
import QtQml

QtObject {
    property int rest: 0
    // what the wheel acts on; a rest never moves another target
    property var target: null

    function steps(angleDelta, newTarget) {
        const delta = angleDelta.y || angleDelta.x;
        if (delta === 0) return 0;
        if (newTarget !== target || (delta > 0) !== (rest > 0)) rest = 0;
        target = newTarget;
        rest += delta;
        const n = Math.trunc(rest / 120);
        rest -= n * 120;
        return n;
    }
}
