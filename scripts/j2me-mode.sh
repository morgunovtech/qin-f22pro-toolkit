#!/system/bin/sh
# j2me-mode.sh — the phone as a games console, only while the games menu or a game is on the screen.
# Runs ON THE PHONE as root, from /data/adb/service.d; `scripts/games.sh install` puts it there.
#
#   watch PID   follow the games menu (its process), unless somebody does, until it ends: the list, the game, or something else is on the screen
#   off PID     that menu is closing: everything as before, at once
#   off         the same, whatever menu is open (uninstalling)
#   (nothing)   Magisk starts it like this after a reboot: gives back what a phone that went down could not
#
# In the list and in the game: no notification pops up over it, no "app has stopped" window, no automatic
# brightness. Calls still ring and open.
# In the list: a keyboard that sends digits as digits, and does not come up. In a game T9 is back: names are typed there.
# In the game: the screen stays on for half an hour without a key.
# "Do not disturb" is used only when it lets every caller and the alarms through: a game must not cost a call.
SYS=${J2ME_SYS:-/system/bin}
PROC=${J2ME_PROC:-/proc}
STATE=${J2ME_MODE_STATE:-/data/adb/j2me-mode}   # was: settings found before; watcher: who follows which menu
SCREEN=${QIN_SCREEN:-/data/adb/qin-start/qin-screen.sh}
TRIES=${J2ME_MODE_TRIES:-100}   # for the lock, a tenth of a second each
P=ru.playsoftware.j2meloader
T9=io.github.sspanak.tt9/.ime.TraditionalT9
PLAIN=com.duoqin.pinyin/.PinyinIME   # the phone's own keyboard
LONG=1800000

get() { "$SYS/settings" get "$1" "$2" 2>/dev/null </dev/null; }
put() {
  case $1/$2/$3 in
    secure/default_input_method/*) "$SYS/ime" set "$3";;
    global/zen_mode/0) "$SYS/cmd" notification set_dnd off;;
    global/zen_mode/*) "$SYS/cmd" notification set_dnd priority;;
    */null) "$SYS/settings" delete "$1" "$2";;
    *) "$SYS/settings" put "$1" "$2" "$3";;
  esac >/dev/null 2>&1 </dev/null
}

# want SPACE KEY VALUE — sets it; what was there goes into the record first, once, with the value set here.
want() {
  grep -q "^$1 $2 " "$STATE/was" 2>/dev/null && return
  v=$(get "$1" "$2")
  # An empty answer or a complaint is not a setting: nothing to go back to, nothing is changed.
  case $v in ''|*' '*|"$3") return;; esac
  echo "$1 $2 $v $3" >> "$STATE/was" && put "$1" "$2" "$3"
}

# back [KEY] — gives back one setting, or all. Something else there by now is the owner's own choice, and stays.
# The record goes only when the setting is really back.
back() {
  [ -f "$STATE/was" ] || return 0
  : > "$STATE/left"
  while read -r s k v ours <&3; do
    [ -z "${1:-}" ] || [ "$1" = "$k" ] || { echo "$s $k $v $ours" >> "$STATE/left"; continue; }
    is=$(get "$s" "$k")
    # No answer is not the owner's choice: the record waits for the next time.
    case $is in ''|*' '*) ;; "$ours") put "$s" "$k" "$v"; is=$(get "$s" "$k");; *) continue;; esac
    [ "$is" = "$v" ] || echo "$s $k $v $ours" >> "$STATE/left"
  done 3< "$STATE/was"
  if [ -s "$STATE/left" ]; then mv "$STATE/left" "$STATE/was"; else rm -f "$STATE/left" "$STATE/was"; fi
}

quiet() {
  want global heads_up_notifications_enabled 0
  want global hide_error_dialogs 1
  want system screen_brightness_mode 0   # stays as bright as it is now, and does not jump
  [ "$(get global zen_mode)" = 0 ] && "$SYS/dumpsys" notification 2>/dev/null </dev/null | grep -q 'mConfig=allow(alarms=true,media=true,.*calls=true,callsFrom=anyone,' && want global zen_mode 1
}
in_list() {
  [ -z "$turned" ] || { turned=''; screen upright; }
  quiet; back screen_off_timeout
  [ "$(get secure default_input_method)" = $T9 ] && "$SYS/ime" list -s </dev/null 2>/dev/null | grep -qxF $PLAIN && want secure default_input_method $PLAIN
}
in_game() {
  quiet; back default_input_method
  # A longer time, or "never", is the owner's.
  v=$(get system screen_off_timeout); case $v in ''|*[!0-9]*) ;; *) [ "$v" -ge $LONG ] || want system screen_off_timeout $LONG;; esac
}
# The menu's root shell has passed its QIN_OWNER on: the turning of the screen is given back in the menu's name.
elsewhere() { back; turned=1; screen as-was; }
screen() { [ ! -f "$SCREEN" ] || sh "$SCREEN" "$1" </dev/null >/dev/null 2>&1; }

