#!/bin/bash
# qin.sh — check, back up and restore the Qin F22 Pro multitool setup from the Mac.
#   qin.sh check              read-only: is everything in place?
#   qin.sh backup             copy settings and game saves from the phone into ../backup/<date>/
#   qin.sh restore [--apply]  put back what is missing (dry-run unless --apply)
#   qin.sh restore-launcher [--apply]   home-screen layout from config/launcher_4_by_4.db
#   qin.sh games [--apply]    set up J2ME Loader for each game: size, full screen, speed (dry-run unless --apply)
#   qin.sh games --neo [--apply]       the same plus a picture filter; --classic takes it off
#   qin.sh menu install       the games menu on the phone itself: no computer needed (root, Termux)
#   qin.sh start install      the start screen: Termux opens after a reboot with games, tools or Android; start remove
#   qin.sh bench [seconds]    frames per second and processor load of the J2ME game on screen now
#   qin.sh saves install      put automatic copies of game saves on the phone (root); they go to Documents/j2me-saves
#   qin.sh saves [now]        list the copies, or make one now
#   qin.sh saves restore FILE [GAME]   put back every game in the copy, or one
# Never flashes, resets, uninstalls or changes security settings. No secrets are copied.
set -u
ICON=Игры  # the name under the menu's icon
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
APPLY=0; [ "${2:-}" = --apply ] && APPLY=1
MODE=""
if [ "${1:-}" = games ]; then
  for a in "${@:2}"; do case $a in --apply) APPLY=1;; --neo|--classic) MODE=${a#--};; *) echo "games: --neo, --classic, --apply; not '$a'"; exit 1;; esac; done
fi
J=/sdcard/Android/data/ru.playsoftware.j2meloader/files
TX='export PREFIX=/data/data/com.termux/files/usr HOME=/data/data/com.termux/files/home PATH=/data/data/com.termux/files/usr/bin:/system/bin'

ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  MISS  %s\n' "$*"; FAIL=$((FAIL+1)); }
run()  { if [ $APPLY = 1 ]; then echo "  run   $*"; eval "$@" || { printf '  FAIL  the command above\n'; FAIL=$((FAIL+1)); return 1; }; else echo "  would $*"; fi; }
is_owner() { case $1 in *[!0-9:]*|*:*:*|:*|*:) return 1;; *:*) return 0;; *) return 1;; esac; }
# got FILE WHAT — keep FILE if the copy wrote something; else drop the empty file and count it.
got()  { if [ -s "$1" ]; then ok "$2"; else rm -f "$1"; bad "$2 — not copied"; fi; }
FAIL=0

preflight() {
  command -v adb >/dev/null || { echo "adb not found (brew install android-platform-tools)"; exit 2; }
  n=$(adb devices | awk 'NR>1 && $2=="device"' | wc -l | tr -d ' ')
  [ "$n" = 1 ] || { echo "need exactly one authorised device, found $n (adb devices)"; exit 2; }
  m=$(adb shell getprop ro.product.model | tr -d '\r')
  [ "$m" = F22Pro ] || { echo "this is '$m', not the Qin F22Pro — stopping"; exit 2; }
}

PKGS="com.termux com.termux.widget com.vrem.wifianalyzer de.markusfisch.android.binaryeye net.gsantner.markor com.github.catfriend1.syncthingfork org.nslabs.ir_blaster ru.playsoftware.j2meloader de.kai_morich.simple_usb_terminal com.android.gpstest com.fr3ts0n.ecu.gui.androbd com.emanuelef.remote_capture de.seemoo.at_tracking_detection f.cking.software"
apk_for() { case $1 in
  com.termux) echo apk/termux-app_v0.118.3+github-debug_arm64-v8a.apk;;
  com.termux.widget) echo apk/termux-widget-app_v0.15.0+github.debug.apk;;
  com.vrem.wifianalyzer) echo apk/WiFiAnalyzer-3.3.1.apk;;
  de.markusfisch.android.binaryeye) echo apk/BinaryEye-1.77.4.apk;;
  net.gsantner.markor) echo apk/net.gsantner.markor-v164-2026.10.0-flavorDefault-release.apk;;
  com.github.catfriend1.syncthingfork) echo apk/com.github.catfriend1.syncthingfork_release_v2.2.0.2_arm64-v8a.apk;;
  de.kai_morich.simple_usb_terminal) echo apk/SimpleUsbTerminal-7710eb7-debug.apk;;
  com.android.gpstest) echo apk/GPSTest-googleRelease-v3.11.0.apk;;
  com.fr3ts0n.ecu.gui.androbd) echo apk/AndrOBD-fdroid-30002.apk;;
  com.emanuelef.remote_capture) echo apk/PCAPdroid_v2.0.5.apk;;
  de.seemoo.at_tracking_detection) echo apk/de.seemoo.at_tracking_detection_70.apk;;
  f.cking.software) echo apk/BLERadar-fdroid-1708536381.apk;;
  *) echo "";; esac; }

