#!/usr/bin/env bash
# Folders in the wallpaper's accent (lagOS).
#
# An icon is a picture, not CSS: the theme's folders carry their blue inside each file, so the
# colors GTK apps get (AppColors.sh, app "gtk") can't reach them. This writes recolored copies
# where the icon theme is searched first, and leaves the theme itself untouched.
#   FolderColors.sh '#rrggbb' ['#rrggbb']   the folders in that color; the second color is for
#                                           the symbols inside them (Music's note, Downloads'
#                                           arrow…). Left out, it's white or a dark ink,
#                                           whichever contrasts more with the folder
#   FolderColors.sh off                     remove the copies: the theme's own folders again
#
# For the Flat-Remix-Blue themes (Dark and Light). Their place icons use two blues: #367bf0
# (the front) and #2b62c0 (the back). Each icon that has them, except the theme's fixed color
# variants (folder-red-…), is copied to ~/.local/share/icons/<theme>/places/scalable with the
# accent as the front, a darker shade of it as the back, and the white symbol in the symbol
# color (not in the "open" icons, where the white is a sheet of paper). GTK looks there before
# ~/.icons and /usr/share/icons. My own folder icons (~/.local/share/icons/hicolor/scalable/places/folder-*.svg,
# drawn on the same base) are copied the same way.
#
# Only a real change is written (the colors in use are kept in a stamp file), and a line is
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
  *) echo "usage: $0 '#rrggbb' ['#rrggbb'] | off" >&2; exit 2 ;;
esac
symbol=${2:-}
case "$symbol" in
  ""|\#[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]) symbol=${symbol,,} ;;
  *) echo "usage: $0 '#rrggbb' ['#rrggbb'] | off" >&2; exit 2 ;;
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

# WCAG contrast ratio of two "#rrggbb" colors, times 100 (450 = 4.5:1)
contrast() {
  awk -v a="${1#\#}" -v b="${2#\#}" '
    function lin(v) { v /= 255; return v <= 0.03928 ? v / 12.92 : ((v + 0.055) / 1.055) ^ 2.4 }
    function hex(s, i) { return strtonum("0x" substr(s, i, 2)) }
    function lum(s) { return 0.2126 * lin(hex(s, 1)) + 0.7152 * lin(hex(s, 3)) + 0.0722 * lin(hex(s, 5)) }
    BEGIN { x = lum(a); y = lum(b); if (x < y) { t = x; x = y; y = t }; printf "%d", (x + 0.05) / (y + 0.05) * 100 }'
}

if [ "$want" != off ]; then
  new_front=${want#\#}
  new_back=$(scaled "$new_front" 72)
  # The symbol inside: the one given, else white or a dark ink, whichever reads better on the folder
  if [ -z "$symbol" ]; then
    [ "$(contrast "$want" '#ffffff')" -ge "$(contrast "$want" '#141414')" ] && symbol='#ffffff' || symbol='#141414'
  fi
  want="$want $symbol"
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
      # In the "open" icons the white is a sheet of paper, not a symbol: it stays white
      if grep -qi '#ffc62f' "$f"; then sym_rule=""; else sym_rule="s/(fill|stroke)=\"#fff(fff)?\"/\\1=\"$symbol\"/Ig;"; fi
      sed -E "$sym_rule s/#$front/#$new_front/Ig; s/#$back/#$new_back/Ig" "$f" > "$out/$name"
    done
    echo "$want" > "$stamp"
  fi
  touch "$data/$theme"   # GTK rescans a theme when its top folder's time changes
  changed=1
done

if [ "$changed" = 1 ]; then
  [ "$want" = off ] && echo "folders: the theme's own colors" || echo "folders: $new_front, symbols $symbol"
fi
exit 0
