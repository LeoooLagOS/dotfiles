# lagOS-station dotfiles

This repo is public. Personal data never goes in the tree: it lives in `~/.config/lagos/`,
`~/.local/state/quickshell-panel/` and `~/.cache/quickshell-panel/`. Examples use made-up names.

## lagOS Panel

The Quickshell panel is in `config/quickshell/panel/`. Read these before changing it:

- `config/quickshell/panel/README.md`: what it is and how to run it
- `config/quickshell/panel/docs/REFERENCE.md`: how every feature works; update it with the change
- `config/quickshell/panel/CONTRIBUTING.md`: the rules a change must keep, and the commit format

`config/hypr/scripts` and `config/hypr/UserScripts` are links to `scripts/wm/`, and the user units in `~/.config/systemd/user/` are links to `config/systemd/user/`: edit the files there.

## Colors

One wallpaper colors the desktop. The full analysis (stages, who reads what, the slot → role
table, what doesn't follow the wallpaper yet, open questions) is in the author's notes vault:

`~/Documents/my-cs-notes/30_Projects/lagOS_Panel/Color_System.md`

Read it before any work on colors, themes, wallust or apps that follow the wallpaper, and
update its "In progress" and "Open questions" sections when something changes.

The flow, in short:

1. `scripts/wm/WallustSwww.sh` runs wallust on the wallpaper (config and templates in
   `config/hypr/wallust/`). It stops early when `~/.config/lagos/wallust` says `off`.
2. wallust replaces `{{placeholders}}` in each template and writes the target named in
   `wallust.toml`. Placeholders render with the `#` already in them.
3. The panel reads `~/.config/waybar/wallust/colors-waybar.css` and computes its own palette
   (`common/Theme.qml`, `common/ColorPalette.qml`). It also writes the colors for Rofi,
   Obsidian, the browsers and GTK apps (`services/*Theme.qml`).
4. Apps that follow the colors go through `~/.config/lagos/app-colors/staging/`:
   `config/systemd/user/lagos-app-colors.path` starts `scripts/wm/AppColors.sh sync`, which copies a staged file
   into its app only while that app's switch is on, and only when it changed.
5. Light / dark is separate: `scripts/wm/SystemMode.sh`. It never reruns wallust.

To add an app that follows the colors: a template in `config/hypr/wallust/templates/`, its
target in `wallust.toml` (and `wallust-v4.toml`) under `staging/`, the app in `AppColors.sh`
(`apps`, `staged`, `targets`, `off_text`, the final `case`), a `PathChanged` line in
`lagos-app-colors.path`, and a switch in the panel (`appColorKeys` in
`services/SystemSettings.qml`, a row in Settings).