check() {
  echo "== apps"
  for p in $PKGS; do v=$(adb shell dumpsys package "$p" | grep -m1 versionName | sed 's/.*=//' | tr -d '\r'); [ -n "$v" ] && ok "$p $v" || bad "$p not installed"; done
  echo "== settings"
  d=$(adb shell settings get global private_dns_mode | tr -d '\r'); s=$(adb shell settings get global private_dns_specifier | tr -d '\r')
  [ "$d $s" = "hostname dns.adguard-dns.com" ] && ok "Private DNS $s" || bad "Private DNS is '$d $s' (want hostname dns.adguard-dns.com)"
  v=$(adb shell settings get global stay_on_while_plugged_in | tr -d '\r'); [ "$v" = 0 ] && ok "stay_on_while_plugged_in 0" || bad "stay_on_while_plugged_in=$v (want 0)"
  echo "== usb module"
  v=$(adb shell su -c "grep ^version= /data/adb/modules/morgunov_usbtools/module.prop" 2>/dev/null | tr -d '\r')
  [ "$v" = version=1.1 ] && ok "morgunov_usbtools $v" || bad "usb module: '$v'"
  echo "== j2me profiles"
  for t in QinQVGA Qin128x160 Qin176x220 Qin320x240; do adb shell "[ -f $J/templates/$t/config.json ]" && ok "$t" || bad "profile $t"; done
  echo "== termux qt"
  adb shell run-as com.termux /system/bin/sh -c "'[ -x /data/data/com.termux/files/usr/bin/qt ]'" && ok "qt installed" || bad "qt missing"
  echo "== games menu"
  adb shell run-as com.termux /system/bin/sh -c "'[ -x /data/data/com.termux/files/usr/bin/games ]'" && ok "games menu installed" || echo "  note  no games menu (qin.sh menu install)"
  adb shell run-as com.termux /system/bin/sh -c "'[ -x /data/data/com.termux/files/usr/bin/qin-start ]'" && ok "start screen installed" || echo "  note  no start screen (qin.sh start install)"
  echo "== home screen"
  n=$(adb shell su -c "'grep -c com.termux /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" 2>/dev/null | tr -d '\r')
  [ "${n:-0}" -ge 1 ] 2>/dev/null && ok "Termux on the home screen" || echo "  ?     home layout not readable (phone locked?)"
  echo "== result: $FAIL missing"
}

