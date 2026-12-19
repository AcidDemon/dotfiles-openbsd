import QtQuick

// the soft shadow a slab throws on the wall behind it; it stretches as the foot swings out
SlabPlane {
    // how far the plate's middle has come off the wall: the shadow thins as it leaves
    readonly property real away: hang.pz + (hang.cableLen + hang.plateH / 2) * hang.s

    wall: true
    ay: hang.cableLen
    width: hang.plateW
    height: hang.plateH
    visible: hang.visible
    opacity: hang.opacity * (hang.lit ? 0.95 : 0.8) * Math.max(0, 1 - away / (2.5 * eye.wallGap))

    Shadow {
        anchors.fill: parent
        deep: hang.cutDeep
        light: hang.cutLight
    }
}
