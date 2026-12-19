import QtQuick

// a flat piece of a slab in 3D: (u, v) on it maps to a + u·U + v·V in the slab's frame (x from the plate's left,
// y down from the rail, z toward you), turned with the swing and projected from the slab's eye.
// With `wall` it is the shadow of that piece, cast down and back onto a wall behind the slabs.
Item {
    id: pl

    required property Item hang
    property bool wall: false
    property real ax: 0
    property real ay: 0
    property real az: 0
    property real ux: 1
    property real uy: 0
    property real uz: 0
    property real vx: 0
    property real vy: 1
    property real vz: 0
    readonly property SlabEye eye: hang.eye
    readonly property real c: hang.c
    readonly property real s: hang.s
    readonly property real wx: hang.px + ax
    readonly property real wy: hang.py + ay * c - az * s
    readonly property real wz: hang.pz + ay * s + az * c
    readonly property real uy2: uy * c - uz * s
    readonly property real uz2: uy * s + uz * c
    readonly property real vy2: vy * c - vz * s
    readonly property real vz2: vy * s + vz * c
    readonly property real d: eye.persp
    readonly property real g: eye.wallGap
    readonly property real k: eye.fall

    transform: Matrix4x4 {
        matrix.m11: pl.wall ? pl.ux : pl.ux - pl.eye.x * pl.uz2 / pl.d
        matrix.m12: pl.wall ? pl.vx : pl.vx - pl.eye.x * pl.vz2 / pl.d
        matrix.m14: pl.wall ? pl.wx + pl.eye.x * pl.g / pl.d : pl.wx - pl.eye.x * pl.wz / pl.d
        matrix.m21: pl.wall ? pl.uy2 + pl.k * pl.uz2 : pl.uy2 - pl.eye.y * pl.uz2 / pl.d
        matrix.m22: pl.wall ? pl.vy2 + pl.k * pl.vz2 : pl.vy2 - pl.eye.y * pl.vz2 / pl.d
        matrix.m24: pl.wall ? pl.wy + pl.k * (pl.wz + pl.g) + pl.eye.y * pl.g / pl.d : pl.wy - pl.eye.y * pl.wz / pl.d
        matrix.m41: pl.wall ? 0 : -pl.uz2 / pl.d
        matrix.m42: pl.wall ? 0 : -pl.vz2 / pl.d
        matrix.m44: pl.wall ? 1 + pl.g / pl.d : 1 - pl.wz / pl.d
    }
}