backup() {
  B="$ROOT/backup/$(date +%Y-%m-%d_%H%M)"; mkdir -p "$B"
  echo "== into $B"
  adb pull "$J/templates" "$B/j2me-templates" >/dev/null && ok "J2ME profiles" || bad "J2ME profiles — not copied"
  for d in data configs; do adb shell "[ -d $J/$d ]" || continue; adb pull "$J/$d" "$B/j2me-$d" >/dev/null && ok "J2ME $d (saves/per-game settings)" || bad "J2ME $d — not copied"; done
  if adb shell "[ -d $J/converted ]"; then adb shell "ls $J/converted" > "$B/j2me-games.txt"; got "$B/j2me-games.txt" "J2ME game list (games themselves: keep your .jar files)"; fi
  adb shell su -c "'cd /data/data/org.nslabs.ir_blaster && tar cf - app_flutter shared_prefs files/macros.json 2>/dev/null'" > "$B/irblaster.tar"
  got "$B/irblaster.tar" "IR Blaster remotes+macros (root)"
  adb shell su -c "'cat /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" > "$B/launcher_4_by_4.db"
  got "$B/launcher_4_by_4.db" "home-screen layout (root)"
  adb shell run-as com.termux cat /data/data/com.termux/files/usr/bin/qt > "$B/qt"; got "$B/qt" "qt"
  adb shell run-as com.termux cat /data/data/com.termux/files/home/.bashrc > "$B/termux.bashrc" 2>/dev/null
  [ -s "$B/termux.bashrc" ] || rm -f "$B/termux.bashrc"
  adb shell run-as com.termux cat /data/data/com.termux/files/home/.ssh/config > "$B/termux-ssh-config" 2>/dev/null
  [ -s "$B/termux-ssh-config" ] && ok "ssh config (no keys)" || rm -f "$B/termux-ssh-config"
  adb shell "[ -d $J/data ]" || echo "  note  no J2ME saves yet (no games installed)"
  (cd "$B" && find . -type f ! -name SHA256SUMS -exec shasum -a 256 {} + > SHA256SUMS) && ok "SHA256SUMS written" || bad "SHA256SUMS"
  echo "  not copied on purpose: Syncthing keys/config, Termux ~/.ssh keys, app accounts"
  echo "== result: $FAIL not copied"
}

restore() {
  [ $APPLY = 1 ] && echo "== restore (APPLY)" || echo "== restore (dry-run; add --apply)"
  for p in $PKGS; do
    adb shell pm path "$p" >/dev/null 2>&1 && { ok "$p present — left as is"; continue; }
    a=$(apk_for "$p")
    if [ -n "$a" ] && [ -f "$a" ]; then run adb install "'$a'"
    else echo "  manual $p — no APK here (IR Blaster/J2ME: install from their GitHub releases)"; fi
  done
  for t in QinQVGA Qin128x160 Qin176x220 Qin320x240; do
    adb shell "[ -f $J/templates/$t/config.json ]" && { ok "profile $t present"; continue; }
    # uid:gid for the new folder: of templates/, or of the app's files/ when templates/ is not there yet.
    # It goes into a root shell, so only digits are accepted.
    own=$(adb shell stat -c %u:%g $J/templates 2>/dev/null | tr -d '\r')
    is_owner "$own" || own=$(adb shell stat -c %u:%g $J 2>/dev/null | tr -d '\r')
    is_owner "$own" || { bad "profile $t — owner of $J unreadable ('$own'): open J2ME Loader once"; continue; }
    run "adb shell mkdir -p $J/templates/$t && adb push config/j2me-templates/$t/config.json $J/templates/$t/config.json >/dev/null && adb shell su -c \"'chown -R $own $J/templates/$t; chmod 2770 $J/templates/$t; chmod 660 $J/templates/$t/config.json'\""
  done
  if adb shell run-as com.termux /system/bin/sh -c "'[ -x /data/data/com.termux/files/usr/bin/qt ]'"; then ok "qt present"
  else run "adb push scripts/qt /data/local/tmp/qt >/dev/null && adb shell run-as com.termux /system/bin/sh -c \"'cp /data/local/tmp/qt /data/data/com.termux/files/usr/bin/qt && chmod 755 /data/data/com.termux/files/usr/bin/qt'\" && adb shell rm /data/local/tmp/qt"; fi
  d=$(adb shell settings get global private_dns_mode | tr -d '\r')
  [ "$d" = hostname ] && ok "Private DNS hostname" || run "adb shell settings put global private_dns_mode hostname && adb shell settings put global private_dns_specifier dns.adguard-dns.com"
  echo "  manual: IR remotes (IR Blaster → Настройки → Резервное копирование → Импорт), Syncthing pairing, app permissions on first use"
  [ $APPLY = 1 ] && echo "== result: $FAIL failed"
}

