/* Greenleaf installer slideshow: plain text about the distro, one slide every 12 s. CC0. */
import QtQuick 2.0;
import calamares.slideshow 1.0;

Presentation
{
    id: presentation

    // Slides sit inside a margin; paint it too, or it shows white around them.
    Rectangle { anchors.fill: parent; color: "#1B2419"; z: -1 }

    Timer {
        interval: 12000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: presentation.goToNextSlide()
    }

    component GreenSlide: Slide {
        property string heading
        property string body
        Rectangle { anchors.fill: parent; color: "#1B2419" }
        Column {
            anchors.centerIn: parent
            width: parent.width * 0.8
            spacing: 18
            Text {
                width: parent.width
                text: heading
                color: "#a8c98a"
                font.pixelSize: 26
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
            }
            Text {
                width: parent.width
                text: body
                color: "#D8E4CF"
                font.pixelSize: 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                textFormat: Text.StyledText
            }
        }
    }

    GreenSlide {
        heading: "Welcome to Greenleaf"
        body: "A dwm-flavored Arch Linux spin. Everything Arch has is one <b>pacman</b> or <b>yay</b> away."
    }
    GreenSlide {
        heading: "Logging in"
        body: "Greenleaf has no login screen. Sign in on the console, then type <b>startx</b> to start the desktop."
    }
    GreenSlide {
        heading: "Getting around"
        body: "<b>Alt+P</b> opens the launcher: type an app name or what it does (\"notes\", \"photos\").<br/>"
            + "<b>Alt+Shift+Enter</b> opens a terminal. <b>Alt+1</b>…<b>9</b> switch tags."
    }
    GreenSlide {
        heading: "The status bar"
        body: "Click any block for details: CPU, GPU, memory, network, volume and the calendar under the clock. "
            + "Scroll on the volume to change it."
    }
    GreenSlide {
        heading: "If dwm freezes"
        body: "<b>Ctrl+Alt+Delete</b> restarts dwm in place. Your windows stay open."
    }
    GreenSlide {
        heading: "Staying up to date"
        body: "Greenleaf is rolling, like Arch: run <b>sudo pacman -Syu</b> (or <b>yay</b>) every week or two."
    }

    function onActivate() { presentation.currentSlide = 0; }
    function onLeave() { }
}
