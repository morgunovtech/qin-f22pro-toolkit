#!/system/bin/sh
# qin-screen.sh — keeps the screen of the Qin upright for a text menu. Runs ON THE PHONE as root;
# the start screen and the games menu both use it. Installed to /data/adb/qin-start by qin-host.sh.
#
#   upright | as-was   keep the screen upright for the menu | the owner's setting again
#   no-keyboard        put the on-screen keyboard away
STATE=${QIN_STATE:-/data/adb/qin-start/state}
SYS=${QIN_SYS:-/system/bin}   # am and settings: Termux has others under the same names

# A record that is not a setting (1.5.0 could leave an empty one) gives nothing back, and must not pass for one.
drop_junk() { [ ! -e "$STATE/rotation" ] || grep -q '^[01] ' "$STATE/rotation" || rm -f "$STATE/rotation"; }

# On its side Termux loses the focus: arrows do not reach the menu. The setting found first is kept in a file, so
# it comes back even when the menu was killed.
upright() {
  mkdir -p "$STATE/open" || return 1
  [ -z "${QIN_OWNER:-}" ] || : > "$STATE/open/$QIN_OWNER"
  drop_junk
  if [ ! -s "$STATE/rotation" ]; then
    r="$("$SYS/settings" get system accelerometer_rotation) $("$SYS/settings" get system user_rotation)"
    # Not a setting but a complaint: without something to go back to, nothing is changed.
    case $r in [01]' '*) echo "$r" > "$STATE/rotation" || return 1;; *) return 1;; esac
  fi
  "$SYS/settings" put system user_rotation 0; "$SYS/settings" put system accelerometer_rotation 0
  no_keyboard
}
# A digit key brings the on-screen keyboard up over half of the terminal, and the T9 keyboard keeps BACK for itself.
# Opening Termux again puts it away (hide-soft-keyboard-on-startup, set by qin-host.sh).
no_keyboard() {
  "$SYS/dumpsys" input_method 2>/dev/null | grep mInputShown=true >/dev/null && "$SYS/am" start -n com.termux/.app.TermuxActivity >/dev/null 2>&1
  return 0
}
# Two Termux sessions may be open: only the last one to go gives the rotation back. QIN_OWNER is the root shell of a
# session (qin-root.sh); a number left by a killed one, or taken by another program since, does not count.
as_was() {
  [ -z "${QIN_OWNER:-}" ] || rm -f "$STATE/open/$QIN_OWNER"
  for p in "$STATE"/open/*; do
    grep -q as-was "/proc/${p##*/}/cmdline" 2>/dev/null && return 0
    rm -f "$p"
  done
  drop_junk
  [ -s "$STATE/rotation" ] || return 0
  read -r a u < "$STATE/rotation"
  case $u in [0-3]) "$SYS/settings" put system user_rotation "$u";; esac
  "$SYS/settings" put system accelerometer_rotation "$a"
  # The record goes only when both settings are really back.
  [ "$("$SYS/settings" get system accelerometer_rotation)" = "$a" ] || return 1
  case $u in [0-3]) [ "$("$SYS/settings" get system user_rotation)" = "$u" ] || return 1;; esac
  rm -f "$STATE/rotation"
}

case ${1:-} in
  upright) upright;;
  as-was) as_was;;
  no-keyboard) no_keyboard;;
  *) echo "upright | as-was | no-keyboard" >&2; exit 1;;
esac
