pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// User settings (Controls → ⚙ Settings): one JSON file, defaults in code.
//   Settings.v.<key>            current value (bind to it)
//   Settings.set(key, value)    change + save (undo with Settings.undo())
//   Settings.reset(sectionId)   back to the defaults of one section
// `sections` is the schema the Settings view is generated from: adding a
// setting = a default below + a row in its section. Rows marked `system` change
// files outside the panel (hypridle, BatteryNotify.sh…); services/SystemSettings.qml
// applies them.
// File: ~/.config/lagos/panel-settings.json (outside the repo, like todo.json).
Singleton {
    id: root

    readonly property var defaults: ({
        // Appearance (the theme is also set from Controls → Dark mode)
        language: "system",                                      // common/Tr.qml
        alertMark: "auto", alertShape: "pill",                   // how warnings stand out (Theme.markOf)
        mode: "system", inverted: false, themeScope: "both", themeLaunchers: ["all"], appearanceApps: [], opacity: 72, blur: true, animations: true, rofiPosition: "bottom",
        blurLevel: "soft", blurOffApps: [],                       // Hyprland's blur strength; apps without it (scripts/wm/Blur.sh)
        // Panel
        openTab: "Overview", closeOutside: true, dimHover: true, width: 50, height: 50,
        // Notifications
        dndSched: false, dndWindow: "23:00-07:00", critical: true, popupSecs: 6, history: 100,
        // Where popups appear, per type (services/Notifs.qml placeKind)
        posLevel: "top", posBrightness: "island", posOpacity: "top", posSystem: "top", posMessage: "bottom-right", posMedia: "top-right", posApp: "top-right",
        posCall: "top-left", posSecurity: "top", posReminder: "top-right", posProgress: "top-right",
        maxPopups: 3, popupMargin: 10, groupMessages: true, msgPicture: "photo", callsThroughDnd: true, downloadsThroughDnd: true, notifTheme: "panel",
        appRules: ({}),                                           // appName → place | "off" | "brief" | "mute"
        // Demos: the two people in the test notifications (scripts/wm/NotifDemo.sh)
        demoPersonX: "Persona X", demoPersonY: "Persona Y",
        // Power & idle (system)
        dim: 300, warn: 540, lock: 600, screenOff: 630, suspend: 1200, mediaGuard: true,
        lidBattery: "suspend", lidAc: "lock", lidDocked: "nothing",  // scripts/wm/LaptopLid.sh
        battery: [50, 20, 10, 5], loginProfile: "keep",
        // Weather & calendar
        weekStart: 0, calRefresh: 30, agendaView: "list", weatherPlace: "auto",
        dueStages: [4320, 1440, 180, 60], briefOn: true, briefHour: 7, soonEvent: 30, soonDue: 6,  // services/Events.qml
        // Wallpaper
        wallust: true, rotate: false, rotateMin: 30,
        // Apps that follow the wallpaper colors (scripts/AppColors.sh; the state file is the truth)
        appColorsThunderbird: true, appColorsFirefox: true, appColorsBrowsers: true, browserMode: "panel", browserPalette: "panel", obsidianMode: "panel", obsidianPalette: "panel", appColorsVesktop: true, appColorsObsidian: true,
        appColorsNvim: true, appColorsBtop: true, appColorsGtk: true, gtkMode: "system", gtkPalette: "panel",
        // Night light schedule (services/Toggles.qml): "off" | "sun" | "hours";
        // the hours are minutes of the day (21:00 = 1260)
        nightSchedule: "off", nightOnAt: 1260, nightOffAt: 420,
        // Not shown in Settings (set from Controls)
        nightTemp: 4500,
        recTarget: "screen", recAudio: "system", recFps: 60,     // screen recording (services/Recorder.qml)
        mediaMode: "player", radioStation: "Radio BUAP",         // Media tab: player / radio / library view (services/Radio.qml)
        mediaLyrics: false,                                      // Media tab: lyrics instead of the big title (services/Lyrics.qml)
        libraryView: "grid", librarySort: "recent",              // Media → Library albums: grid / list; recent / added / alpha / artist / year
        // Top bar (TopBar.qml, bar/, services/BarState.qml)
        barEnabled: true, barStyle: "islands", barHeight: 36, barAccent: "auto",
        startPinned: null,                                       // start menu's pinned apps (desktop ids); null = defaults
        barLeft: ["logo", "tray", "workspaces", "window"], barCenter: ["bell", "island", "caffeine"],
        barRight: ["glance", "cpu", "ram", "disk", "temp", "wifi", "bluetooth", "battery", "power"],
        barDetailGap: 200, barScroll: "always",
        barBellCount: true,   // the count on a badge on the bell
        barEmptyWs: "show", barWsIcons: true, barWsComms: true, barDate: true, bar24h: true, barIslandMessages: true, barIslandColor: "wallpaper",
        // Comms dock (services/Comms.qml): apps kept hidden, shown above the dock by SUPER Y
        commsApps: ["name:WhatsApp Web", "net.thunderbird.Thunderbird", "com.github.IsmaelMartinez.teams_for_linux"],
        commsLife: {},                                           // per app: "login" (default) · "demand" · minutes unused before closing
    })

    property var v: defaults
    property bool loaded: false
    property var lastSnapshot: null           // for undo
    signal changed(string key)

    function set(key, value) {
        if (JSON.stringify(v[key]) === JSON.stringify(value)) return;
        lastSnapshot = v;
        const o = Object.assign({}, v);
        o[key] = value;
        v = o;
        save.restart();
        changed(key);
    }
    function undo() {
        if (!lastSnapshot) return;
        const before = v;
        v = lastSnapshot;
        lastSnapshot = null;
        save.restart();
        for (const k in v) if (JSON.stringify(v[k]) !== JSON.stringify(before[k])) changed(k);
    }
    function reset(sectionId) {
        const sec = sections.find(s => s.id === sectionId);
        if (!sec) return;
        lastSnapshot = v;
        const o = Object.assign({}, v);
        const keys = [];
        for (const g of sec.groups) for (const r of g.rows) if (r.key) { o[r.key] = defaults[r.key]; keys.push(r.key); }
        v = o;
        save.restart();
        for (const k of keys) changed(k);
    }

    // Rofi menus grouped for Appearance → Launchers. `configs`: the
    // config/hypr/rofi/config-*.rasi files of the group, each importing
    // ~/.config/lagos/rofi/<id>.rasi (written by services/LauncherTheme.qml).
    // "apps" is config.rasi itself: SUPER D and every menu without its own config.
    readonly property var launcherGroups: [
        { id: "apps", label: "Apps", configs: [] },
        { id: "clipboard", label: "Clipboard & emoji", configs: ["clipboard", "emoji"] },
        { id: "keybinds", label: "Keybinds", configs: ["keybinds", "emacs-keybinds"] },
        { id: "wallpapers", label: "Wallpapers", configs: ["wallpaper", "wallpaper-effect"] },
        { id: "calc", label: "Calc & search", configs: ["calc", "search"] },
        { id: "other", label: "Other menus", configs: ["Animations", "Monitors", "layout", "edit", "rofi-theme",
            "kitty-theme", "ghostty-theme", "starship", "zsh-theme", "waybar-layout", "waybar-style",
            "rofi-Beats", "rofi-Beats-menu"] }
    ]

    // Places a notification popup can appear (NotificationPopups.qml), or the
    // bar's island (bar/Island.qml: levels and progress as a bar, the rest like
    // a message; top center while the island isn't on the bar)
    readonly property var notifPlaces: [["top", "Top center"], ["top-left", "Top left"], ["top-right", "Top right"], ["bottom-right", "Bottom right"],
                                        ["bottom", "Bottom center"], ["island", "Island (bar)"], ["off", "Don't show (history only)"]]

    // ---------------- Schema ----------------
    // Row types: switch · seg (opts [value, label]) · select (opts [value, label]) ·
    // range (min, max, step, unit: "%", "min", "time", "") · chips (opts: values
    // or [value, label]; multi; `all`: the value meaning "every option", exclusive) ·
    // keys (value: [..]) · info (value or infoKey from SystemSettings.about)
    // Any row: `visibleIf: v => …` (v = Settings.v) shows it only when true.
    readonly property var sections: [
        { id: "appearance", icon: "", label: "Appearance", lead: "How the panel and the Rofi menus look. Changes apply right away.", groups: [
            { title: "Language", rows: [
                { key: "language", label: "Language", help: "Of the bar, the panel and their menus. System: the language chosen when installing", type: "seg",
                  opts: [["system", "System"], ["en", "English"], ["es", "Español"]] } ] },
            { title: "Panel & launchers", rows: [
                { key: "mode", label: "Mode", help: "Only the panel and Rofi. Apps and browsers: Settings → Wallpaper → Apps that follow the colors", type: "seg",
                  opts: [["system", "Follow system"], ["dark", "Dark"], ["light", "Light"]] },
                { key: "inverted", label: "Palette", help: "Inverted: surfaces take the wallpaper color", type: "seg",
                  opts: [[false, "Normal"], [true, "Inverted"]] },
                { key: "themeScope", label: "Apply to", help: "The rest keeps the default theme (dark, normal)", type: "seg",
                  opts: [["panel", "Panel only"], ["both", "Panel & launchers"], ["launchers", "Launchers only"]] },
                { key: "themeLaunchers", label: "Launchers", help: "Which Rofi menus follow it", type: "chips", all: "all",
                  opts: [["all", "All"]].concat(launcherGroups.map(g => [g.id, g.label])),
                  visibleIf: v => v.themeScope !== "panel" },
                { key: "appearanceApps", label: "In the Appearance panel", help: "Apps shown below Apply to (Controls → Dark mode), each with lagOS colors or its own look, its mode and its palette", type: "chips",
                  opts: [["browsers", "Browsers"], ["obsidian", "Obsidian"], ["files", "GTK, Qt and KDE apps"]] } ] },
            { title: "Panel surface", rows: [
                { key: "opacity", label: "Opacity", help: "Of the panel card · light and inverted modes add a little", type: "range", min: 50, max: 100, step: 1, unit: "%" },
                { key: "animations", label: "Animations", help: "Color and highlight transitions", type: "switch" } ] },
            { title: "Blur", rows: [
                { key: "blurLevel", label: "Strength", help: "One for everything see-through: windows, the bar, the panel and the screen behind it (Hyprland can't make it different per app). Also SUPER ALT O", type: "seg", system: true,
                  opts: [["off", "Off"], ["soft", "Soft"], ["medium", "Medium"], ["strong", "Strong"]] },
                { key: "blur", label: "Panel and bar", help: "Frosted panel card and bar groups", type: "switch", system: true },
                { key: "dimHover", label: "Behind the open panel", help: "The rest of the screen while the pointer is on the panel", type: "seg",
                  opts: [[true, "Blurred and dimmed"], [false, "Sharp"]] },
                { key: "blurOffApps", label: "Apps without blur", help: "Their see-through windows show what's behind sharp, without frosting", type: "blurapps", system: true } ] },
            { title: "Warnings", rows: [
                { key: "alertMark", label: "Mark warnings", help: "Readings past their limits (CPU, memory, temperature…) are always amber or red. A solid mark makes them stand out on a wallpaper that already has those colors", type: "seg",
                  opts: [["auto", "When the wallpaper has red / amber"], ["always", "Always"], ["never", "Color only"]] },
                { key: "alertShape", label: "Mark", help: "A solid amber / red shape behind the reading", type: "seg",
                  opts: [["pill", "Icon and number"], ["icon", "Icon only"]],
                  visibleIf: v => v.alertMark !== "never" } ] },
            { title: "Menus (rofi)", rows: [
                { key: "rofiPosition", label: "Where menus open", help: "App launcher, keybinds, clipboard, wallpapers… Same look either way", type: "seg",
                  opts: [["bottom", "Slide up from the bottom"], ["center", "Floating, centered"]], system: true } ] } ] },
        { id: "panel", icon: "", label: "Panel", lead: "Where the panel opens and how it closes.", groups: [
            { title: "Behavior", rows: [
                { key: "openTab", label: "Tab when opening", type: "select",
                  opts: [["Overview", "Overview"], ["Notifications", "Notifications"], ["Calendar", "Calendar"], ["Controls", "Controls"]] },
                { key: "closeOutside", label: "Close on a click outside", type: "switch" } ] },
            { title: "Size", rows: [
                { key: "width", label: "Width", help: "Share of the usable screen", type: "range", min: 35, max: 80, step: 1, unit: "%" },
                { key: "height", label: "Height", type: "range", min: 35, max: 80, step: 1, unit: "%" } ] } ] },
        { id: "bar", icon: "\uf2d0", label: "Bar", lead: "The bar at the top: how it looks and what it shows. Its colors come from the wallpaper, like the panel's.", groups: [
            { title: "Bar", rows: [
                { key: "barEnabled", label: "Use this bar", help: "Off: waybar comes back (SUPER CTRL ALT B hides or shows this one)", type: "switch", system: true } ] },
            { title: "Look", rows: [
                { key: "barStyle", label: "Style", help: "Islands: each group floats like the panel's cards", type: "seg",
                  opts: [["islands", "Islands"], ["full", "Full bar"], ["floating", "Floating"]] },
                { key: "barHeight", label: "Height", type: "seg", opts: [[32, "32"], [36, "36"], [40, "40"]] },
                { key: "barAccent", label: "Accent", help: "Auto: the panel's. Or any color of the wallpaper's palette", type: "swatches" },
                { key: "barDetailGap", label: "Details: gap to the center (px)", help: "The window title (right after the workspaces) and the music / weather (right before the readings) fill toward the center, stopping this far from the bell and caffeine (the same on both sides)", type: "range", min: 40, max: 320, step: 10, unit: "" },
                { key: "barScroll", label: "Long text", help: "Text that doesn't fit (window title, weather, what's due) scrolls sideways. Only on hover saves resources: it stays still until you point at it, so the bar isn't redrawn on every frame (less CPU and battery)", type: "seg",
                  opts: [["always", "Scroll"], ["hover", "Only on hover"]] } ] },
            { title: "Modules", rows: [
                { key: "barLeft", label: "Left", type: "chips", opts: [["logo", "Logo"], ["tray", "Tray"], ["workspaces", "Workspaces"], ["window", "Window / weather"]] },
                { key: "barCenter", label: "Center", help: "The island stays at the exact center of the screen", type: "chips",
                  opts: [["bell", "Notifications"], ["island", "Island"], ["caffeine", "Caffeine"]] },
                { key: "barRight", label: "Right", help: "Click the stats, network or battery for the system popup", type: "chips",
                  opts: [["glance", "Reminder / music"], ["cpu", "CPU"], ["ram", "RAM"], ["disk", "Disk"], ["temp", "Temp"], ["wifi", "Wi-Fi"],
                         ["bluetooth", "Bluetooth"], ["battery", "Battery"], ["power", "Power"]] } ] },
            { title: "Workspaces and clock", rows: [
                { key: "barEmptyWs", label: "Empty workspaces", type: "seg", opts: [["hide", "Hide"], ["show", "Show 1–5"]] },
                { key: "barWsIcons", label: "Icons of the apps on each workspace", type: "switch" },
                { key: "barWsComms", label: "Comms dock button", help: "After the workspaces: shows or hides the Comms dock (like Super Y), with the unread count. Right click: its settings", type: "switch" },
                { key: "barDate", label: "Date next to the time", type: "switch" },
                { key: "bar24h", label: "24-hour clock", type: "switch" } ] },
            { title: "Notifications bell", rows: [
                { key: "barBellCount", label: "Show the count on the bell", help: "While there are notifications, their number sits on a badge on the bell (not during Do Not Disturb)", type: "switch" } ] },
            { title: "Island", rows: [
                { key: "barIslandMessages", label: "Messages on the island", help: "Chat messages stretch the island with the chat's photo instead of a popup. Hover: the whole message, Reply and Open", type: "switch" },
                { key: "barIslandColor", label: "Island color", help: "Wallpaper: its darkest color. Black: pure black, like a phone's island", type: "seg",
                  opts: [["wallpaper", "Wallpaper"], ["black", "Black"]] } ] } ] },
        { id: "notifications", icon: "", label: "Notifications", lead: "Where popups appear, quiet hours and history.", groups: [
            { title: "Look", rows: [
                { key: "notifTheme", label: "Colors", help: "Of the popups. Critical ones keep their dark look", type: "select",
                  opts: [["panel", "Same as the panel"], ["system", "Same as the system"], ["dark", "Dark"], ["light", "Light"], ["inverted", "Inverted"]] },
                { key: "popupMargin", label: "Distance from the screen edges (px)", help: "Windows keep 6 px (Hyprland's gaps_out): at 10 a popup over a window's corner sits 4 px inside it on both sides, its curve like the window's. Their corners always round like the windows", type: "range", min: 0, max: 40, step: 1, unit: "" },
                { label: "Try them", help: "Test notifications of every kind: Settings → Demos", type: "info", value: "Demos" } ] },
            { title: "Where popups appear", rows: [
                { key: "posCall", label: "Calls", help: "Incoming calls ring until answered or declined", type: "select", opts: notifPlaces.filter(o => o[0] !== "off" && o[0] !== "island") },
                { key: "posSecurity", label: "Security codes", help: "2FA / login codes (with a Copy button), sign-in alerts, password prompts", type: "select", opts: notifPlaces.filter(o => o[0] !== "island") },
                { key: "posReminder", label: "Reminders", help: "Calendar events: they stay until dismissed", type: "select", opts: notifPlaces },
                { key: "posLevel", label: "Volume", help: "Level bars: volume and mic", type: "select", opts: notifPlaces },
                { key: "posBrightness", label: "Brightness", help: "The screen's and the keyboard's level bars", type: "select", opts: notifPlaces },
                { key: "posOpacity", label: "Window opacity", help: "The focused window's level bar (SUPER CTRL O)", type: "select", opts: notifPlaces },
                { key: "posSystem", label: "System", help: "Battery, network, devices, screenshots, recordings, scripts", type: "select", opts: notifPlaces },
                { key: "posMessage", label: "Messages", help: "WhatsApp, Telegram, Teams, Discord, email…", type: "select", opts: notifPlaces },
                { key: "posMedia", label: "Now playing", help: "Track changes from Spotify and other players", type: "select", opts: notifPlaces },
                { key: "posProgress", label: "Progress", help: "Downloads, copies, updates: a bar that fills in place", type: "select", opts: notifPlaces },
                { key: "posApp", label: "Other apps", help: "Browser and everything else", type: "select", opts: notifPlaces },
                { label: "Critical", help: "Always at the top center, so they can't be missed", type: "info", value: "Top center" },
                { key: "maxPopups", label: "At most per place", help: "More wait their turn, newest first", type: "range", min: 1, max: 6, step: 1, unit: "" } ] },
            { title: "Behavior", rows: [
                { key: "groupMessages", label: "Group messages by conversation", help: "One card per chat (“Ana · 3 messages”); each one stays in the history", type: "switch" },
                { key: "msgPicture", label: "Picture on messages", help: "The chat's photo, with the app's icon on its corner, or just the app's icon. Chats without a photo show the icon", type: "seg",
                  opts: [["photo", "Chat photo"], ["icon", "App icon"]] },
                { key: "callsThroughDnd", label: "Calls ring through Do Not Disturb", type: "switch" },
                { key: "downloadsThroughDnd", label: "Finished downloads show through Do Not Disturb", help: "You started them, so you're waiting for them (category transfer.complete)", type: "switch" } ] },
            { title: "Per app", rows: [
                { key: "appRules", label: "Rules", help: "Send an app elsewhere, history only, popup only (shown even in Do Not Disturb, gone with its popup, never kept), or mute it. Apps show up here after their first notification", type: "apprules" } ] },
            { title: "Do Not Disturb", rows: [
                { key: "dndSched", label: "Turn on automatically", help: "Every day, during the hours below", type: "switch" },
                { key: "dndWindow", label: "Quiet hours", type: "select",
                  opts: [["22:00-07:00", "22:00 – 07:00"], ["23:00-07:00", "23:00 – 07:00"], ["00:00-08:00", "00:00 – 08:00"], ["01:00-09:00", "01:00 – 09:00"]] },
                { key: "critical", label: "Let critical notifications through", type: "switch" } ] },
            { title: "Popups and history", rows: [
                { key: "popupSecs", label: "Popup duration", help: "Low urgency: half; critical: 30 s", type: "select",
                  opts: [[3, "3 s"], [6, "6 s"], [10, "10 s"], [0, "Until dismissed"]] },
                { key: "history", label: "Keep in history", help: "Oldest ones are removed", type: "range", min: 10, max: 300, step: 10, unit: "" } ] } ] },
        { id: "comms", icon: "\uf27a", label: "Comms dock",
          lead: "Messaging and mail apps kept running out of sight, so their notifications arrive. SUPER Y shows them full screen above a dock.", groups: [
            { title: "Apps", rows: [
                { key: "commsApps", label: "In the dock", help: "Each one hidden in its own workspace. Always on: opens at login, so its notifications arrive. When picked: opens only when you choose it. Closes after: also quits once that long passes without using it (not while it plays music). Remove one and its window comes back to the current workspace", type: "commsapps" } ] } ] },
        { id: "startup", icon: "\uf135", label: "Startup apps", system: true,
          lead: "What opens on its own when you log in, and what it holds right now. Off takes effect from the next login; ■ stops it now. Also in the tray's Startup view.", groups: [
            { title: "Apps", rows: [
                { label: "Start at login", help: "XDG autostart: ~/.config/autostart over /etc/xdg/autostart (off: Hidden=true in your copy)", type: "startupapps", kind: "xdg" } ] },
            { title: "Started by Hyprland", rows: [
                { label: "Your startup commands", help: "startup_commands in UserConfigs/user_startup.lua: off comments the line out, and Hyprland reloads its config. The panel's own line stays", type: "startupapps", kind: "hypr" } ] } ] },
        { id: "power", icon: "", label: "Power & idle", system: true,
          lead: "Idle timeouts (hypridle), what closing the lid does, battery alerts and the power profile.", groups: [
            { title: "When idle", rows: [
                { key: "dim", label: "Dim the screen after", type: "range", min: 60, max: 1800, step: 30, unit: "time", system: true },
                { key: "warn", label: "“You are idle” notice after", type: "range", min: 60, max: 1800, step: 30, unit: "time", system: true },
                { key: "lock", label: "Lock after", type: "range", min: 120, max: 3600, step: 30, unit: "time", system: true },
                { key: "screenOff", label: "Turn the screen off after", type: "range", min: 120, max: 3600, step: 30, unit: "time", system: true },
                { key: "suspend", label: "Suspend after", type: "range", min: 300, max: 7200, step: 60, unit: "time", system: true },
                { key: "mediaGuard", label: "Not while media is playing", help: "Skip lock, screen off and suspend", type: "switch", system: true } ] },
            { title: "Closing the lid", rows: [
                { key: "lidBattery", label: "On battery", type: "select", system: true,
                  opts: [["suspend", "Suspend"], ["lock", "Lock and turn the screen off"], ["screenoff", "Only turn the screen off"]] },
                { key: "lidAc", label: "Plugged in", type: "select", system: true,
                  opts: [["suspend", "Suspend"], ["lock", "Lock and turn the screen off"], ["screenoff", "Only turn the screen off"]] },
                { key: "lidDocked", label: "With an external monitor", help: "Unplugging the monitor with the lid closed does what's chosen above", type: "select", system: true,
                  opts: [["nothing", "Keep working on the monitor"], ["lock", "Lock"], ["suspend", "Suspend"]] },
                { label: "Handled by", help: "lagos-lid.service. Without it (or outside Hyprland) logind decides: suspend on battery, nothing when plugged in", type: "info", infoKey: "lidService" } ] },
            { title: "Battery", rows: [
                { key: "battery", label: "Alert at", help: "10% and below show a big popup", type: "chips", opts: [50, 30, 20, 15, 10, 5], unit: "%", system: true },
                { key: "loginProfile", label: "Power profile at login", type: "select",
                  opts: [["keep", "Keep the last one"], ["power-saver", "Power saver"], ["balanced", "Balanced"], ["performance", "Performance"]] } ] } ] },
        { id: "weather", icon: "", label: "Weather & calendar", lead: "Where the weather is for, the calendar, reminders of what's due and quick capture.", groups: [
            { title: "Weather", rows: [
                // Units are not here: the weather cache is shared with waybar, which
                // takes them from $WEATHER_UNITS (Hyprland startup)
                { key: "weatherPlace", label: "Weather for", help: "Where you are comes from the internet connection (IP); home is the place below", type: "seg",
                  opts: [["auto", "Where I am"], ["home", "Home"]] },
                { label: "Home location", help: "~/.config/lagos/weather-home", type: "info", infoKey: "weatherHome" } ] },
            { title: "Calendar", rows: [
                { key: "weekStart", label: "Week starts on", type: "seg", opts: [[0, "Sunday"], [1, "Monday"]] },
                { key: "calRefresh", label: "Refresh events every", type: "select", opts: [[15, "15 min"], [30, "30 min"], [60, "1 hour"]] },
                { label: "Sources", help: "Evolution webcal + ~/.config/lagos/calendars/*.ics", type: "info", infoKey: "calendars" } ] },
            { title: "Reminders", rows: [
                { key: "dueStages", label: "Remind me of what's due", help: "Before each to-do with a date and each Teams assignment; when overdue too. Each stays until you answer: Done · In 1 h · Tomorrow", type: "chips",
                  opts: [[10080, "1 week"], [4320, "3 days"], [1440, "1 day"], [180, "3 h"], [60, "1 h"], [30, "30 min"]] },
                { key: "briefOn", label: "Morning brief", help: "Today's events, what's due and the open to-dos, once a day", type: "switch" },
                { key: "briefHour", label: "Morning brief at", help: "Or the first time you turn on the computer after it", type: "select",
                  opts: [[5, "5:00"], [6, "6:00"], [7, "7:00"], [8, "8:00"], [9, "9:00"], [10, "10:00"]], visibleIf: v => v.briefOn },
                { key: "soonEvent", label: "Events on the bar", help: "The left of the bar shows the next one this long before it starts (instead of the window title)", type: "select",
                  opts: [[0, "Never"], [15, "15 min before"], [30, "30 min before"], [60, "1 h before"]] },
                { key: "soonDue", label: "Deadlines on the bar", help: "The left of the bar shows what's due this long before (overdue ones always)", type: "select",
                  opts: [[0, "Only overdue"], [3, "3 h before"], [6, "6 h before"], [12, "12 h before"], [24, "1 day before"]] } ] },
            { title: "Quick capture", rows: [
                { label: "Add anything", help: "SUPER Z: one line in your words (“entregar reporte viernes 18:00”, “clase mañana de 10 a 12 @ CCO3 310”, “pagar la luz cada mes”). SUPER SHIFT Z: the selected text. Notifications have an Add button", type: "info", value: "SUPER Z" } ] } ] },
        { id: "wallpaper", icon: "", label: "Wallpaper", lead: "Wallpaper folder and automatic changes.", groups: [
            { title: "Wallpaper", rows: [
                { label: "Folder", type: "info", infoKey: "wallpaperDir", mono: true },
                { label: "Current", type: "info", infoKey: "wallpaper", mono: true },
                { key: "wallust", label: "Take colors from the wallpaper", help: "wallust → panel, waybar, rofi, kitty, borders. Off keeps the current colors", type: "switch", system: true },
                { key: "rotate", label: "Change automatically", help: "A random one from the folder", type: "switch" },
                { key: "rotateMin", label: "Every", type: "select", opts: [[15, "15 min"], [30, "30 min"], [60, "1 hour"], [180, "3 hours"]] } ] },
            { title: "Apps that follow the colors", rows: [
                { key: "appColorsThunderbird", label: "Thunderbird", help: "Restarts by itself, hidden, when you're not using it", type: "switch", system: true },
                { key: "appColorsFirefox", label: "Firefox", help: "Changes at once. Needs the Pywalfox add-on and `pywalfox install`. Off: Pywalfox's Reset brings Firefox's colors back", type: "switch", system: true },
                { key: "appColorsBrowsers", label: "Browsers (Chromium)", help: "Brave, Chrome, Chromium, Edge: the wallpaper's color is the seed of their theme; changes at once. Once per computer: sudo scripts/wm/BrowserPolicies.sh", type: "switch", system: true },
                { key: "browserMode", label: "Browser mode", help: "Light or dark, for these browsers and Firefox", type: "seg",
                  opts: [["panel", "Like the panel"], ["system", "System"], ["dark", "Dark"], ["light", "Light"]],
                  visibleIf: v => v.appColorsBrowsers || v.appColorsFirefox },
                { key: "browserPalette", label: "Browser palette", help: "Inverted: Chromium's vibrant colors (surfaces take more of the wallpaper's color). Applies the next time the browser starts", type: "seg",
                  opts: [["panel", "Like the panel"], ["normal", "Normal"], ["inverted", "Inverted"]],
                  visibleIf: v => v.appColorsBrowsers },
                { key: "appColorsVesktop", label: "Vesktop (Discord)", help: "Changes at once. The first time: Vencord → Themes → turn on “lagOS wallpaper”", type: "switch", system: true },
                { key: "appColorsObsidian", label: "Obsidian", help: "Changes at once. The first time: Appearance → CSS snippets → turn on “lagos-wallpaper”", type: "switch", system: true },
                { key: "obsidianMode", label: "Obsidian mode", help: "Light or dark, with the panel's own palette", type: "seg",
                  opts: [["panel", "Like the panel"], ["system", "System"], ["dark", "Dark"], ["light", "Light"]],
                  visibleIf: v => v.appColorsObsidian },
                { key: "obsidianPalette", label: "Obsidian palette", help: "Inverted: the surfaces take the wallpaper's color, like the panel's", type: "seg",
                  opts: [["panel", "Like the panel"], ["normal", "Normal"], ["inverted", "Inverted"]],
                  visibleIf: v => v.appColorsObsidian },
                { key: "appColorsNvim", label: "Neovim", help: "Changes at once, in every open Neovim. Its default theme, lagos-wallpaper (first in <leader>uC)", type: "switch", system: true },
                { key: "appColorsBtop", label: "btop", help: "Changes at once. Off: back to the theme it had", type: "switch", system: true },
                { key: "appColorsGtk", label: "GTK, Qt and KDE apps", help: "Thunar and every GTK app with their folder icons, Qt apps and KDE apps. GTK3 apps change at once, the others the next time they open. Needs the adw-gtk3 theme", type: "switch", system: true },
                { key: "gtkMode", label: "GTK, Qt and KDE mode", help: "Light or dark, with the panel's own palette. The details GTK draws by itself stay the system's", type: "seg",
                  opts: [["panel", "Like the panel"], ["system", "System"], ["dark", "Dark"], ["light", "Light"]],
                  visibleIf: v => v.appColorsGtk },
                { key: "gtkPalette", label: "GTK, Qt and KDE palette", help: "Inverted: the surfaces take the wallpaper's color, like the panel's", type: "seg",
                  opts: [["panel", "Like the panel"], ["normal", "Normal"], ["inverted", "Inverted"]],
                  visibleIf: v => v.appColorsGtk },
                { label: "Terminal and Starship", help: "kitty, ghostty and the prompt follow on their own", type: "info", value: "Always" },
                { label: "Panel, bar, launchers and borders", help: "Take colors from the wallpaper, above", type: "info", value: "Always" } ] } ] },
        { id: "modes", icon: "\uf0b1", label: "Modes", lead: "What the desktop is for right now: which notifications get through, which apps the comms dock shows, caffeine, night light, dark theme, game mode, apps to open, a timer or Pomodoro. Choose one in the bar (the button right of the island) or with SUPER ALT M. What a mode turns on or off comes back when it ends.", groups: [
            { title: "Your modes", rows: [
                { label: "Modes", help: "Built in: panel/modes. Yours and your changes: ~/.config/lagos/modes", type: "modes" } ] } ] },
        { id: "night", icon: "\uf186", label: "Night light", lead: "Warmer colors in the evening, easier on the eyes. Like in Windows, it can turn on and off by itself.", groups: [
            { title: "Schedule", rows: [
                { key: "nightSchedule", label: "Turn on by itself", help: "Sunset to sunrise: today's times for your weather location. You can still turn it on or off by hand (SUPER ALT N, Controls); the schedule takes over again at the next change", type: "seg",
                  opts: [["off", "Never"], ["sun", "Sunset to sunrise"], ["hours", "Set hours"]] },
                { key: "nightOnAt", label: "Turn on at", type: "range", min: 0, max: 1425, step: 15, unit: "clock",
                  visibleIf: v => v.nightSchedule === "hours" },
                { key: "nightOffAt", label: "Turn off at", type: "range", min: 0, max: 1425, step: 15, unit: "clock",
                  visibleIf: v => v.nightSchedule === "hours" },
                { label: "Color temperature", help: "Controls → Night light (the arrow on its tile)", type: "info", value: "SUPER A" } ] } ] },
        { id: "keyboard", icon: "", label: "Keyboard", lead: "Shortcuts (read-only; edit them in UserConfigs/user_keybinds.lua).", groups: [
            { title: "Panel", rows: [
                { label: "Notifications", type: "keys", value: ["SUPER", "N"] },
                { label: "Quick settings (Controls)", type: "keys", value: ["SUPER", "A"] },
                { label: "Settings", type: "keys", value: ["SUPER", "I"] },
                { label: "A tab of the panel", type: "keys", value: ["SUPER", "SHIFT", "letter"] },
                { label: "Next / previous tab", type: "keys", value: ["CTRL", "TAB"] },
                { label: "Jump to a tab", type: "keys", value: ["CTRL", "1…7"] },
                { label: "Back / close", type: "keys", value: ["ESC"] } ] },
            { title: "Like in Windows", rows: [
                { label: "Start menu", type: "keys", value: ["SUPER"] },
                { label: "Run a command", type: "keys", value: ["SUPER", "R"] },
                { label: "System menu", type: "keys", value: ["SUPER", "X"] },
                { label: "Lock the screen", type: "keys", value: ["SUPER", "L"] },
                { label: "Clipboard history", type: "keys", value: ["SUPER", "V"] },
                { label: "Monitors", type: "keys", value: ["SUPER", "P"] },
                { label: "Files", type: "keys", value: ["SUPER", "E"] },
                { label: "Screenshot of an area", type: "keys", value: ["SUPER", "SHIFT", "S"] },
                { label: "Screenshot of the screen", type: "keys", value: ["SUPER", "PRTSC"] },
                { label: "Screenshot of the window", type: "keys", value: ["ALT", "PRTSC"] },
                { label: "Record the screen", type: "keys", value: ["SUPER", "ALT", "R"] },
                { label: "System monitor", type: "keys", value: ["CTRL", "SHIFT", "ESC"] },
                { label: "Close the window", type: "keys", value: ["ALT", "F4"] },
                { label: "Next window", type: "keys", value: ["ALT", "TAB"] },
                { label: "Previous window", type: "keys", value: ["ALT", "SHIFT", "TAB"] },
                { label: "Power menu", type: "keys", value: ["CTRL", "ALT", "DEL"] },
                { label: "Power menu, with one hand", type: "keys", value: ["CTRL", "ALT", "P"] } ] },
            { title: "Desktop", rows: [
                { label: "Night light", type: "keys", value: ["SUPER", "ALT", "N"] },
                { label: "Do Not Disturb", type: "keys", value: ["SUPER", "SHIFT", "N"] },
                { label: "Next window layout", type: "keys", value: ["SUPER", "ALT", "L"] },
                { label: "The layout's own move (split, big side, column width…)", type: "keys", value: ["SUPER", "CTRL", "L"] },
                { label: "Themes: terminals, prompt, menus", type: "keys", value: ["SUPER", "ALT", "T"] },
                { label: "Choose a wallpaper", type: "keys", value: ["SUPER", "W"] },
                { label: "Game mode", type: "keys", value: ["SUPER", "ALT", "G"] },
                { label: "Modes (work, study, pomodoro…)", type: "keys", value: ["SUPER", "ALT", "M"] },
                { label: "Mute the focused window", type: "keys", value: ["SUPER", "ALT", "V"] },
                { label: "SSH connections", type: "keys", value: ["SUPER", "C"] } ] },
            { title: "Help", rows: [
                { label: "All shortcuts, by modifier", type: "keys", value: ["SUPER", "H"] },
                { label: "Search a shortcut", type: "keys", value: ["SUPER", "SHIFT", "H"] } ] } ] },
        { id: "demos", icon: "\uf0c3", label: "Demos", lead: "Test notifications, to see how each kind looks and where it appears, or to record a video of the panel. They're marked as tests: no quick reply, and a click opens nothing.", groups: [
            { title: "People in them", rows: [
                { key: "demoPersonX", label: "Persona X", help: "Who sends the message and the mail, and who calls", type: "text", placeholder: "Persona X" },
                { key: "demoPersonY", label: "Persona Y", help: "The group chat and the meeting reminder", type: "text", placeholder: "Persona Y" } ] },
            { title: "Notifications", rows: [
                { label: "Try them", help: "One kind, all at once, or the demo: every kind one after another, paced for a video after a 3 s countdown. From a terminal: scripts/wm/NotifDemo.sh (-k kinds, -x / -y names)", type: "notiftests" } ] } ] },
        { id: "about", icon: "", label: "About", lead: "This computer and this setup.", groups: [
            { title: "Device", rows: [
                { label: "Model", type: "info", infoKey: "model" },
                { label: "Processor", type: "info", infoKey: "cpu" },
                { label: "Graphics", type: "info", infoKey: "gpu" },
                { label: "Memory", type: "info", infoKey: "memory" } ] },
            { title: "Software", rows: [
                { label: "System", type: "info", infoKey: "os" },
                { label: "Kernel", type: "info", infoKey: "kernel", mono: true },
                { label: "Hyprland · Quickshell", type: "info", infoKey: "versions", mono: true },
                { label: "Dotfiles", type: "info", infoKey: "dotfiles", mono: true } ] } ] }
    ]

    // ---------------- Storage ----------------
    readonly property string dir: Quickshell.env("HOME") + "/.config/lagos"

    Timer {
        id: save
        interval: 300
        onTriggered: {
            Quickshell.execDetached(["mkdir", "-p", root.dir]);
            file.setText(JSON.stringify(root.v, null, 2));
        }
    }
    function load(o) {
        // Unknown keys are dropped, missing ones take the default
        const out = Object.assign({}, defaults);
        for (const k in defaults) if (o && o[k] !== undefined) out[k] = o[k];
        v = out;
        loaded = true;
    }
    // The settings file, or on first run the old panel-theme.json (mode/inverted)
    property string fileState: "pending"       // pending | ok | missing
    property string legacyState: "pending"
    property var legacyValues: ({})
    function settle() {
        if (loaded || fileState === "pending") return;
        if (fileState === "missing" && legacyState !== "pending") { load(legacyValues); save.restart(); }
    }
    FileView {
        id: file
        path: root.dir + "/panel-settings.json"
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (root.loaded) return;
            root.fileState = "ok";
            try { root.load(JSON.parse(text())); } catch (e) { root.load({}); }
        }
        onLoadFailed: { root.fileState = "missing"; root.settle(); }
    }
    FileView {
        path: root.dir + "/panel-theme.json"
        printErrors: false
        onLoaded: {
            try { const t = JSON.parse(text()); root.legacyValues = { mode: t.mode, inverted: !!t.inverted }; } catch (e) {}
            root.legacyState = "ok";
            root.settle();
        }
        onLoadFailed: { root.legacyState = "missing"; root.settle(); }
    }
}
