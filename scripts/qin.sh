#!/bin/bash
# qin.sh — check, back up and restore the Qin F22 Pro multitool setup from the Mac.
#   qin.sh check              read-only: is everything in place?
#   qin.sh backup             copy settings and game saves from the phone into ../backup/<date>/
#   qin.sh restore [--apply]  put back what is missing (dry-run unless --apply)
#   qin.sh restore-launcher [--apply]   home-screen layout from config/launcher_4_by_4.db
#   qin.sh games [--apply]    set up J2ME Loader for each game: size, full screen, speed (dry-run unless --apply)
#   qin.sh games --neo [--apply]       the same plus a picture filter; --classic takes it off
#   qin.sh bench [seconds]    frames per second and processor load of the J2ME game on screen now
#   qin.sh saves install      put automatic copies of game saves on the phone (root); they go to Documents/j2me-saves
#   qin.sh saves [now]        list the copies, or make one now
#   qin.sh saves restore FILE [GAME]   put back every game in the copy, or one
# Never flashes, resets, uninstalls or changes security settings. No secrets are copied.
set -u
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

PKGS="com.termux com.vrem.wifianalyzer de.markusfisch.android.binaryeye net.gsantner.markor com.github.catfriend1.syncthingfork org.nslabs.ir_blaster ru.playsoftware.j2meloader de.kai_morich.simple_usb_terminal com.android.gpstest com.fr3ts0n.ecu.gui.androbd com.emanuelef.remote_capture de.seemoo.at_tracking_detection f.cking.software"
apk_for() { case $1 in
  com.termux) echo apk/termux-app_v0.118.3+github-debug_arm64-v8a.apk;;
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
  echo "== home screen"
  n=$(adb shell su -c "'grep -c simple_usb_terminal /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" 2>/dev/null | tr -d '\r')
  [ "${n:-0}" -ge 1 ] 2>/dev/null && ok "tools on home screen" || echo "  ?     home layout not readable (phone locked?)"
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

# Screens J2ME games were made for. 128x128 is left out: it is also the usual 3D texture size.
SCREENS=" 128x160 132x176 176x208 176x220 208x208 208x320 240x320 320x240 240x400 400x240 240x432 352x416 416x352 360x640 640x360 480x640 640x480 480x800 800x480 "

# game_size CONF JAR — print "WxH reason"; nothing when the files do not tell.
game_size() {
  # The size the game was drawn for. Nokia's Target-Display-Size (what the phone stretches it to) is not used.
  for k in Nokia-MIDlet-Original-Display-Size MIDlet-Screen-Size SEMC-Screen-Size; do
    s=$(grep -iE "^$k *:" "$1" 2>/dev/null | head -1 | sed -nE 's/^[^:]*:[^0-9]*([1-9][0-9]{1,3})[^0-9]+([1-9][0-9]{1,3})([^0-9].*)?$/\1x\2/p')
    [ -n "$s" ] && { echo "$s manifest"; return; }
  done
  # Bytes 16-23 of a PNG are its width and height. The most frequent screen-sized picture wins; a tie tells nothing.
  unzip -Z1 "$2" 2>/dev/null | grep -iE '^[^-].*\.png$' | while IFS= read -r f; do
    f=$(printf '%s' "$f" | sed 's/[][*?\\]/\\&/g')  # unzip reads a name as a pattern
    unzip -p "$2" "$f" </dev/null 2>/dev/null | od -An -tu1 -j16 -N8 2>/dev/null | awk 'NF==8 {print ((($1*256+$2)*256+$3)*256+$4) "x" ((($5*256+$6)*256+$7)*256+$8)}'
  done | awk -v ok="$SCREENS" 'index(ok, " " $1 " ") {c[$1]++}
    END {for (k in c) if (c[k]>m) {m=c[k]; b=k; t=0} else if (c[k]==m) t=1
         if (m && !t) print b, m " full-screen picture(s)"}'
}

# sq TEXT — quote for the phone's shell (game names have spaces and apostrophes).
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# known NAME COLUMN — a line of config/j2me-games.tsv: 2 = size, 3 = settings of its own (KEY=VALUE, comma-separated).
known() { awk -F '\t' -v g="$1" -v c="$2" '!/^#/ && $1 == g {print $c; exit}' config/j2me-games.tsv; }