restore_launcher() {
  f=config/launcher_4_by_4.db; [ -s "$f" ] || { echo "no $f, or it is empty"; exit 1; }
  run "adb push $f /data/local/tmp/l.db >/dev/null && adb shell su -c \"'am force-stop com.android.launcher3; D=/data/data/com.android.launcher3/databases; O=\\\$(stat -c %u:%g \\\$D); cp /data/local/tmp/l.db \\\$D/launcher_4_by_4.db; rm -f \\\$D/launcher_4_by_4.db-journal; chown \\\$O \\\$D/launcher_4_by_4.db; chmod 660 \\\$D/launcher_4_by_4.db; restorecon \\\$D/launcher_4_by_4.db; rm /data/local/tmp/l.db'\" && adb shell input keyevent KEYCODE_HOME"
}

# sq TEXT — quote for the phone's shell (game names have spaces and apostrophes).
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

bench() {
  n=${1:-10}; case $n in *[!0-9]*|0|"") echo "seconds must be a number"; exit 2;; esac
  adb shell 'dumpsys window | grep mCurrentFocus' </dev/null | grep -q "j2meloader.*MicroActivity" || { bad "no J2ME game on the screen — start one and play while this runs"; return; }
  echo "== bench: $n s, keep playing"
  # /proc/PID/stat counts processor time in 1/100 s; after the name in brackets, fields 12 and 13 are user and system time.
  adb shell "cpu() { t=0; for p in \$(ps -A -o PID,NAME | grep j2meloader | awk '{print \$1}'); do set -- \$(sed 's/.*) //' /proc/\$p/stat 2>/dev/null); t=\$((t + \${12:-0} + \${13:-0})); done; echo \$t; }
    dumpsys SurfaceFlinger --timestats -clear -enable >/dev/null; a=\$(cpu); sleep $n; b=\$(cpu)
    echo cpu \$(((b - a) / $n)); dumpsys SurfaceFlinger --timestats -dump; dumpsys SurfaceFlinger --timestats -disable >/dev/null" </dev/null 2>/dev/null | tr -d '\r' |
    awk '$1 == "cpu" {c=$2} /^layerName/ {g=/MicroActivity/} g && /^averageFPS/ && $3 > f {f=$3}
      END {if (c == "") exit 1; if (f == "") print "  the picture did not change"; else printf "  %.0f frames per second\n", f; print "  processor: " c "% of one core of eight"}' || bad "the phone did not answer"
}

# root — runs the commands on stdin as root on the phone.
root() { adb shell su 2>&1 | tr -d '\r'; }

# The script that decides the settings of the games, and what it reads: the same files for `games` and for the menu.
SET_FILES="scripts/j2me-set.sh config/j2me-games.tsv config/j2me-templates config/j2me-shaders"
sums() { find scripts/j2me-set.sh config -type f -exec "$@" {} + | sort | "$@" | cut -d' ' -f1; }

# send_set DIR — puts them into DIR on the phone; fails when they did not arrive whole.
# A DIR with "state" was left by a run that was cut short: previous settings are in it, so it is set aside.
send_set() {
  t=$(mktemp -d) || return 1
  # shellcheck disable=SC2086
  tar -cf - $SET_FILES | tar -xf - -C "$t"
  want=$(cd "$t" && export LC_ALL=C && sums shasum -a 256)
  (cd "$t" && COPYFILE_DISABLE=1 tar -cf j2me-set.tar scripts config) && adb push "$t/j2me-set.tar" /data/local/tmp/j2me-set.tar >/dev/null 2>&1 </dev/null
  rm -rf "$t"
  got=$(root <<EOF
umask 077; [ ! -d $1/state ] || { k=$1-\$(date +%Y-%m-%d_%H%M%S); [ ! -e \$k ] && mv $1 \$k; } || { echo "settings of an interrupted run could not be set aside"; exit 1; }; rm -rf $1; mkdir -p $1 && cd $1 && tar -xf /data/local/tmp/j2me-set.tar && chown -R 0:0 . && chmod 700 scripts/j2me-set.sh
rm -f /data/local/tmp/j2me-set.tar
export LC_ALL=C; $(declare -f sums)
sums sha256sum
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = "$want" ] || { bad "the script did not reach the phone whole: $got"; return 1; }
}

