pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../common"

// GTK apps' colors: the file managers (Thunar, Nemo) and every GTK3 app (Settings → Wallpaper →
// Files and GTK apps, and Controls → Appearance). Writes
// ~/.config/lagos/app-colors/staging/gtk.css: the named colors of the adw-gtk3 theme, which
// scripts/AppColors.sh copies to ~/.config/gtk-3.0/lagos-colors.css while that switch is on
// (gtk.css imports it). Built from the panel's own palette rules (ColorPalette) for the files'
// mode and palette, so they look like the panel in each of light / dark × normal / inverted.
// Mode and palette follow the system's and the panel's unless set apart.
// Two differences from Obsidian:
//   - GTK apps read their colors when they start, not live.
//   - GTK's own light / dark is the system's (the theme's variant, SystemMode.sh), one for every
//     GTK app. A mode other than the system's still paints surfaces, text and shades, but small
//     details the theme draws by itself stay the system's. Hence "system" as the default mode.
// lagos_folder_color isn't GTK's: scripts/wm/FolderColors.sh paints the folder icons with it.
// It's the palette's vivid, like the browsers' seed: the accent itself is tuned for text and can
// be near white or ink.
Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/lagos/app-colors/staging"
    readonly property string modeSetting: Settings.v.gtkMode ?? "system"            // panel | system | dark | light
    readonly property string paletteSetting: Settings.v.gtkPalette ?? "panel"       // panel | normal | inverted
    readonly property bool light: modeSetting === "panel" ? Theme.chosenLight
                                : modeSetting === "system" ? Theme.systemLight : modeSetting === "light"
    readonly property bool inverted: paletteSetting === "panel" ? Theme.chosenInverted : paletteSetting === "inverted"

    ColorPalette {
        id: p
        light: root.light
        inverted: root.inverted
        opacity: 100                    // windows, not a translucent panel: opaque surfaces
        wallBackground: Theme.wallBackground
        wallForeground: Theme.wallForeground
        palette: Theme.palette
    }
    function hex(c) {
        c = Qt.color(c);
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }
    // The theme's shadows under bars and around cards: strong on dark, faint on light
    readonly property string shade: light ? "rgba(0, 0, 6, 0.07)" : "rgba(0, 0, 6, 0.25)"
    readonly property string edge: light ? "rgba(0, 0, 6, 0.07)" : "rgba(0, 0, 6, 0.36)"
    readonly property string barShade: light ? "rgba(0, 0, 6, 0.12)" : "rgba(0, 0, 6, 0.36)"

    readonly property string text: `/* lagOS colors for GTK apps: written by the Quickshell panel (services/GtkTheme.qml),
 * ${light ? "light" : "dark"}, ${inverted ? "inverted" : "normal"} palette. Don't edit: it's rewritten.
 * Destructive, error, warning and success keep the theme's own colors. */

/* Accent: selection, active buttons, progress; accent_color is the accent as text or an icon */
@define-color accent_bg_color ${hex(p.accent)};
@define-color accent_fg_color ${hex(p.accentText)};
@define-color accent_color ${hex(Theme.ensure(p.accent, p.base, 4.5))};

/* Base surfaces: the panel's base */
@define-color window_bg_color ${hex(p.base)};
@define-color window_fg_color ${hex(p.fg)};
@define-color view_bg_color ${hex(p.base)};
@define-color view_fg_color ${hex(p.fg)};
@define-color headerbar_bg_color ${hex(p.base)};
@define-color headerbar_fg_color ${hex(p.fg)};
@define-color headerbar_backdrop_color @window_bg_color;
@define-color headerbar_shade_color ${barShade};
@define-color secondary_sidebar_bg_color ${hex(p.base)};
@define-color secondary_sidebar_fg_color ${hex(p.fg)};

/* Raised surfaces: the panel's zone color, and its hover color for what floats */
@define-color sidebar_bg_color ${hex(p.bgAlt)};
@define-color sidebar_fg_color ${hex(p.fg)};
@define-color sidebar_backdrop_color @sidebar_bg_color;
@define-color sidebar_shade_color ${shade};
@define-color sidebar_border_color ${edge};
@define-color card_bg_color ${hex(p.bgAlt)};
@define-color card_fg_color ${hex(p.fg)};
@define-color card_shade_color ${edge};
@define-color dialog_bg_color ${hex(p.bgAlt)};
@define-color dialog_fg_color ${hex(p.fg)};
@define-color popover_bg_color ${hex(p.bgHover)};
@define-color popover_fg_color ${hex(p.fg)};
@define-color popover_shade_color ${shade};
@define-color thumbnail_bg_color ${hex(p.bgHover)};
@define-color thumbnail_fg_color ${hex(p.fg)};
@define-color shade_color ${shade};

/* Not GTK's: the folder icons' color (scripts/wm/FolderColors.sh) */
@define-color lagos_folder_color ${hex(p.vivid)};
`
    // Only once the wallpaper's palette is loaded (else the default grey would be written)
    readonly property bool ready: Object.keys(Theme.palette ?? {}).length > 0
    onTextChanged: if (ready) writer.restart()
    onReadyChanged: if (ready) writer.restart()

    Timer {
        id: writer
        interval: 400
        onTriggered: file.setText(root.text)
    }
    FileView {
        id: file
        path: root.dir + "/gtk.css"
        atomicWrites: true
        printErrors: false
        preload: false
    }
}
