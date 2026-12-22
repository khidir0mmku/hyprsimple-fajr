echo "Guard theme-active.lua loading with pcall so a broken user theme cannot crash Hyprland"

# ~/.config/hypr/hyprland.lua loaded theme-active.lua with a bare dofile call.
# A syntax or runtime error in a user theme would abort config parsing and
# crash or break the Hyprland session. It now wraps dofile in pcall, applies
# returned color tables safely, and reports errors via notify-send on start.
#
# hyprland.lua is yours, so it is only replaced when it is still byte-identical
# to a version hyprsimple shipped. An edited one is left alone and reported.

user="$HOME/.config/hypr/hyprland.lua"
shipped="$HYPRSIMPLE_PATH/.config/hypr/hyprland.lua"

[[ -f $user && -f $shipped ]] || exit 0

if cmp -s "$user" "$shipped"; then
  exit 0
fi

# Every version of this file the project shipped before the current one.
SHIPPED_SUMS=(
  d1a42a6ea9f322845eb6fcb07b411971
  0c1d78c21b6dc7bf6d1c73a3403fd3dd
  75f67c42753b28e5a9189b8a65009e27
  af26427696efda1879c6fba8a355cb50
)

sum=$(md5sum "$user" | cut -d' ' -f1)

for known in "${SHIPPED_SUMS[@]}"; do
  if [[ $sum == "$known" ]]; then
    cp -f "$user" "$user.bak"
    cp -f "$shipped" "$user"
    echo "  Updated $user (previous version kept at $user.bak)"
    echo "  A broken theme-active.lua now reports itself instead of crashing"
    echo "  Hyprland."
    exit 0
  fi
done

echo "  $user has your own edits, so it was left alone."
echo "  It still loads theme-active.lua without pcall, so a corrupted user theme"
echo "  can abort config loading."
echo "  To take hyprsimple's version and lose your edits:"
echo "    hyprsimple-refresh-config.sh hypr/hyprland.lua"
