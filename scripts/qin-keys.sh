#!/system/bin/sh
# qin-keys.sh — a digit held down on Android's home screen does something at once: 1 the torch, 2 the remote, 3 the router.
# Magisk runs it from /data/adb/service.d. It sleeps in a read of the keypad, so it costs nothing while no key is pressed.
# Other keys or actions: a file /data/adb/qin-start/keys with lines "digit action". An action is torch, a command of ours
# in Termux (qin-remote, qin-router, qin-usb, qt, games) or the package name of an app. "digit -" switches a digit off.
SYS=${QIN_SYS:-/system/bin}; INPUT=${QIN_INPUT:-/sys/class/input}; TORCH=${QIN_TORCH:-/sys/class/leds/torch/brightness}
CONF=${QIN_KEYS:-/data/adb/qin-start/keys}; T=${QIN_TERMUX:-/data/data/com.termux}; HOLD=${QIN_HOLD:-0.7}

action() {
  a=$(sed -n "s/^ *$1  *\([^ ]*\).*/\1/p" "$CONF" 2>/dev/null | tail -n 1)
  [ -n "$a" ] || case $1 in 1) a=torch;; 2) a=qin-remote;; 3) a=qin-router;; esac
  [ "$a" = - ] || printf '%s' "$a"
}
front() { "$SYS/dumpsys" window 2>/dev/null | sed -n 's/.*mCurrentFocus=.* \([^ /}]*\)[/}].*/\1/p' | tail -n 1; }
at_home() { [ "$(front)" = com.android.launcher3 ]; }

torch() { if [ "$(cat "$TORCH")" = 0 ]; then echo 255 > "$TORCH"; else echo 0 > "$TORCH"; fi; }

# The language of the start screen: chosen in ~/.bashrc, or the phone's. A window opened from here does not read that file.
lang() {
  l=$(sed -n "s/^ *export QT_LANG=[\"']\{0,1\}\([a-z]*\).*/\1/p" "$T/files/home/.bashrc" 2>/dev/null | tail -n 1)
  [ -n "$l" ] || case $("$SYS/getprop" persist.sys.locale) in ru*) l=ru;; esac
  printf '%s' "$l"
}

# A command of ours gets a window of its own in Termux, the way Termux's own "run command" does it. That service is closed
# to other apps, root may call it: nothing is opened for them. A screen of ours that is open already ends and opens again,
# or another window of Termux would come up; what it switched on stays on. The menu of games is not cut off while it is
# open: Termux comes forward with the window it showed last.
# Termux may not come forward by itself over another app: it only makes the window (2) and is called forward after that.
open() {
  c=$T/files/usr/bin/$1
  case $1 in
    # Not by monkey: it would switch the turning of the screen on. An app with two icons has no answer of its own to the
    # first question: Android names its window of choice, so the list is asked too and only this app's names count.
    *.*) n=$(for q in resolve-activity query-activities; do
        "$SYS/cmd" package $q --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$1"
      done | sed -n "s|^ *\($1/[^ ]*\).*|\1|p" | head -n 1)
      [ -z "$n" ] || "$SYS/am" start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n "$n"; return;;
    games) if "$SYS/pgrep" -f "bash $c\$"; then "$SYS/am" start -n com.termux/.app.TermuxActivity; return; fi;;
    *) "$SYS/pkill" -f "bash $c\$" && sleep 0.5;;
  esac
  [ -x "$c" ] || return 0
  "$SYS/am" startservice -n com.termux/.app.TermuxService -a com.termux.service_execute \
    -d "com.termux.file:$T/files/usr/bin/env" --esa com.termux.execute.arguments "QT_LANG=$(lang),$c" \
    --es com.termux.execute.session_action 2; sleep 0.5
  "$SYS/am" start -n com.termux/.app.TermuxActivity
}

# The home screen opens the dialer when a digit is let go, and nothing stops it: wait for it and leave it.
let_go() {
  while read -r _ k v; do [ "$k $v" != "$1 UP" ] || break; done
  # Between two windows nothing is in front: that is not the dialer yet.
  i=0; while [ $i -lt 15 ]; do case $(front) in ''|com.android.launcher3) ;; *) break;; esac; sleep 0.1; i=$((i+1)); done
}

keys() {
  while read -r _ k v; do
    case "$k $v" in KEY_[0-9]' DOWN') ;; *) continue;; esac
    a=$(action "${k#KEY_}"); [ -n "$a" ] && at_home || continue
    held=''
    while :; do
      # shellcheck disable=SC3045  # both shells of the phone have it: mksh, and Magisk's busybox at boot
      if read -r -t "$HOLD" _ k2 v2; then case "$k2 $v2" in "$k UP") break;; esac; else held=1; break; fi
    done
    # Something else may have come up meanwhile, a call for one.
    [ -n "$held" ] && at_home || continue
    "$SYS/cmd" vibrator_manager synced -d qin-keys oneshot 40 >/dev/null 2>&1 </dev/null
    [ "$a" != torch ] || torch
    let_go "$k"
    if [ "$a" = torch ]; then "$SYS/input" keyevent 3 </dev/null; else open "$a" >/dev/null 2>&1 </dev/null; fi
  done
}

[ "$1" != action ] || { action "$2"; exit; }
[ -z "$QIN_ONCE" ] || { keys; exit; }
until [ "$("$SYS/getprop" sys.boot_completed)" = 1 ]; do sleep 5; done
while :; do
  n=$(grep -l mtk-kpd "$INPUT"/event*/device/name | head -n 1); n=${n%/device/name}
  [ -z "$n" ] || "$SYS/getevent" -ql "/dev/input/${n##*/}" | keys
  sleep 10
done