# locked WORK... — one at a time: a watcher in the middle of its changes and a menu that gives everything back would undo
# each other. The lock goes with the program that holds it, also when that one is killed. Somebody who works for longer
# than ten seconds is not disturbed: the WORK is not done then, `held` is empty.
# Not the name "lock": up to 3.0.0 that was a folder, and one may have stayed.
# Android's sh keeps its own 9 from the commands it runs, so flock gets a copy; the lock is the same.
locked() {
  held=''; i=0; exec 9> "$STATE/busy"
  until "$SYS/flock" -n 8 8>&9 2>/dev/null; do
    i=$((i+1)); [ $i -lt "$TRIES" ] || { exec 9>&-; echo "busy: another menu is changing the settings" >&2; return 1; }
    sleep 0.1
  done
  held=1; "$@"; rc=$?; exec 9>&-; return $rc
}
# step MENU WORK — for a watcher: only while it is still the one that follows that menu.
step() { ! mine "$1" || "$2"; }

# shown PID — its window is on the screen: Android gives such a process the score 0.
shown() { a=''; { read -r a < "$PROC/$1/oom_score_adj"; } 2>/dev/null; [ "$a" = 0 ]; }
# find VAR NAME — the process into VAR; the one found before, as long as it is alive.
find() { eval "p=\$$1"; if [ -z "$p" ] || [ ! -e "$PROC/$p" ]; then p=$("$SYS/pidof" "$2"); eval "$1=\${p%% *}"; fi; }
# mine PID — this watcher is still the one that follows that menu.
mine() { w=''; { read -r w < "$STATE/watcher"; } 2>/dev/null; [ "$w" = "$$ $1" ]; }

follow() {
  now=''; game=''; term=''; away=0; turned=''
  # Once a second, so nothing here starts a program while all is as it was: `pidof` looks through all processes.
  while [ -e "$PROC/$1" ] && mine "$1"; do
    if [ -n "$game" ] && shown "$game"; then next=in_game; away=0
    elif [ -n "$term" ] && shown "$term"; then next=in_list; away=0
    elif [ $away -gt 3 ] && [ $((away % 10)) != 0 ]; then away=$((away+1))   # something else, maybe for hours
    elif find game $P:midlet; [ -n "$game" ] && shown "$game"; then next=in_game; away=0
    elif find term com.termux; [ -n "$term" ] && shown "$term"; then next=in_list; away=0
    # Between the list and the game nobody is on the screen for a moment.
    else away=$((away+1)); [ $away -lt 3 ] || next=elsewhere; fi
    # Not done because somebody else was at it: once more in a second. A setting the phone refused waits for the next menu.
    [ "${next:-}" = "$now" ] || { locked step "$1" "$next"; [ -z "$held" ] || now=$next; }
    sleep 1
  done
  # Another watcher, or `off`, may have taken over; then the settings are its business.
  while mine "$1"; do locked step "$1" gone; [ -z "$held" ] || break; done
}
gone() { rm -f "$STATE/watcher"; back; }
# These three run under the lock: who follows which menu is read and changed in one piece with the settings.
# A menu that has closed while its watcher waited gets none: it would push out the one of a menu that is open.
take() { [ -e "$PROC/$1" ] || return 1; ! alive || [ "$m" != "$1" ] || return 1; echo "$$ $1" > "$STATE/watcher"; }
# Nobody follows a menu, but a setting is still on record: whichever menu closes gives it back.
let_go() {
  if [ -n "$1" ] && alive && [ "$m" != "$1" ]; then return 0; fi
  gone; [ ! -e "$STATE/was" ]
}
after_boot() { alive || gone; }
# alive — somebody follows a menu; its number is in m.
alive() { w=''; m=''; { read -r w m < "$STATE/watcher"; } 2>/dev/null; [ -n "$w" ] && grep -q j2me-mode "$PROC/$w/cmdline" 2>/dev/null; }

mkdir -p "$STATE" || exit 1
case ${1:-} in
  '')
    until [ "$("$SYS/getprop" sys.boot_completed)" = 1 ]; do sleep 2; done
    # A watcher that is alive was started after the boot, by a menu that is open.
    locked after_boot;;
  watch) case ${2:-} in ''|*[!0-9]*) exit 1;; esac
    # The menu asks before every list and game: another menu may have taken the watcher over, and closed.
    ! alive || [ "$m" != "$2" ] || exit 0
    # Off the menu's root shell: it has to outlive a menu that is killed.
    setsid sh "$0" follow "$2" </dev/null >/dev/null 2>&1 &;;
  # As long as the menu is open, somebody who is slow only delays its watcher.
  follow) until locked take "$2"; do [ -z "$held" ] && [ -e "$PROC/$2" ] || exit 0; done; follow "$2";;
  off) locked let_go "${2:-}";;
  *) echo "watch PID | off [PID]" >&2; exit 1;;
esac
