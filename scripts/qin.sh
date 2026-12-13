#!/bin/bash
# qin.sh — check, back up and restore the Qin F22 Pro multitool setup from the Mac.
#   qin.sh check              read-only: is everything in place?
#   qin.sh backup             copy settings and game saves from the phone into ../backup/<date>/
#   qin.sh restore [--apply]  put back what is missing (dry-run unless --apply)
#   qin.sh restore-launcher [--apply]   home-screen layout from config/launcher_4_by_4.db
# Never flashes, resets, uninstalls or changes security settings. No secrets are copied.
set -u
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
APPLY=0; [ "${2:-}" = --apply ] && APPLY=1
J=/sdcard/Android/data/ru.playsoftware.j2meloader/files
TX='export PREFIX=/data/data/com.termux/files/usr HOME=/data/data/com.termux/files/home PATH=/data/data/com.termux/files/usr/bin:/system/bin'

ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  MISS  %s\n' "$*"; FAIL=$((FAIL+1)); }
run()  { if [ $APPLY = 1 ]; then echo "  run   $*"; eval "$@"; else echo "  would $*"; fi; }
FAIL=0

preflight() {
  command -v adb >/dev/null || { echo "adb not found (brew install android-platform-tools)"; exit 2; }
  n=$(adb devices | awk 'NR>1 && $2=="device"' | wc -l | tr -d ' ')
  [ "$n" = 1 ] || { echo "need exactly one authorised device, found $n (adb devices)"; exit 2; }
  m=$(adb shell getprop ro.product.model | tr -d '\r')
  [ "$m" = F22Pro ] || { echo "this is '$m', not the Qin F22Pro — stopping"; exit 2; }
}

PKGS="com.termux com.vrem.wifianalyzer de.markusfisch.android.binaryeye net.gsantner.markor com.github.catfriend1.syncthingfork org.nslabs.ir_blaster ru.playsoftware.j2meloader de.kai_morich.simple_usb_terminal com.android.gpstest com.fr3ts0n.ecu.gui.androbd com.emanuelef.remote_capture de.seemoo.at_tracking_detection f.cking.software"
apk_for() { case $1 in
  com.termux) echo apk/termux-app_v0.118.3+github-debug_arm64-v8a.apk;;
  com.vrem.wifianalyzer) echo apk/WiFiAnalyzer-3.3.1.apk;;
  de.markusfisch.android.binaryeye) echo apk/BinaryEye-1.77.1.apk;;
  net.gsantner.markor) echo apk/net.gsantner.markor-v164-2026.10.0-flavorDefault-release.apk;;
  com.github.catfriend1.syncthingfork) echo apk/com.github.catfriend1.syncthingfork_release_v2.2.0.0_arm64-v8a.apk;;
  de.kai_morich.simple_usb_terminal) echo apk/SimpleUsbTerminal-7710eb7-debug.apk;;
  com.android.gpstest) echo apk/GPSTest-googleRelease-v3.10.6.apk;;
  com.fr3ts0n.ecu.gui.androbd) echo apk/AndrOBD-fdroid-20710.apk;;
  com.emanuelef.remote_capture) echo apk/PCAPdroid_v2.0.5.apk;;
  de.seemoo.at_tracking_detection) echo apk/de.seemoo.at_tracking_detection_69.apk;;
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
  echo "== home screen"
  n=$(adb shell su -c "'grep -c simple_usb_terminal /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" 2>/dev/null | tr -d '\r')
  [ "${n:-0}" -ge 1 ] 2>/dev/null && ok "tools on home screen" || echo "  ?     home layout not readable (phone locked?)"
  echo "== result: $FAIL missing"
}

