import QtQuick
import Caelestia.Config

// A place for the keyboard on a control that has no StateLayer of its own.
// Takes no mouse input.
Item {
    id: root

    readonly property bool keyTarget: enabled
    property bool keyCurrent // Where the keyboard enters a list or menu
    property bool adjustable // Left and right change the value
    property real radius: Tokens.rounding.small
    property Item shape // Take the corners from this instead
    property real ringMargin: -Tokens.padding.extraSmall

    signal activated
    signal adjusted(direction: int)

    function keyActivate(): void {
        activated();
    }

    anchors.fill: parent
    Keys.onPressed: event => KeyNav.pressed(root, event)

    Loader {
        anchors.fill: parent
        anchors.margins: root.ringMargin
        active: root.activeFocus && KeyNav.ring

        sourceComponent: FocusRing {
            topLeftRadius: root.shape?.topLeftRadius ?? root.radius
            topRightRadius: root.shape?.topRightRadius ?? root.radius
            bottomLeftRadius: root.shape?.bottomLeftRadius ?? root.radius
            bottomRightRadius: root.shape?.bottomRightRadius ?? root.radius
        }
    }
}