games() {
  if [ $APPLY = 1 ]; then echo "== games (APPLY)"; else echo "== games (dry-run; add --apply)"; fi
  # Sent for this one run: the settings always follow this checkout, whatever the phone has.
  D=/data/adb/j2me-set.run
  send_set $D || return
  cmd="J2ME_STATE=$D/state sh $D/scripts/j2me-set.sh set"; [ -z "$MODE" ] || cmd="$cmd --$MODE"; [ $APPLY = 0 ] || cmd="$cmd --apply"
  # "end CODE" proves the phone answered to the last: a lost connection must not look like success.
  root <<EOF > "$TMP/out"
$cmd </dev/null; echo end \$?
[ ! -d $D/state/previous ] || { cd $D/state/previous && tar -cf /data/local/tmp/j2me-previous.tar . && chmod 644 /data/local/tmp/j2me-previous.tar; }
EOF
  sed '/^end [0-9]*$/d' "$TMP/out"
  case $(grep '^end [0-9]*$' "$TMP/out" | tail -1) in
    "end 0") ;;
    "end "*) FAIL=$(grep -c '^  MISS' "$TMP/out"); [ "$FAIL" -gt 0 ] || FAIL=1;;
    *) bad "the phone stopped answering; previous settings: $D/state/previous"; return;;
  esac
  if grep -qE '^  ok .*→' "$TMP/out"; then
    SAVED=backup/$(date +%Y-%m-%d_%H%M%S)-games
    mkdir -p "$SAVED"
    adb pull /data/local/tmp/j2me-previous.tar "$TMP/previous.tar" >/dev/null 2>&1 </dev/null && tar -xf "$TMP/previous.tar" -C "$SAVED" ||
      { rmdir "$SAVED" 2>/dev/null; bad "previous settings not copied here; they are on the phone in $D/state/previous"; return; }
    echo "  previous settings: $SAVED"
  fi
  echo "rm -rf $D; rm -f /data/local/tmp/j2me-previous.tar" | root
  echo "== result: $FAIL failed"
}

menu() {
  D=/data/adb/j2me-menu; U=/data/data/com.termux/files
  [ "${1:-}" = install ] || { bad "menu: install"; return; }
  echo "== games menu on the phone"
  adb shell run-as com.termux /system/bin/sh -c "'[ -d $U/usr/bin ]'" </dev/null || { bad "Termux not found, or it is not the GitHub build"; return; }
  need=""; for x in dialog jq unzip; do adb shell run-as com.termux /system/bin/sh -c "'[ -x $U/usr/bin/$x ]'" </dev/null || need="$need $x"; done
  [ -z "$need" ] || { bad "first, in Termux on the phone: pkg install$need"; return; }
  # Its state (previous settings, sizes found) stays; the rest is replaced only when the new files are whole.
  send_set $D.new || return
  got=$(printf 'mkdir -p %s && rm -rf %s/scripts %s/config && mv %s.new/scripts %s.new/config %s/ && rmdir %s.new && echo moved\n' $D $D $D $D $D $D $D | root)
  [ "$got" = moved ] && ok "settings script" || { bad "settings script: $got"; return; }
  for x in j2me-menu qin-root.sh; do adb push scripts/$x /data/local/tmp/$x >/dev/null 2>&1 </dev/null; done
  want=$(shasum -a 256 scripts/qin-root.sh scripts/j2me-menu | cut -d' ' -f1)
  got=$(adb shell run-as com.termux /system/bin/sh <<EOF 2>&1 | tr -d '\r'
umask 022
cp /data/local/tmp/qin-root.sh $U/usr/bin/qin-root.new && mv $U/usr/bin/qin-root.new $U/usr/bin/qin-root.sh
cp /data/local/tmp/j2me-menu $U/usr/bin/games.new && chmod 755 $U/usr/bin/games.new && mv $U/usr/bin/games.new $U/usr/bin/games
mkdir -p $U/home/.shortcuts && chmod 700 $U/home/.shortcuts
printf '#!%s/usr/bin/bash\nexec games\n' $U > $U/home/.shortcuts/$ICON && chmod 700 $U/home/.shortcuts/$ICON
mkdir -p $U/home/.termux
P=$U/home/.termux/termux.properties
for k in hide-soft-keyboard-on-startup disable-terminal-session-change-toast; do
  grep -q "^ *\$k *= *true" \$P 2>/dev/null || { [ ! -e \$P ] || sed -i "/^ *\$k *=/d" \$P; printf '\n%s = true\n' \$k >> \$P; }
done
sha256sum $U/usr/bin/qin-root.sh $U/usr/bin/games | cut -d' ' -f1
EOF
)
  adb shell rm -f /data/local/tmp/j2me-menu /data/local/tmp/qin-root.sh </dev/null
  [ "$got" = "$want" ] && ok "menu: the command games in Termux" || { bad "menu — not installed: $got"; return; }
  adb shell pm path com.termux.widget </dev/null >/dev/null 2>&1 && ok "Termux:Widget: hold the home screen, Widgets, Termux shortcut, $ICON" ||
    echo "  manual the icon needs Termux:Widget (docs/APPS.md)"
}

