pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "../common"
import "../common/ColorMath.js" as C

// The colors of the apps that take the system's look: GTK3 and GTK4 apps (the file managers
// Thunar and Nemo among them), Qt apps (they follow GTK here: QT_QPA_PLATFORMTHEME=gtk3) and KDE
// apps (Settings → Wallpaper → GTK, Qt and KDE apps, and Controls → Appearance). Writes
// staging/kde.colors too: a KDE color scheme with the same palette. KDE apps don't follow GTK:
// scripts/AppColors.sh installs it as the scheme "Lagos" and names it for every KDE app.
// And writes
// ~/.config/lagos/app-colors/staging/gtk.css: the named colors of the adw-gtk3 theme, which
// scripts/AppColors.sh copies to ~/.config/gtk-3.0/lagos-colors.css while that switch is on
// (gtk.css imports it). Built from the panel's own palette rules (ColorPalette) for the files'
// mode and palette, so they look like the panel in each of light / dark × normal / inverted.
// Mode and palette follow the system's and the panel's unless set apart.
// Two differences from Obsidian:
//   - GTK apps reload them live only through KDE's colorreload-gtk-module (GTK_MODULES, set for
//     the session): scripts/AppColors.sh writes colors.css again on each change, which it watches.
//   - GTK's own light / dark is the system's (the theme's variant, SystemMode.sh), one for every
//     GTK app. A mode other than the system's still paints surfaces, text and shades, but small
//     details the theme draws by itself stay the system's. Hence "system" as the default mode.
// lagos_folder_color isn't GTK's: scripts/wm/FolderColors.sh paints the folder icons with it.
// It's the palette's vivid, like the browsers' seed: the accent itself is tuned for text and can
// be near white or ink. lagos_folder_symbol_color is for the symbols inside the folders (Music's
// note, Downloads' arrow…): white or the wallpaper's dark, whichever contrasts more with the folder.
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
    // The symbol inside a folder: white, or a dark ink (the wallpaper's own dark when it is dark
    // enough), whichever reads better on the folder's color
    readonly property color folderInk: C.lum(Theme.wallBackground) < 0.08 ? Theme.wallBackground : Qt.color("#141414")
    readonly property color folderSymbol: C.contrast("#ffffff", p.vivid) >= C.contrast(folderInk, p.vivid) ? Qt.color("#ffffff") : folderInk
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

/* Not GTK's: the folder icons' color and their symbols' (scripts/wm/FolderColors.sh) */
@define-color lagos_folder_color ${hex(p.vivid)};
@define-color lagos_folder_symbol_color ${hex(folderSymbol)};
`
    // ---------------- KDE color scheme ----------------
    function rgb(c) {
        c = Qt.color(c);
        return Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255);
    }
    // One [Colors:…] group: its two backgrounds and its text; the rest is shared
    function kdeGroup(name, bg, alt, fg) {
        const dim = Theme.mix(fg, bg, 0.42);
        return `[Colors:${name}]
BackgroundAlternate=${rgb(alt)}
BackgroundNormal=${rgb(bg)}
DecorationFocus=${rgb(p.accent)}
DecorationHover=${rgb(p.accent)}
ForegroundActive=${rgb(Theme.ensure(p.accent, bg, 3))}
ForegroundInactive=${rgb(dim)}
ForegroundLink=${rgb(Theme.ensure(p.accent2, bg, 4.5))}
ForegroundNegative=${rgb(p.bad)}
ForegroundNeutral=${rgb(p.warn)}
ForegroundNormal=${rgb(fg)}
ForegroundPositive=${rgb(p.good)}
ForegroundVisited=${rgb(Theme.mix(Theme.ensure(p.accent2, bg, 4.5), fg, 0.4))}
`;
    }
    readonly property string kdeText: `[ColorEffects:Disabled]
Color=56,56,56
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0.1
IntensityEffect=2

[ColorEffects:Inactive]
ChangeSelectionColor=true
Color=112,111,110
ColorAmount=0.025
ColorEffect=2
ContrastAmount=0.1
ContrastEffect=2
Enable=false
IntensityAmount=0
IntensityEffect=0

${kdeGroup("Button", p.bgAlt, p.bgHover, p.fg)}
${kdeGroup("Complementary", p.base, p.bgAlt, p.fg)}
${kdeGroup("Header", p.bgAlt, p.base, p.fg)}
${kdeGroup("Header][Inactive", p.base, p.bgAlt, p.fg)}
[Colors:Selection]
BackgroundAlternate=${rgb(Theme.mix(p.accent, p.base, 0.3))}
BackgroundNormal=${rgb(p.accent)}
DecorationFocus=${rgb(p.accent)}
DecorationHover=${rgb(p.accent)}
ForegroundActive=${rgb(p.accentText)}
ForegroundInactive=${rgb(Theme.mix(p.accentText, p.accent, 0.4))}
ForegroundLink=${rgb(p.accentText)}
ForegroundNegative=${rgb(p.accentText)}
ForegroundNeutral=${rgb(p.accentText)}
ForegroundNormal=${rgb(p.accentText)}
ForegroundPositive=${rgb(p.accentText)}
ForegroundVisited=${rgb(p.accentText)}

${kdeGroup("Tooltip", p.bgHover, p.bgAlt, p.fg)}
${kdeGroup("View", p.base, Theme.mix(p.base, p.bgAlt, 0.5), p.fg)}
${kdeGroup("Window", p.base, p.bgAlt, p.fg)}
[General]
ColorScheme=Lagos
Name=lagOS
shadeSortColumn=true

[KDE]
contrast=4

[WM]
activeBackground=${rgb(p.base)}
activeBlend=${rgb(p.fg)}
activeForeground=${rgb(p.fg)}
inactiveBackground=${rgb(p.base)}
inactiveBlend=${rgb(Theme.mix(p.fg, p.base, 0.42))}
inactiveForeground=${rgb(Theme.mix(p.fg, p.base, 0.42))}
`

    // Only once the wallpaper's palette is loaded (else the default grey would be written)
    readonly property bool ready: Object.keys(Theme.palette ?? {}).length > 0
    onTextChanged: if (ready) writer.restart()
    onKdeTextChanged: if (ready) writer.restart()
    onReadyChanged: if (ready) writer.restart()

    Timer {
        id: writer
        interval: 400
        // The KDE scheme first: scripts/AppColors.sh starts on gtk.css and reads both
        onTriggered: { kdeFile.setText(root.kdeText); file.setText(root.text); }
    }
    FileView {
        id: kdeFile
        path: root.dir + "/kde.colors"
        atomicWrites: true
        printErrors: false
        preload: false
    }
    FileView {
        id: file
        path: root.dir + "/gtk.css"
        atomicWrites: true
        printErrors: false
        preload: false
    }
}