backup() {
  B="$ROOT/backup/$(date +%Y-%m-%d_%H%M)"; mkdir -p "$B"
  echo "== into $B"
  adb pull "$J/templates" "$B/j2me-templates" >/dev/null && ok "J2ME profiles"
  for d in data configs; do adb shell "[ -d $J/$d ]" && adb pull "$J/$d" "$B/j2me-$d" >/dev/null && ok "J2ME $d (saves/per-game settings)"; done
  adb shell "[ -d $J/converted ]" && adb shell "ls $J/converted" > "$B/j2me-games.txt" && ok "J2ME game list (games themselves: keep your .jar files)"
  adb shell su -c "'cd /data/data/org.nslabs.ir_blaster && tar cf - app_flutter shared_prefs files/macros.json 2>/dev/null'" > "$B/irblaster.tar" && ok "IR Blaster remotes+macros ($(wc -c <"$B/irblaster.tar" | tr -d ' ') bytes)"
  adb shell su -c "'cat /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" > "$B/launcher_4_by_4.db" && ok "home-screen layout"
  adb shell run-as com.termux cat /data/data/com.termux/files/usr/bin/qt > "$B/qt" && ok "qt"
  adb shell run-as com.termux cat /data/data/com.termux/files/home/.bashrc > "$B/termux.bashrc" 2>/dev/null
  adb shell run-as com.termux cat /data/data/com.termux/files/home/.ssh/config > "$B/termux-ssh-config" 2>/dev/null
  [ -s "$B/termux-ssh-config" ] && ok "ssh config (no keys)" || rm -f "$B/termux-ssh-config"
  adb shell "[ -d $J/data ]" || echo "  note  no J2ME saves yet (no games installed)"
  (cd "$B" && find . -type f ! -name SHA256SUMS -exec shasum -a 256 {} + > SHA256SUMS) && ok "SHA256SUMS written"
  echo "  not copied on purpose: Syncthing keys/config, Termux ~/.ssh keys, app accounts"
}

restore() {
  [ $APPLY = 1 ] && echo "== restore (APPLY)" || echo "== restore (dry-run; add --apply)"
  for p in $PKGS; do
    adb shell pm path "$p" >/dev/null 2>&1 && { ok "$p present — left as is"; continue; }
    a=$(apk_for "$p"); [ -n "$a" ] && [ -f "$a" ] && run adb install "'$a'" || echo "  manual $p — no APK here (IR Blaster/J2ME: install from their GitHub releases)"
  done
  for t in QinQVGA Qin128x160 Qin176x220 Qin320x240; do
    adb shell "[ -f $J/templates/$t/config.json ]" && { ok "profile $t present"; continue; }
    own=$(adb shell stat -c %u:%g $J/templates | tr -d '\r')
    run "adb shell mkdir -p $J/templates/$t && adb push config/j2me-templates/$t/config.json $J/templates/$t/config.json >/dev/null && adb shell su -c \"'chown -R $own $J/templates/$t; chmod 2770 $J/templates/$t; chmod 660 $J/templates/$t/config.json'\""
  done
  if adb shell run-as com.termux /system/bin/sh -c "'[ -x /data/data/com.termux/files/usr/bin/qt ]'"; then ok "qt present"
  else run "adb push scripts/qt /data/local/tmp/qt >/dev/null && adb shell run-as com.termux /system/bin/sh -c \"'cp /data/local/tmp/qt /data/data/com.termux/files/usr/bin/qt && chmod 755 /data/data/com.termux/files/usr/bin/qt'\" && adb shell rm /data/local/tmp/qt"; fi
  d=$(adb shell settings get global private_dns_mode | tr -d '\r')
  [ "$d" = hostname ] && ok "Private DNS hostname" || run "adb shell settings put global private_dns_mode hostname && adb shell settings put global private_dns_specifier dns.adguard-dns.com"
  echo "  manual: IR remotes (IR Blaster → Настройки → Резервное копирование → Импорт), Syncthing pairing, app permissions on first use"
}

restore_launcher() {
  f=config/launcher_4_by_4.db; [ -f "$f" ] || { echo "no $f"; exit 1; }
  run "adb push $f /data/local/tmp/l.db >/dev/null && adb shell su -c \"'am force-stop com.android.launcher3; D=/data/data/com.android.launcher3/databases; O=\\\$(stat -c %u:%g \\\$D); cp /data/local/tmp/l.db \\\$D/launcher_4_by_4.db; rm -f \\\$D/launcher_4_by_4.db-journal; chown \\\$O \\\$D/launcher_4_by_4.db; chmod 660 \\\$D/launcher_4_by_4.db; restorecon \\\$D/launcher_4_by_4.db; rm /data/local/tmp/l.db'\" && adb shell input keyevent KEYCODE_HOME"
}

case "${1:-}" in
  check) preflight; check;;
  backup) preflight; backup;;
  restore) preflight; restore;;
  restore-launcher) preflight; restore_launcher;;
  *) sed -n '2,8p' "$0"; exit 1;;
esac