# tune CONF W H EXTRA — KEY=VALUE lines: the settings that measured best on this phone (docs/J2ME.md).
tune() {
  # On its side only when the game says so: otherwise the keypad is turned against the picture.
  o=2; [ "$2" -gt "$3" ] && grep -qiE '^Nokia-MIDlet-App-Orientation *: *landscape' "$1" 2>/dev/null && o=3
  # The game's own values come last and win; each setting is printed once.
  { printf '%s\n' "ScreenWidth=$2" "ScreenHeight=$3" "Orientation=$o" ScreenScaleType=2 ScreenKeepAspectRatio=false GraphicsMode=1 FpsLimit=30
    printf '%s\n' "$4" | tr ',' '\n' | grep .
  } | awk -F= '{v[$1]=$2} END {for (k in v) print k "=" v[k]}'
}

# neo_files — the filters go to the phone.
neo_files() {
  [ $APPLY = 1 ] || return 0
  adb shell "mkdir -p $J/shaders" </dev/null >/dev/null 2>&1
  adb push config/j2me-shaders/. "$J/shaders/" >/dev/null 2>&1 </dev/null && ok "picture filters" || { bad "picture filters — not copied"; return 1; }
}

# look DEX EXCEPTION — the filter for a game: smooth outlines for drawn pictures, plain smoothing for 3D.
look() { case ",$2," in *,sharp,*) echo sharp;; *,smooth,*) echo smooth;; *,soft,*) echo soft;; *,none,*) echo none;; *) grep -qE 'microedition/m3g|mascotcapsule/micro3d' "$1" && echo soft || echo smooth;; esac; }

# no_shader CONF [ANY] — config.json on one line without its "Shader" block: ours (qin-*), or anyone's with ANY.
# Counts brackets, because a shader with settings has blocks inside; fails when the brackets do not add up.
no_shader() {
  tr -d '\r\n' < "$1" | awk -v any="${2:-}" '{
    s=$0; i=match(s, /,? *"Shader": *\{/)
    if (i) {
      d=0; q=0; e=0
      for (j=i+RLENGTH-1; j<=length(s); j++) {
        c=substr(s, j, 1)
        if (q) {if (c == "\\") j++; else if (c == "\"") q=0; continue}
        if (c == "\"") q=1; else if (c == "{") d++; else if (c == "}" && --d == 0) {e=j; break}
      }
      if (!e) exit 1
      b=substr(s, i, e-i+1)
      if (any != "" || b ~ /"fragment": *"qin-/) {s=substr(s, 1, i-1) substr(s, e+1); sub(/^ *\{ *,/, "{", s)}
    }
    printf "%s", s; ok=1} END {exit !ok}'
}

# dress CONF FILTER [SMOOTHING] — rewrites the filter in a config.json, the rest stays as it is.
# "none" takes off this toolkit's filters only. SMOOTHING is the game's own ScreenFilter, which wins.
dress() {
  x=""; any=yes; [ "$2" != none ] || any=""
  case $2 in
    sharp) x=',"Shader":{"fragment":"qin-sharp.fsh","vertex":"qin.vsh","name":"Qin: Clean pixels","author":"qin-f22pro-toolkit"}';;
    smooth) x=',"Shader":{"fragment":"qin-smooth.fsh","vertex":"qin.vsh","name":"Qin: Smooth outlines","author":"qin-f22pro-toolkit"}';;
  esac
  linear=false; case $2 in sharp|soft) linear=true;; esac; linear=${3:-$linear}
  no_shader "$1" "$any" > "$1.bare" || return 1
  [ -z "$x" ] || grep -q '} *$' "$1.bare" || return 1
  sed -E 's/("ScreenFilter": *)(true|false)/\1'"$linear"'/' "$1.bare" | sed -E "s|\} *\$|$x}|"
}

conf_val() { sed -nE "s/.*\"$2\": *([0-9]+|true|false).*/\1/p" "$1" | head -1; }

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

