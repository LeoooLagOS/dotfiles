#!/usr/bin/env bash
# Folders in the wallpaper's accent (lagOS).
#
# An icon is a picture, not CSS: the theme's folders carry their blue inside each file, so the
# colors GTK apps get (AppColors.sh, app "gtk") can't reach them. This writes recolored copies
# where the icon theme is searched first, and leaves the theme itself untouched.
#   FolderColors.sh '#rrggbb'   the folders in that accent
#   FolderColors.sh off         remove the copies: the theme's own folders again
#
# For the Flat-Remix-Blue themes (Dark and Light). Their place icons use two blues: #367bf0
# (the front) and #2b62c0 (the back). Each icon that has them, except the theme's fixed color
# variants (folder-red-…), is copied to ~/.local/share/icons/<theme>/places/scalable with the
# accent as the front and a darker shade of it as the back. GTK looks there before ~/.icons and
# /usr/share/icons. My own folder icons (~/.local/share/icons/hicolor/scalable/places/folder-*.svg,
# drawn on the same base) are copied the same way.
#
# Only a real change is written (the accent in use is kept in a stamp file), and a line is
# printed only then. Called by AppColors.sh; a file manager shows the new folders when it starts.
set -u
data=${XDG_DATA_HOME:-$HOME/.local/share}/icons
themes=(Flat-Remix-Blue-Dark Flat-Remix-Blue-Light)
front=367bf0
back=2b62c0
variants='black|blue|brown|cyan|green|grey|magenta|orange|red|teal|violet|yellow'

case "${1:-}" in
  off) want=off ;;
  \#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) want=${1,,} ;;
  *) echo "usage: $0 '#rrggbb' | off" >&2; exit 2 ;;
esac

# The theme's own place icons (never our copies)
source_dir() {
  local d
  for d in "$HOME/.icons/$1" "/usr/share/icons/$1"; do
    [ -d "$d/places/scalable" ] && { echo "$d/places/scalable"; return; }
  done
}

# "rrggbb" with each channel at PERCENT of its value
scaled() {
  local h=${1#\#} p=$2
  printf '%02x%02x%02x' $((16#${h:0:2} * p / 100)) $((16#${h:2:2} * p / 100)) $((16#${h:4:2} * p / 100))
}

if [ "$want" != off ]; then
  # The symbols inside the folders are white: a very light accent is darkened until they read
  h=${want#\#}
  bright=$(((16#${h:0:2} * 299 + 16#${h:2:2} * 587 + 16#${h:4:2} * 114) / 1000))
  new_front=$h
  [ "$bright" -gt 170 ] && new_front=$(scaled "$h" $((170 * 100 / bright)))
  new_back=$(scaled "$new_front" 72)
fi

changed=0
for theme in "${themes[@]}"; do
  src=$(source_dir "$theme")
  [ -n "$src" ] || continue
  out=$data/$theme/places/scalable
  stamp=$out/.lagos-accent
  [ "$(cat "$stamp" 2>/dev/null || echo off)" = "$want" ] && continue
  # A folder there that isn't ours (no stamp) is left alone
  if [ -d "$out" ] && [ ! -f "$stamp" ]; then
    echo "folders: $out exists and isn't mine: left as it is" >&2
    continue
  fi
  rm -rf "$out"
  if [ "$want" != off ]; then
    mkdir -p "$out"
    for f in "$src"/*.svg "$data"/hicolor/scalable/places/folder-*.svg; do
      [ -f "$f" ] || continue
      name=${f##*/}
      [[ $name =~ ^folder-($variants)[-_.] ]] && continue
      grep -qiE "#($front|$back)" "$f" || continue
      sed -E "s/#$front/#$new_front/Ig; s/#$back/#$new_back/Ig" "$f" > "$out/$name"
    done
    echo "$want" > "$stamp"
  fi
  touch "$data/$theme"   # GTK rescans a theme when its top folder's time changes
  changed=1
done

if [ "$changed" = 1 ]; then
  [ "$want" = off ] && echo "folders: the theme's own colors" || echo "folders: accent $want"
fi
exit 0