# to_boot FILE — puts it among the scripts Magisk runs at boot. Written aside, compared and only then moved in
# place: nothing else may run as root at boot.
to_boot() {
  b=${1##*/}
  adb push "$1" "/data/local/tmp/$b" >/dev/null 2>&1 </dev/null
  want=$(shasum -a 256 "$1" | cut -d' ' -f1)
  got=$(root <<EOF
rm -f /data/adb/$b.new
[ -d /data/adb/service.d ] && cp /data/local/tmp/$b /data/adb/$b.new && chmod 700 /data/adb/$b.new
rm -f /data/local/tmp/$b
[ "\$(sha256sum < /data/adb/$b.new | cut -d' ' -f1)" = $want ] || { rm -f /data/adb/$b.new; echo "the file did not arrive whole"; exit 1; }
mv /data/adb/$b.new /data/adb/service.d/$b && echo in-place
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = in-place ]
}

start() {
  B=/data/adb/service.d/qin-start-boot.sh; U=/data/data/com.termux/files
  case "${1:-}" in
    install)
      echo "== start screen"
      adb shell run-as com.termux /system/bin/sh -c "'[ -f $U/usr/bin/qin-root.sh ]'" </dev/null || { bad "first: qin.sh menu install"; return; }
      for x in qin-start qt; do adb push scripts/$x /data/local/tmp/$x >/dev/null 2>&1 </dev/null; done
      want=$(shasum -a 256 scripts/qin-start scripts/qt | cut -d' ' -f1)
      # The line in .bashrc is one line with a mark at its end, so it can be taken out again. It comes first, and
      # .hushlogin keeps the greeting of Termux away: nothing flashes by before the start screen.
      got=$(adb shell run-as com.termux /system/bin/sh <<EOF 2>&1 | tr -d '\r'
umask 022
for x in qin-start qt; do cp /data/local/tmp/\$x $U/usr/bin/\$x.new && chmod 755 $U/usr/bin/\$x.new && mv $U/usr/bin/\$x.new $U/usr/bin/\$x; done
cd $U/home && { printf '%s\n' '[ -n "\$QIN_STARTED\$SSH_CONNECTION" ] || [ ! -t 0 ] || ! command -v qin-start >/dev/null || { export QIN_STARTED=1; qin-start && exit; } # qin-start'; [ ! -s .bashrc ] || grep -v '# qin-start\$' .bashrc || [ \$? = 1 ]; } > .bashrc.new && { [ ! -e .bashrc ] || chmod \$(stat -Lc %a .bashrc) .bashrc.new; } && mv .bashrc.new "\$(readlink -f .bashrc || echo .bashrc)"
[ -e .hushlogin ] || echo qin-start > .hushlogin
grep -c '# qin-start\$' $U/home/.bashrc
sha256sum $U/usr/bin/qin-start $U/usr/bin/qt | cut -d' ' -f1
EOF
)
      adb shell rm -f /data/local/tmp/qin-start /data/local/tmp/qt </dev/null
      [ "$got" = "1
$want" ] && ok "Termux opens with the start screen" || { bad "start screen — not installed: $got"; return; }
      if to_boot scripts/qin-start-boot.sh; then ok "Termux opens by itself after a reboot"; else bad "opening after a reboot — not installed: $got"; fi;;
    remove)
      echo "== start screen: remove"
      got=$(printf 'rm -f %s && [ ! -e %s ] && echo gone\n' "$B" "$B" | root)
      [ "$got" = gone ] && ok "Termux no longer opens after a reboot" || bad "still opens after a reboot: $got"
      got=$(adb shell run-as com.termux /system/bin/sh <<EOF 2>&1 | tr -d '\r'
sed -i '/# qin-start\$/d' $U/home/.bashrc; rm -f $U/usr/bin/qin-start; ! grep -qx qin-start $U/home/.hushlogin 2>/dev/null || rm -f $U/home/.hushlogin
grep -q '# qin-start\$' $U/home/.bashrc || echo gone
EOF
)
      [ "$got" = gone ] && ok "Termux opens with the command line" || bad "the start screen is still in Termux: $got";;
    *) bad "start: install, remove";;
  esac
}

