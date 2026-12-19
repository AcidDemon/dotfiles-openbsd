import QtQuick

// the outlined cap of a key that does the same
Rectangle {
    property alias text: label.text
    property alias ink: label.color

    implicitWidth: label.implicitWidth + 12
    implicitHeight: 18
    opacity: 0.85
    radius: 4
    color: "transparent"
    border.width: 1
    border.color: Qt.alpha(ink, 0.45)

    Mono {
        id: label

        anchors.centerIn: parent
        font.pixelSize: 11
        color: Kit.text
    }
}
