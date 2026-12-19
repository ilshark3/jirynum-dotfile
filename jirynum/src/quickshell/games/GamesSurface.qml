import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"
import "."

ShellOverlayWindow {
    id: gamesWindow

    screen: GamesController.screen

    WlrLayershell.namespace: "qs-games"
    overlayOpen: GamesController.isVisible
    carveBarHole: true
    barHoleThickness: SurfaceRegistry.barInset
    dismissOnOutsideClick: true
    focusTarget: content
    focusRetryInterval: 60
    maxFocusRetries: 4

    onOutsideClicked: gamesWindow.closeGames()
    onEscapeDismissed: gamesWindow.closeGames()

    readonly property bool isOpen: GamesController.isVisible

    SpringProgress {
        id: reveal
        open: gamesWindow.mountedReady && gamesWindow.isOpen
        openDuration: gamesWindow.barSmaller ? 750 : 700
        onActiveChanged: {
            if (!active) content.visible = false;
        }
    }

    readonly property real animProgress: reveal.value

    visible: reveal.active

    function closeGames() {
        GamesController.hide();
    }

    function applyOpenState() {
        if (isOpen) {
            if (content.visible) {
                content.restartOpen();
            } else {
                content.visible = true;
            }
            gamesWindow.acquireFocus();
        } else {
            gamesWindow.stopFocusAcquire();
        }
    }

    onIsOpenChanged: {
        if (mountedReady) applyOpenState();
    }

    onMountedReadyChanged: {
        if (mountedReady && gamesWindow.isOpen) gamesWindow.applyOpenState();
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            GamesController.hide();
        }
    }

    readonly property string barStyle: SurfaceRegistry.barStyle
    readonly property string barPosition: SurfaceRegistry.barPosition
    readonly property real barHeight: Math.round(s(SurfaceRegistry.barRawHeight))
    readonly property real barInset: SurfaceRegistry.barInset

    readonly property bool isSolid: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    property real cornerRadius: Math.min(ThemeBackend.borderRadius || s(12), s(28))

    readonly property bool isSideBar: SurfaceRegistry.isSideBar
    readonly property real modularGap: isSolid ? 0 : Math.round(s(10))
    readonly property real edgeOffset: (isBarEffectivelyHidden ? 0 : barInset) + modularGap

    readonly property var barSpan: {
        let _rev = SurfaceRegistry.windowsRevision;
        let name = gamesWindow.screen ? gamesWindow.screen.name : "";
        return SurfaceRegistry.barSpanOn(name);
    }
    readonly property bool hasBarSpan: barSpan.valid
    readonly property real spanStart: hasBarSpan ? (isSideBar ? barSpan.minY : barSpan.minX) : 0
    readonly property real spanEnd: hasBarSpan ? (isSideBar ? barSpan.maxY : barSpan.maxX) : (isSideBar ? height : width)
    readonly property real barEndRadius: Math.min(barStyle === "fill" ? s(12) : ThemeBackend.borderRadius, barHeight / 2)
    readonly property real panelLength: isSideBar ? panel.fullHeight : panel.fullWidth

    function fitToBar(pos, len, lo, hi) {
        let extent = hi + len + lo;
        return SurfaceRegistry.fitToBar(pos, len, hasBarSpan ? spanStart : 0, hasBarSpan ? spanEnd : 0, extent, lo, barEndRadius, cornerRadius, isSolid);
    }

    readonly property bool barSmaller: !isBarEffectivelyHidden && hasBarSpan && panelLength > spanEnd - spanStart
    readonly property real perpProgress: !barSmaller ? animProgress
        : (isOpen ? reveal.springValue(Math.min(1, reveal.time / 0.2)) : Math.min(1, animProgress / 0.55))
    readonly property real alongProgress: !barSmaller ? 1
        : (isOpen ? reveal.springValue(Math.max(0, (reveal.time - 0.15) / 0.55)) : Math.max(0, (animProgress - 0.55) / 0.45))

    readonly property bool startOnBar: (isSideBar ? panel.y : panel.x) >= spanStart + barEndRadius - 1
    readonly property bool endOnBar: (isSideBar ? panel.y + panel.height : panel.x + panel.width) <= spanEnd - barEndRadius + 1
    readonly property bool flatStart: isSolid && startOnBar
    readonly property bool flatEnd: isSolid && endOnBar

    onBarPositionChanged: if (mountedReady) GamesController.hide()
    onBarStyleChanged: if (mountedReady) GamesController.hide()

    AttachedSurface {
        id: gamesSurface
        kind: "games"
        visible: gamesWindow.visible && panel.width > 0 && panel.height > 0
        rects: [{ x: panel.x, y: panel.y, w: panel.width, h: panel.height, r: [panel.panelTopLeftRadius, panel.panelTopRightRadius, panel.panelBottomRightRadius, panel.panelBottomLeftRadius] }]
        filletRadius: gamesWindow.isSolid ? gamesWindow.cornerRadius : 0
        attachTo: gamesWindow.isSolid && !gamesWindow.isBarEffectivelyHidden ? ["bar"] : []
        publishShape: gamesWindow.isSolid && !gamesWindow.isBarEffectivelyHidden
        edges: gamesWindow.isSolid && gamesWindow.isBarEffectivelyHidden ? [gamesWindow.barPosition] : []
    }

    Item {
        id: panel
        readonly property Item glassBackdropItem: gamesSurface.backdrop

        readonly property real fullWidth: content.implicitWidth
        readonly property real fullHeight: content.implicitHeight

        readonly property real alongLength: gamesWindow.isSideBar ? fullHeight : fullWidth
        readonly property real alongExtent: gamesWindow.isSideBar ? gamesWindow.height : gamesWindow.width
        readonly property real alongFinalStart: Math.round(gamesWindow.fitToBar(Math.floor((alongExtent - alongLength) / 2), alongLength, 0, alongExtent - alongLength))
        readonly property real alongStart: gamesWindow.barSmaller ? gamesWindow.spanStart + (alongFinalStart - gamesWindow.spanStart) * gamesWindow.alongProgress : alongFinalStart
        readonly property real alongEnd: gamesWindow.barSmaller ? gamesWindow.spanEnd + (alongFinalStart + alongLength - gamesWindow.spanEnd) * gamesWindow.alongProgress : alongFinalStart + alongLength

        readonly property real panelTopLeftRadius: (gamesWindow.barPosition === "top" || gamesWindow.barPosition === "left") && gamesWindow.flatStart ? 0 : gamesWindow.cornerRadius
        readonly property real panelTopRightRadius: ((gamesWindow.barPosition === "top" && gamesWindow.flatEnd) || (gamesWindow.barPosition === "right" && gamesWindow.flatStart)) ? 0 : gamesWindow.cornerRadius
        readonly property real panelBottomLeftRadius: ((gamesWindow.barPosition === "bottom" && gamesWindow.flatStart) || (gamesWindow.barPosition === "left" && gamesWindow.flatEnd)) ? 0 : gamesWindow.cornerRadius
        readonly property real panelBottomRightRadius: (gamesWindow.barPosition === "bottom" || gamesWindow.barPosition === "right") && gamesWindow.flatEnd ? 0 : gamesWindow.cornerRadius

        width: gamesWindow.isSideBar ? Math.round(fullWidth * gamesWindow.perpProgress) : Math.round(alongEnd - alongStart)
        height: gamesWindow.isSideBar ? Math.round(alongEnd - alongStart) : Math.round(fullHeight * gamesWindow.perpProgress)

        x: {
            if (gamesWindow.barPosition === "left") return gamesWindow.edgeOffset;
            if (gamesWindow.barPosition === "right") return gamesWindow.width - gamesWindow.edgeOffset - width;
            return Math.round(alongStart);
        }

        y: {
            if (gamesWindow.barPosition === "top") return gamesWindow.edgeOffset;
            if (gamesWindow.barPosition === "bottom") return gamesWindow.height - gamesWindow.edgeOffset - height;
            return Math.round(alongStart);
        }

        MouseArea {
            anchors.fill: parent
        }

        Item {
            anchors.fill: parent
            clip: true

            GamesPopup {
                id: content
                width: Math.max(panel.fullWidth, panel.width)
                height: Math.max(panel.fullHeight, panel.height)
                x: gamesWindow.isSideBar ? (gamesWindow.barPosition === "right" ? panel.width - width : 0) : panel.alongFinalStart - panel.x
                y: gamesWindow.isSideBar ? panel.alongFinalStart - panel.y : (gamesWindow.barPosition === "bottom" ? panel.height - height : 0)
                vertical: gamesWindow.isSideBar
                cornerTopLeft: panel.panelTopLeftRadius
                cornerTopRight: panel.panelTopRightRadius
                cornerBottomLeft: panel.panelBottomLeftRadius
                cornerBottomRight: panel.panelBottomRightRadius
                backgroundColor: "transparent"
            }
        }
    }
}