games() {
  if [ $APPLY = 1 ]; then echo "== games (APPLY)"; else echo "== games (dry-run; add --apply)"; fi
  command -v unzip >/dev/null || { echo "unzip not found"; exit 2; }
  T=$(mktemp -d) || exit 1
  trap 'rm -rf "$T"' EXIT
  # "end" proves the phone answered: an empty list and a lost connection must not look the same.
  adb shell "[ ! -e $J ] || [ ! -d $J/converted ] || ls -1 $J/converted && echo end" 2>/dev/null </dev/null | tr -d '\r' > "$T/all"
  [ "$(tail -1 "$T/all")" = end ] || { bad "list of games — not readable"; return; }
  sed '$d' "$T/all" > "$T/list"
  [ -s "$T/list" ] || { echo "  no games installed in J2ME Loader"; return; }
  SAVED="$ROOT/backup/$(date +%Y-%m-%d_%H%M%S)-games"
  [ "$MODE" != neo ] || neo_files || return
  while IFS= read -r g <&3; do
    rm -f "$T/res.jar" "$T/conf" "$T/old" "$T/new" "$T/back"
    adb pull "$J/converted/$g/res.jar" "$T/res.jar" >/dev/null 2>&1 </dev/null || { bad "$g — game files not readable"; continue; }
    adb pull "$J/converted/$g/converted.dex.conf" "$T/conf" >/dev/null 2>&1 </dev/null
    c=$(sq "$J/configs/$g")
    now="no settings yet"
    case $(adb shell "[ -e $c/config.json ] && echo yes || echo no" 2>/dev/null </dev/null | tr -d '\r') in
      no) ;;
      yes) adb pull "$J/configs/$g/config.json" "$T/old" >/dev/null 2>&1 </dev/null; [ -s "$T/old" ] || { bad "$g — its settings are not readable, left as is"; continue; };;
      *) bad "$g — the phone did not answer, left as is"; continue;;
    esac
    [ -s "$T/old" ] && now="$(conf_val "$T/old" ScreenWidth)x$(conf_val "$T/old" ScreenHeight)"
    name=$(sed -nE 's/^MIDlet-Name *: *//p' "$T/conf" 2>/dev/null | head -1 | tr -d '\r' | sed 's/ *$//'); [ -n "$name" ] || name=$g
    found=$(known "$name" 2); [ -n "$found" ] && found="$found checked on the phone"
    [ -n "$found" ] || found=$(game_size "$T/conf" "$T/res.jar"); size=${found%% *}; why=${found#* }
    if [ -z "$size" ]; then
      # Most keypad games were drawn for 240x320; many keep their pictures packed, so the file tells nothing.
      if [ -s "$T/old" ]; then size=$now; why="size unknown, kept"; else size=240x320; why="size unknown, the usual one — look at the picture"; fi
    fi
    w=${size%x*}; h=${size#*x}
    if [ -s "$T/old" ]; then src="$T/old"
    else
      min=$w; [ "$h" -lt "$min" ] && min=$h
      if [ "$min" -lt 176 ]; then t=Qin128x160; elif [ "$min" -lt 240 ]; then t=Qin176x220; elif [ "$w" -gt "$h" ]; then t=Qin320x240; else t=QinQVGA; fi
      # The phone's copy of the profile first: it may carry the owner's own changes.
      adb pull "$J/templates/$t/config.json" "$T/tpl" >/dev/null 2>&1 </dev/null || cp "config/j2me-templates/$t/config.json" "$T/tpl"
      src="$T/tpl"
    fi
    own_set=$(known "$name" 3 | tr -d ' \r')
    wrong=$(printf '%s\n' "$own_set" | tr ',' '\n' | grep . | grep -vE '^[A-Za-z0-9]+=(true|false|[0-9]+)$' | tr '\n' ' ')
    [ -z "$wrong" ] || { bad "$g — not understood in config/j2me-games.tsv: ${wrong% }; left as is"; continue; }
    tune "$T/conf" "$w" "$h" "$own_set" > "$T/want"
    cp "$src" "$T/new"; changed=""; lost=""
    while IFS='=' read -r k v; do
      was=$(conf_val "$T/new" "$k")
      [ -n "$was" ] || { lost="$lost $k"; continue; }
      [ "$was" = "$v" ] && continue
      changed="$changed $k ${was}→${v},"
      sed -E "s/(\"$k\": *)([0-9]+|true|false)/\\1$v/" "$T/new" > "$T/step" && mv "$T/step" "$T/new"
    done < "$T/want"
    [ -z "$lost" ] || { bad "$g — settings file not understood (no$lost)"; continue; }
    if [ -n "$MODE" ]; then
      f=none; own_look=$(known "$name" 4 | tr -d ' \r')
      if [ "$MODE" = neo ]; then
        adb pull "$J/converted/$g/converted.dex" "$T/dex" >/dev/null 2>&1 </dev/null || { bad "$g — game files not readable"; continue; }
        f=$(look "$T/dex" "$own_look")
      fi
      own_smooth=$(printf '%s\n' "$own_set" | tr ',' '\n' | sed -n 's/^ScreenFilter=//p' | tail -1)
      dress "$T/new" "$f" "$own_smooth" > "$T/step" || { bad "$g — its filter settings are not understood, left as is"; continue; }
      cmp -s "$T/step" "$T/new" || { changed="$changed $MODE: picture $f,"; mv "$T/step" "$T/new"; }
    fi
    changed=${changed# }; changed=${changed%,}
    [ -s "$T/old" ] && [ -z "$changed" ] && { ok "$g $size ($why)"; continue; }
    if [ $APPLY = 0 ]; then echo "  would $g: $size ($why): ${changed:-new settings}"; continue; fi
    if [ -s "$T/old" ]; then
      { mkdir -p "$SAVED/$g" && cp "$T/old" "$SAVED/$g/config.json"; } || { bad "$g — old settings not saved, left as is"; continue; }
      adb shell "cat > $c/config.json" < "$T/new"
    else
      own=$(adb shell stat -c %u:%g "$J/converted" 2>/dev/null </dev/null | tr -d '\r')
      is_owner "$own" || { bad "$g — owner of $J unreadable ('$own')"; continue; }
      adb shell "mkdir -p $c && cat > $c/config.json" < "$T/new"
      # Root only hands the new folder to J2ME Loader. The name goes in on stdin, not through a second quoting.
      printf 'chown -R %s %s && chmod 2770 %s && chmod 660 %s/config.json\n' "$own" "$c" "$c" "$c" | adb shell su >/dev/null 2>&1
      if [ "$(adb shell "stat -c %u:%g $c/config.json" 2>/dev/null </dev/null | tr -d '\r')" != "$own" ]; then
        # Only what was made a moment ago: this game had no settings.
        left=$(adb shell "rm -f $c/config.json; rmdir $c; [ -e $c ] || echo gone" 2>/dev/null </dev/null | tr -d '\r')
        [ "$left" = gone ] && left="nothing left behind" || left="delete configs/$g in the app's folder by hand"
        bad "$g — could not hand the settings to J2ME Loader (root refused?), $left"; continue
      fi
    fi
    adb pull "$J/configs/$g/config.json" "$T/back" >/dev/null 2>&1 </dev/null
    if cmp -s "$T/new" "$T/back"; then ok "$g: $size ($why): ${changed:-new settings}"; else bad "$g — not written"; fi
  done 3< "$T/list"
  [ -d "$SAVED" ] && echo "  previous settings: ${SAVED#"$ROOT"/}"
  echo "== result: $FAIL failed"
}

# root — runs the commands on stdin as root on the phone.
root() { adb shell su 2>&1 | tr -d '\r'; }

saves() {
  R=/data/adb/service.d/j2me-saves.sh; D=/sdcard/Documents/j2me-saves
  case "${1:-}" in
    install)
      echo "== automatic copies of J2ME saves"
      # Written aside, compared and only then moved in place: nothing else may run as root at boot.
      adb push scripts/j2me-saves.sh /data/local/tmp/j2me-saves.sh >/dev/null 2>&1 </dev/null
      want=$(shasum -a 256 scripts/j2me-saves.sh | cut -d' ' -f1)
      got=$(root <<EOF
rm -f /data/adb/j2me-saves.new
[ -d /data/adb/service.d ] && cp /data/local/tmp/j2me-saves.sh /data/adb/j2me-saves.new && chmod 700 /data/adb/j2me-saves.new
rm -f /data/local/tmp/j2me-saves.sh
[ "\$(sha256sum < /data/adb/j2me-saves.new | cut -d' ' -f1)" = $want ] || { rm -f /data/adb/j2me-saves.new; echo "the file did not arrive whole"; exit 1; }
mv /data/adb/j2me-saves.new $R || exit 1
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

case "${1:-}" in
  saves) preflight; saves "${2:-}" "${3:-}" "${4:-}"; [ "$FAIL" = 0 ];;
  bench) preflight; bench "${2:-}"; [ "$FAIL" = 0 ];;
  games) preflight; games; [ "$FAIL" = 0 ];;
  check) preflight; check; [ "$FAIL" = 0 ];;
  backup) preflight; backup; [ "$FAIL" = 0 ];;
  restore) preflight; restore; [ "$FAIL" = 0 ];;
  restore-launcher) preflight; restore_launcher; [ "$FAIL" = 0 ];;
  *) sed -n '2,13p' "$ROOT/scripts/${0##*/}"; exit 1;;
esac