saves() {
  R=/data/adb/service.d/j2me-saves.sh; D=/sdcard/Documents/j2me-saves
  case "${1:-}" in
    install)
      echo "== automatic copies of J2ME saves"
      to_boot scripts/j2me-saves.sh || { bad "automatic copies — not installed: $got"; return; }
      got=$(root <<EOF
pkill -f $R; setsid sh $R </dev/null >/dev/null 2>&1 &
sleep 1; sha256sum $R | cut -d' ' -f1; pgrep -f $R >/dev/null && echo running
EOF
)
      case $got in *"$want"*running*) ok "installed and running; starts by itself after a reboot";; *) bad "automatic copies — not installed: $got";; esac;;
    now) got=$(echo "sh $R now" | root); case $got in saves-*) ok "$got";; *) bad "no copy made: $got (first: qin.sh saves install)";; esac;;
    restore)
      [ -n "${2:-}" ] || { bad "name the copy: qin.sh saves shows them"; return; }
      got=$(printf 'sh %s restore %s %s && echo restore-ok\n' "$R" "$(sq "$2")" "$(sq "${3:-}")" | root); echo "$got"
      # A whole line, so no file name in an error can look like it.
      [ "$(printf '%s\n' "$got" | tail -1)" = restore-ok ] && ok "saves are back; those that were there are the newest copy" || bad "not restored";;
    '') echo "== copies in Documents/j2me-saves"; adb shell "ls -lh $D 2>/dev/null" </dev/null | awk '/saves-/ {print "  " $5 "\t" $NF}'
      [ "$(echo "pgrep -f $R >/dev/null && echo yes" | root)" = yes ] && ok "automatic copies are on" || bad "automatic copies are off (qin.sh saves install)";;
    *) bad "saves: install, now, restore FILE [GAME]";;
  esac
}

TMP=$(mktemp -d) || exit 1
trap 'rm -rf "$TMP"' EXIT
case "${1:-}" in
  menu) preflight; menu "${2:-}"; [ "$FAIL" = 0 ];;
  start) preflight; start "${2:-}"; [ "$FAIL" = 0 ];;
  saves) preflight; saves "${2:-}" "${3:-}" "${4:-}"; [ "$FAIL" = 0 ];;
  bench) preflight; bench "${2:-}"; [ "$FAIL" = 0 ];;
  games) preflight; games; [ "$FAIL" = 0 ];;
  check) preflight; check; [ "$FAIL" = 0 ];;
  backup) preflight; backup; [ "$FAIL" = 0 ];;
  restore) preflight; restore; [ "$FAIL" = 0 ];;
  restore-launcher) preflight; restore_launcher; [ "$FAIL" = 0 ];;
  *) sed -n '2,15p' "$ROOT/scripts/${0##*/}"; exit 1;;
esac
