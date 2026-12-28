#!/bin/bash
# Checks that need no phone: downloads, the check of the phone, the list on the start screen.
cd "$(dirname "$0")/.." || exit 1
W=$(mktemp -d) || exit 1
mkdir "$W/bin"
F=0
# The games have checks of their own. They run beside these, and are shown at the end.
bash tests/games.sh > "$W/games.out" 2>&1 & GAMES=$!
is() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FAIL  $1: got '$2', want '$3'"; F=1; fi; }
stub() { printf '#!/bin/bash\n%s\n' "$2" > "$W/bin/$1"; chmod +x "$W/bin/$1"; }
export PATH="$W/bin:$PATH"

# --- a download is used only when it is the file that was tested
# shellcheck disable=SC2016
stub curl 'while [ $# -gt 0 ]; do [ "$1" != -o ] || { shift; printf app > "$1"; }; shift; done'
good=$(printf app | { sha256sum 2>/dev/null || shasum -a 256; } | cut -d' ' -f1)
# shellcheck disable=SC2030,SC2031,SC1091
try() { ( SHARED=$PWD; . "$SHARED/scripts/qin-host.sh"; fetch https://example.org/a.apk "$1" "$W/$2.apk" >/dev/null; echo $? ); }
is "right SHA-256" "$(try "$good" right) $(cat "$W/right.apk")" "0 app"
is "wrong SHA-256: refused, no file" "$(try "${good/?/x}" wrong) $([ -e "$W/wrong.apk" ] || echo none)" "1 none"

# --- not the phone this was made for: nothing is done
phone() { stub adb "echo \"\$*\" >> $W/log; case \"\$*\" in devices) printf 'List\nx\tdevice\n$3';; *product.model) echo '$1';; *version.sdk) echo '$2';; esac"; : > "$W/log"; ./install.sh > "$W/out"; echo "$? $(grep -cE 'push|install|su|run-as' "$W/log")"; }
is "another model" "$(phone Pixel 31)" "2 0"
is "another Android" "$(phone F22Pro 33)" "2 0"
is "two phones" "$(phone F22Pro 31 'y\tdevice\n')" "2 0"

# --- install.sh and uninstall.sh: both parts, or one. The parts are stand-ins that say how they were called.
mkdir -p "$W/both/scripts"; cp install.sh uninstall.sh "$W/both/"
# shellcheck disable=SC2016
for x in games qin; do printf '#!/bin/bash\necho "%s $*${QIN_MORE:+ more}"; [ -z "${QIN_LATER:-}" ] || [ -f "$QIN_LATER" ] || echo no-file; exit "${%s:-0}"\n' $x $x > "$W/both/scripts/$x.sh"; done
chmod +x "$W/both/scripts/"*
part() { local o r; o=$("$W/both/$1.sh" "${@:2}" 2>&1); r=$?; echo "$(grep -E '^(games|qin|no-file)' <<< "$o" | tr '\n' ',')$r"; }
is "install: everything, the games first" "$(part install) $(part install --dns --no-start)" "games install more,qin install,0 games install --no-start more,qin install --no-start --dns,0"
is "install: one part" "$(part install --games --no-start) $(part install --tools --dns)" "games install --no-start,0 qin install --dns,0"
is "install: what cannot be meant does nothing" "$(part install --games --tools) $(part install --games --dns) $(part install --game) $(part uninstall --tool) $(part uninstall --games --tools)" "1 1 1 1 1"
is "install: a part that failed does not stop the other, and is said" "$(games=1 part install) $(qin=1 part install)" "games install more,qin install,1 games install more,qin install,1"
is "install: the wrong phone stops both" "$(games=2 part install) $(games=2 part uninstall)" "games install more,2 games uninstall more,2"
is "uninstall: both, or one" "$(part uninstall) $(part uninstall --games) $(part uninstall --tools)" "games uninstall more,qin uninstall,0 games uninstall,0 qin uninstall,0"
# what is left for the owner: from both parts, each line once, at the end
: > "$W/later"; left() { QIN_LATER=$W/later QIN_MORE=$1 bash -c 'set -u; SHARED=.; . scripts/qin-host.sh; shift; for x in "$@"; do todo "$x"; done; finish' _ "$@" | grep -c '\[ \]'; }
is "finish: the first part keeps its lines for the last" "$(left 1 'allow Termux' 'add games') $(left '' 'allow Termux' 'add remotes') $(: > "$W/later"; left '')" "0 3 0"
# shellcheck disable=SC2016
printf '#!/bin/bash\necho "add games" >> "$QIN_LATER"\n' > "$W/both/scripts/games.sh"
is "install: the second part did not start, the lines of the first are said" "$(qin=2 "$W/both/install.sh" | grep -c '\[ \]   add games')" 1

# --- uninstall: a phone that refuses root, a DNS setting that does not go back
cat > "$W/bin/adb" <<'EOF'
#!/bin/bash
case "$*" in
  devices) printf 'List\nx\tdevice\n';;
  *ro.product.model) echo F22Pro;; *ro.build.version.sdk) echo 31;;
  *'command -v su'*) echo "$SU";;
  'shell su') cat >/dev/null; echo denied;;
  *run-as*) c=$(cat); echo "$c" >> "$LOG"
    case $c in 'echo yes') echo yes;; esac;;
  *'cat /data/local/tmp/qin-dns') echo 'hostname my.dns';;
  *'rm -f /data/local/tmp/qin-dns') echo dns-record-gone >> "$LOG";;
  *'settings get global private_dns_mode') echo hostname;;
  *'settings get global private_dns_specifier') echo "$DNS_NOW";;
  *) :;;
esac
EOF
chmod +x "$W/bin/adb"; export LOG=$W/log
: > "$LOG"; out=$(SU=yes DNS_NOW=dns.adguard-dns.com ./uninstall.sh); code=$?
is "root refused: uninstall fails" "$code" 1
is "root refused: nothing is taken off" "$(grep -c 'rm ' "$LOG")" 0
: > "$LOG"; out=$(SU='' DNS_NOW=dns.adguard-dns.com ./uninstall.sh)
is "DNS did not go back: said, and the record is kept" "$(echo "$out" | grep -c 'MISS  Private DNS is not as before')$(grep -c dns-record-gone "$LOG")" 10
: > "$LOG"; out=$(SU='' DNS_NOW=other.dns ./uninstall.sh)
is "DNS changed by the owner since: left" "$(echo "$out" | grep -c 'note  Private DNS was changed since')$(grep -c dns-record-gone "$LOG")" 11
: > "$LOG"; out=$(SU='' DNS_NOW=my.dns ./uninstall.sh)
is "DNS: a return that was cut off is finished" "$(echo "$out" | grep -c 'ok    Private DNS as before: hostname my.dns')$(grep -c dns-record-gone "$LOG")" 11

# --- what the installers added: only what is still on the phone is named
stub adb 'case "$*" in *"cat /data/local/tmp/qin-added") printf "app.here\napp.gone\nTermux: jq\nTermux: nmap\n";; *"dumpsys package app.here") echo "  versionName=1";; *run-as*) grep -q "dpkg -s .jq" && echo yes;; esac'
got=$(PATH=$W/bin:$PATH bash -c 'SHARED=.; . scripts/qin-host.sh; added' | sed 's/.*still there: //' | tr '\n' ',')
is "added: only what is still there" "$got" "app.here,Termux: jq,"

# --- packages all there after a cut-off run: success only when dpkg has finished them
# shellcheck disable=SC2016
stub adb 'c=$(cat); case $c in *"--configure -a"*) echo "$DPKG";; esac'
pk() { PATH=$W/bin:$PATH DPKG=$1 bash -c 'SHARED=.; . scripts/qin-host.sh; FRESH=1; packages jq; echo "$?"' | cut -c1-6 | tr '\n' ','; }
is "packages: finished" "$(pk packages-ok)" "  ok  ,0,"
is "packages: dpkg failed" "$(pk 'dpkg: error')" "  MISS,1,"

# --- the root shell of the menus: what a script says and its exit code come back
cat > "$W/say.sh" <<'EOF'
printf 'one\ntwo %s\n' "$1"; exit 3
EOF
# shellcheck disable=SC2016
got=$(stub su 'shift; exec sh -c "$1"'; PATH=$W/bin:$PATH QIN_SYS=/bin QIN_SCREEN=/dev/null bash -c '. scripts/qin-root.sh; QIN_ROOT=; root_open; root "$0" "it'"'"'s  me"; echo " $?"' "$W/say.sh")
is "root shell: words, output, exit code" "$got" "$(printf "one\ntwo it's  me 3")"

# --- the rotation: kept once, given back, and the record stays when Android refuses
cat > "$W/bin/settings" <<'EOF'
#!/bin/sh
f=$SETS/$3; [ "$1" = get ] && { cat "$f"; exit; }
[ -e "$SETS/refuse" ] || echo "$4" > "$f"
EOF
chmod +x "$W/bin/settings"; stub dumpsys 'exit 0'; mkdir "$W/sets"; export SETS=$W/sets
echo 1 > "$SETS/accelerometer_rotation"; echo 0 > "$SETS/user_rotation"
screen() { QIN_STATE=$W/state QIN_SYS=$W/bin sh scripts/qin-screen.sh "$1"; }
screen upright; screen upright; is "upright" "$(cat "$SETS/accelerometer_rotation")" 0
: > "$SETS/refuse"; screen as-was; is "as-was refused: said, and the record stays" "$? $(cat "$W/state/rotation")" "1 1 0"
rm "$SETS/refuse"; echo '1 1' > "$W/state/rotation"; echo 'case "$*" in "put system user_rotation"*) exit;; esac' > "$W/half"
sed -i.bak "1r $W/half" "$W/bin/settings"; screen as-was; is "as-was: one of two is not back, the record stays" "$? $(cat "$W/state/rotation")" "1 1 1"
mv "$W/bin/settings.bak" "$W/bin/settings"; echo ' ' > "$W/state/rotation"; echo 1 > "$SETS/accelerometer_rotation"
screen as-was; is "as-was: an empty record is dropped" "$? $(ls "$W/state")" "0 open"
echo ' ' > "$W/state/rotation"; screen upright; is "upright: an empty record is replaced" "$(cut -c1-2 "$W/state/rotation")" "1 "
echo '1 0' > "$W/state/rotation"; screen as-was; is "as-was: the owner's setting is back" "$(cat "$SETS/accelerometer_rotation") $(ls "$W/state")" "1 open"

# --- settings of Termux: the rows of on-screen keys go, and an uninstall brings back what was there
# shellcheck disable=SC2016
[ "$(uname)" != Darwin ] || { stub sed 'a=(); for x in "$@"; do a+=("$x"); [ "$x" != -i ] || a+=(""); done; exec /usr/bin/sed "${a[@]}"'; }
mkdir -p "$W/u/home/.termux" "$W/u/usr/bin"; P=$W/u/home/.termux/termux.properties
# shellcheck disable=SC2016
base() { W=$W bash -c 'SHARED=.; . scripts/qin-host.sh; U=$W/u; KEEP=$U/home/.config/q; PREFS=$W/u/prefs/p.xml; termux() { sh 2>&1; }; adb() { :; }; put() { cp "$1" "$U/usr/bin/$2"; }; '"$1" > "$W/out" || { echo "FAIL  settings of Termux: $1"; cat "$W/out"; F=1; }; }
# shellcheck disable=SC1003
mine() { printf '%s\n' '# extra-keys = no \' 'extra-keys-style = all' "extra-keys = [['ESC'], \\" " ['TAB']]" 'bell-character = ignore'; }
mine > "$P"; base base_install
is "keys: Back is Escape" "$(grep -c '^back-key = escape$' "$P")" 1
is "keys: ours only, the rest stays" "$(grep -c . "$P") $(grep -cE '^extra-keys|TAB|^bell' "$P") $(grep -c '^extra-keys = \[\]$' "$P")" "7 3 1"
base base_install; is "keys: the second time nothing changes" "$(grep -c '^extra-keys = ' "$P")" 1
base 'base_remove qt games'; is "keys: the owner's rows are back" "$(grep . "$P" | sort)" "$(mine | sort)"
rm "$P"; base base_install; is "keys: no settings before" "$(grep -c '^extra-keys = \[\]$' "$P")" 1
echo "extra-keys = [['UP']]" > "$P"; base base_install; is "keys: brought back by the owner, they stay" "$(grep '^extra' "$P")" "extra-keys = [['UP']]"
base 'base_remove qt games'; is "keys: and stay after an uninstall" "$(cat "$P")" "extra-keys = [['UP']]"

mine > "$P"; base base_install; grep -v '^extra-keys = \[\]$' "$P" > "$W/p"; cp "$W/p" "$P"; base 'base_remove qt games'
is "keys: our line was deleted by hand, the owner's rows are back" "$(grep . "$P" | sort)" "$(mine | sort)"
mine > "$P"; base base_install; echo "extra-keys = [['UP']]" >> "$P"; base 'base_remove qt games'
is "keys: rows added under our line stay, alone" "$(grep '^extra-keys = ' "$P")" "extra-keys = [['UP']]"
mine | sed $'s/$/\r/' > "$P"; echo 'back-key = back' >> "$P"; cp "$P" "$W/p"; chmod 640 "$P"; mv "$P" "$P.real"; ln -s "$P.real" "$P"; base base_install; base 'base_remove qt games'
is "keys: CRLF, a link, another Back key: all as before" "$(grep . "$P" | sort | cksum) $(readlink "$P") $(find "$P.real" -perm 640)" "$(sort "$W/p" | cksum) $P.real $P.real"; rm "$P" "$P.real"
echo 'back-key = escape' > "$P"; base base_install; base base_install; base 'base_remove qt games'; is "keys: Back was Escape before us, it stays" "$(grep . "$P")" 'back-key = escape'
echo > "$P"; base base_install; echo 'back-key = back' > "$P"; base base_install; base 'base_remove qt games'; is "keys: Back changed by the owner later stays" "$(grep back "$P")" 'back-key = back'
mine > "$P"; base base_install; printf 'bell-character = ignore' >> "$P"; base 'base_remove qt games'
is "keys: a last line without an end is not joined" "$(grep -c '^bell-character = ignore$' "$P") $(grep -c "^extra-keys = \[\['ESC'\]" "$P")" "2 1"
base base_install; echo QIN_SHARED=99 > "$W/u/usr/bin/qin-root.sh"; cp "$P" "$W/p"; base 'base_remove qt games || true'
is "an older copy does not take off what a newer one set up" "$(grep -c 'MISS.*newer' "$W/out") $(cmp "$W/p" "$P" && echo same)" "1 same"; rm "$W/u/usr/bin/qin-root.sh"; base 'base_remove qt games'
# shellcheck disable=SC2016
for c in 'ROOTED=0; may_remove games' 'ROOTED=1; may_remove games' 'ROOTED=0; may_remove qin-none'; do
  : > "$W/u/usr/bin/games"; base "$c"' && echo goes || echo stays'; tail -1 "$W/out"
done > "$W/lost"; rm "$W/u/usr/bin/games"; is "uninstall: what root put there is not taken off half-way without it" "$(tr '\n' ' ' < "$W/lost")" "stays goes goes "
# The games mode is replaced; an older one could not give a setting back
# shellcheck disable=SC2016
printf '#!/bin/sh\nexit "$(cat "$W/off")"\n' > "$W/mode"
older() { echo "$1" > "$W/off"; W=$W bash -c 'MODE=$W/mode; note() { echo "note $*"; }; bad() { echo "bad $*"; }; ok() { echo "ok $*"; }; send_set() { :; }; root() { sh 2>&1; }; to_boot() { :; }; put() { return 1; }
  eval "$(sed -n "/^menu()/,/^}/p" scripts/games.sh)"; menu' | grep -c 'not back yet\|ok games mode'; }
is "games mode: replaced; a setting that is not back is named" "$(older 0) $(older 1)" "1 2"
# One part goes, the other stays without the start screen: `start remove` has taken both marks off.
# shellcheck disable=SC2016
gone() { : > "$W/adb"; base 'adb() { echo "$*" >> "$W/adb"; }; '"$1"; echo "$([ -e "$W/u/usr/bin/qin-root.sh" ] && echo shared) $(grep -c 'rm -f /data/local/tmp/qin-added' "$W/adb")"; }
mine > "$P"; base base_install; : > "$W/u/usr/bin/qt"; : > "$W/u/usr/bin/qin-router"
is "the games go: the router keeps the files it reads, and the list of what was added" "$(gone 'base_remove games qt')" "shared 0"
rm "$W/u/usr/bin/qin-router"; is "the games go, qt alone stays: only the list is kept" "$(gone 'base_remove games qt')" " 0"
rm "$W/u/usr/bin/qt"; base base_install; is "the last part takes all of it" "$(gone 'base_remove games qt')" " 1"
mine > "$P"; stub awk 'exit 1'; base 'base_install || true'; is "keys: settings that cannot be read are not touched" "$(grep -c MISS "$W/out") $(head -5 "$P")" "1 $(mine)"; rm "$W/bin/awk"
# the size of letters: ours only where the owner has not chosen one
mkdir -p "$W/shared_prefs"; X=$W/shared_prefs/com.termux_preferences.xml
fbase() { W=$W bash -c 'U=$W/files; SHARED=.; . scripts/qin-host.sh; U=$W/files; PREFS=$W/shared_prefs/com.termux_preferences.xml; KEEP=$W/fk; termux() { sh 2>&1; }; adb() { echo "$*"; }; '"$1"; }
xml() { printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" '<map>' '    <int name="log_level" value="1" />' "$@" '</map>'; }
xml > "$X"; fbase 'font on' > "$W/out"; is "font: set, Termux closed first" "$(grep -c 'name="fontsize">32</string>' "$X") $(grep -c force-stop "$W/out")" "1 1"
is "font: the second time nothing is closed" "$(fbase 'font on')" ""
fbase 'font off' >/dev/null; is "font: as before" "$(grep -c fontsize "$X") $(grep -c log_level "$X") $(tail -1 "$X")" "0 1 </map>"
xml '    <string name="fontsize">26</string>' > "$X"; cp "$X" "$W/x"; is "font: the owner's size stays" "$(fbase 'font on'; fbase 'font off'; cmp "$X" "$W/x" && echo same)" "same"
rm "$X"; fbase 'font on' >/dev/null; sed 's/>32</>40</' "$X" > "$W/x"; cp "$W/x" "$X"; fbase 'font off'; is "font: changed later by the owner, stays" "$(grep -c '>40<' "$X") $(ls "$W/fk")" "1 "

rm -r "$X" "$W/fk"; fbase 'font on' >/dev/null; sed 's/>32</>18</' "$X" > "$W/x"; cp "$W/x" "$X"; cp "$X" "$W/x1"; fbase 'font on' >/dev/null
is "font: ours made smaller by a pinch is set again, once" "$(grep -c fontsize "$X") $(grep -c '>32<' "$X")" "1 1"
# after a start of the phone, before Termux opens: ours only, and only when it is smaller
mkdir -p "$W/sys" "$W/ct/shared_prefs" "$W/ct/files/home/.config/qin-f22pro"; Y=$W/ct/shared_prefs/com.termux_preferences.xml
# shellcheck disable=SC2016
printf '#!/bin/bash\ncase "$*" in *boot_completed) echo 1;; *ce_available) echo true;; esac\n' > "$W/sys/getprop"
printf '#!/bin/bash\necho "mCurrentFocus com.termux/x"\n' > "$W/sys/dumpsys"; chmod +x "$W/sys/"*
boot() { QIN_SYS=$W/sys QIN_TERMUX=$W/ct sh scripts/qin-start-boot.sh; sed -n 's/.*fontsize">\([0-9]*\)<.*/\1/p' "$Y"; }
stub sleep ''; cp "$W/x1" "$Y"; got=$(boot); : > "$W/ct/files/home/.config/qin-f22pro/font-size"; got="$got $(boot)"; sed 's/>18</>40</' "$W/x1" > "$Y"; got="$got $(boot)"; rm "$W/bin/sleep"
is "font: after a start of the phone ours is back, the owner's stays" "$got $(tail -1 "$Y")" "18 32 40 </map>"

# qin.sh and games.sh read qin-host.sh: a function of the same name would take the place of the one there
names() { grep -oE '^[a-z_]+\(\)' "$1" | sort -u; }
is "no function of qin-host.sh is replaced in qin.sh" "$(comm -12 <(names scripts/qin-host.sh) <(names scripts/qin.sh))" ""
is "nor in games.sh" "$(comm -12 <(names scripts/qin-host.sh) <(names scripts/games.sh))" ""

# shellcheck source=tests/router.sh
. tests/router.sh

# --- the start screen shows what is installed
mkdir "$W/t"; cp scripts/qin-start scripts/qin-root.sh "$W/t/"
stub su 'exit 0'; stub getprop 'echo en-US'; stub am 'exit 0'; stub clear 'exit 0'; stub stty 'echo 40 40'
start() { rm -f "$W/bin/games" "$W/bin/qt" "$W/bin/qin-remote" "$W/bin/qin-usb" "$W/bin/qin-router"; for x in "$@"; do stub "$x" 'exit 0'; done; printf '%s' 9 | QT_LANG=en QIN_START_WAIT=1 bash "$W/t/qin-start" 2>/dev/null | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' | sed -n 's/^ *\([1-7]\)  \(.*[^ ]\) *$/\1 \2/p' | sort -u | tr '\n' ','; }
is "start: both" "$(start games qt)" "1 Games,2 Tools,3 Plain Android,4 Command line,"
is "start: games only" "$(start games)" "1 Games,2 Plain Android,3 Command line,"
is "start: tools only" "$(start qt)" "1 Tools,2 Plain Android,3 Command line,"
is "start: with the remote" "$(start games qt qin-remote)" "1 Games,2 Tools,3 Remote,4 Plain Android,5 Command line,"; rm "$W/bin/qin-remote"
is "start: with the USB stick" "$(start games qt qin-remote qin-usb)" "1 Games,2 Tools,3 Remote,4 USB stick,5 Plain Android,6 Command line,"
is "start: with the Wi-Fi router" "$(start games qt qin-remote qin-usb qin-router)" "1 Games,2 Tools,3 Remote,4 USB stick,5 Wi-Fi router,6 Plain Android,7 Command line,"; rm "$W/bin/qin-remote" "$W/bin/qin-usb" "$W/bin/qin-router"
start_rows() { stub stty "echo $1 40"; for x in games qt; do stub $x 'exit 0'; done; printf '%s' 9 | QT_LANG=en QIN_START_WAIT=1 bash "$W/t/qin-start" 2>/dev/null | sed $'s/\033\\[?25l/\\\n@/g' | sed -n '/^@/,/arrows and OK/p' | awk '/^@/ {n=0} {n++} END {print n}'; }
is "start: the list fits also above the keyboard" "$(start_rows 22) $(start_rows 8)" "12 7"; stub stty 'echo 40 40'

# --- the USB stick: a phone of folders and stubs, with the real lock and the real watch
export UR=$W/usb; UG=$UR/config/usb_gadget/g1; UL=$UG/functions/mass_storage.usb0/lun.0; UI=$UR/data/adb/qin-usb/stick.img; UM=$UR/data/media/0/USB
mkdir -p "$UL" "$UG/configs/b.1" "$UR/data/adb/qin-usb" "$UM" "$UR/proc" "$UR/sys/class/udc/musb-hdrc" "$UR/sys/power" "$UR/sys/class/power_supply/usb"
# shellcheck disable=SC2016
stub getprop 'case $1 in sys.usb.config) echo "${USBCFG:-atm_gs0gs3}";; *controller) echo musb-hdrc;; *boot_completed) echo 1;; *ce_available) echo true;; esac'
# init of the phone: at clear=1 it builds the usual USB again
# shellcheck disable=SC2016
stub setprop 'echo "$*" >> "$UR/props"; [ "$2" != 1 ] || { ln -s x/ffs.mtp "$UR/config/usb_gadget/g1/configs/b.1/f1"; echo musb-hdrc > "$UR/config/usb_gadget/g1/UDC"; }'
# shellcheck disable=SC2016
stub losetup 'case $1 in -j) cat "$UR/loop" 2>/dev/null;; -d) [ -e "$UR/held" ] || rm -f "$UR/loop";; *) echo "/dev/block/loop29p1: $4" > "$UR/loop"; echo "/dev/block/loop29: $4" >> "$UR/loop"; echo /dev/block/loop29;; esac'
# shellcheck disable=SC2016
stub fsck_msdos 'exit "$(cat "$UR/fsck" 2>/dev/null || echo 0)"'
# shellcheck disable=SC2016
stub mount '[ ! -e "$UR/bad" ] || exit 1; [ -d "$6" ] || exit 1; [ -z "$(cat "$UR/config/usb_gadget/g1/functions/mass_storage.usb0/lun.0/file")" ] || echo BOTH >> "$UR/both"; echo "$5 $6 vfat $4 0 0" > "$UR/proc/mounts"'
# shellcheck disable=SC2016
stub umount '[ ! -e "$UR/open" ] || exit 1; : > "$UR/proc/mounts"; [ -e "$UR/held" ] || rm -f "$UR/loop"'
stub flock "exec python3 -c 'import fcntl, sys; fcntl.flock(int(sys.argv[1]), fcntl.LOCK_EX)' \"\$1\""
# shellcheck disable=SC2016
stub setsid 'exec "$@"'
usb() { QIN_USB_ROOT=$UR bash scripts/qin-usb.sh "$@"; }
usb_new() { rm -rf "$UR/loop" "$UR/held" "$UR/open" "$UR/bad" "$UR/fsck" "$UR/data/adb/qin-usb/on" "$UG"/configs/b.1/f*; : > "$UR/proc/mounts"; : > "$UL/file"; echo 0x2026 > "$UG/idProduct"; echo musb-hdrc > "$UG/UDC"
  ln -s x/ffs.mtp "$UG/configs/b.1/f1"; echo configured > "$UR/sys/class/udc/musb-hdrc/state"; echo 1 > "$UR/sys/class/power_supply/usb/online"; }
links() { for l in "$UG"/configs/b.1/f*; do printf '%s ' "$(basename "$(readlink "$l")")"; done; }
# soon COMMAND... — waits up to 12 seconds for it to come true
soon() { for _ in $(seq 60); do ! "$@" || { echo yes; return; }; sleep 0.2; done; echo no; }
back() { [ ! -e "$UR/data/adb/qin-usb/on" ] && [ "$(links)" = "ffs.mtp " ] && grep -q " $UM " "$UR/proc/mounts"; }
usb_new; is "usb: no disk yet" "$(usb status)" none
: > "$UI"; usb boot; is "usb: after a start the phone has the disk" "$(usb status | cut -d' ' -f1)" phone
usb on; is "usb: given: alone on the bus, writable, not on the phone" "$(links)$(cat "$UL/ro") $(cat "$UL/file") $(grep -c . "$UR/proc/mounts") $(usb status)" "mass_storage.usb0 0 $UI 0 computer"
: > "$UL/file"; is "usb: ejected on the computer: it comes back by itself" "$(soon back)" yes
usb on; usb off; is "usb: switched off" "$(back && echo back) $(cat "$UL/file")" "back "
usb on; sleep 2; echo 0 > "$UR/sys/class/power_supply/usb/online"; echo 'not attached' > "$UR/sys/class/udc/musb-hdrc/state"
is "usb: the cable is pulled: it comes back by itself" "$(soon back)" yes
usb_new; echo 'not attached' > "$UR/sys/class/udc/musb-hdrc/state"; usb on; is "usb: no computer yet" "$(usb status)" waiting; usb off
usb on; usb leave; is "usb: left before a computer came: switched off" "$(back && echo back)" back
usb on; echo configured > "$UR/sys/class/udc/musb-hdrc/state"; usb leave; is "usb: left when a computer has just come: it keeps the disk" "$(usb status)" computer; usb off
usb on; rmdir "$UM"; usb off; is "usb: the folder was deleted meanwhile: made again" "$(back && echo back)" back
usb on; : > "$UR/bad"; is "usb: formatted so that the phone cannot read it: still switched off" "$(usb off && echo off) $(links)$(cat "$UL/file") $(usb status) $(usb off && echo off)" "off ffs.mtp  unread off"
# A set of functions that init does not know, and a bus that does not come up. Without the waits: a sleep of its own.
usb_new; mkdir "$W/fast"; printf '#!/bin/sh\n' > "$W/fast/sleep"; chmod +x "$W/fast/sleep"; export USBCFG=mtp,adb
bus_dead() { echo > "$UG/UDC"; chmod 444 "$UG/UDC"; PATH=$W/fast:$PATH usb off; chmod 644 "$UG/UDC"; }
usb on; is "usb: the usual USB does not come up: said" "$(bus_dead) $(usb status)" "the usual USB did not come back nousb"
usb off; is "usb: the next time it does" "$(back && echo back) $(cat "$UG/idProduct" "$UG/UDC" | tr '\n' ' ')$(usb status | cut -d' ' -f1)" "back 0x2026 musb-hdrc phone"
usb on; bus_dead >/dev/null; usb on; is "usb: or the disk is given again first" "$(usb status)" computer; usb off; is "usb: and the usual USB is still known" "$(back && echo back)" back; unset USBCFG
usb_new; usb boot; : > "$UR/open"; is "usb: a file open on the phone: not given" "$(usb on) $(links)$(cat "$UL/file")" "busy ffs.mtp "
usb_new; usb boot; : > "$UR/held"; is "usb: held in a view of its own: not given" "$(usb on) $(links)$(cat "$UL/file")" "busy ffs.mtp "
usb_new; echo 8 > "$UR/fsck"; usb boot; is "usb: a disk that the check could not repair is only read" "$(grep -c ' ro,' "$UR/proc/mounts")" 1
usb_new; echo "$UI" > "$UL/file"; is "usb: the phone does not touch what the computer has" "$(usb boot) $(grep -c . "$UR/proc/mounts")" "the computer still has the disk 0"
is "usb: no second disk over the first" "$(usb make 4)" "there is a disk already"
usb_new; mkdir "$UR/data/media/0/ISO"; : > "$UR/data/media/0/ISO/a b.iso"; usb on "$(usb images)"
is "usb: an image without a boot sector is a CD, read-only" "$(cat "$UL/cdrom")$(cat "$UL/ro") $(basename "$(cat "$UL/file")")" "11 a b.iso"; usb off
{ head -c 510 /dev/zero; printf '\125\252'; } > "$UR/data/media/0/ISO/a b.iso"; usb on "$(usb images)"
is "usb: one with a boot sector is a disk, read-only" "$(cat "$UL/cdrom")$(cat "$UL/ro")" 01; usb off
is "usb: after it the disk is writable again" "$(cat "$UL/cdrom")$(cat "$UL/ro")" 00
is "usb: in all of this both sides never had the disk" "$([ -e "$UR/both" ] || echo never)" never

# --- digits held down on the home screen
H=$W/hold; mkdir -p "$H/sys" "$H/t/files/usr/bin"; echo 0 > "$H/torch"; : > "$H/t/files/usr/bin/qin-router"; chmod +x "$H/t/files/usr/bin/qin-router"
# shellcheck disable=SC2016
printf '#!/bin/bash\necho "  mCurrentFocus=Window{1 u0 $(cat %s)/x.Y}"\n' "$H/front" > "$H/sys/dumpsys"
for x in am cmd input; do printf '#!/bin/bash\necho "%s $*" >> %s\n' "$x" "$H/did" > "$H/sys/$x"; done
printf '#!/bin/bash\nexit 1\n' | tee "$H/sys/pkill" > "$H/sys/pgrep"; echo 'case $* in *resolve-activity*) echo android/com.android.internal.app.ResolverActivity;; *query-activities*) echo "    org.example.app/.Main";; esac' >> "$H/sys/cmd"; printf '#!/bin/bash\necho ru-RU\n' > "$H/sys/getprop"
chmod +x "$H/sys/"*; mkdir -p "$H/t/files/home"; for x in games qt; do cp "$H/t/files/usr/bin/qin-router" "$H/t/files/usr/bin/$x"; done
# hold KEY SECONDS — the key goes down and up; the dialer comes when it is let go, as on the phone
hold() {
  : > "$H/did"; echo "${AT:-com.android.launcher3}" > "$H/front"
  { echo "EV_KEY KEY_$1 DOWN"; echo "EV_SYN SYN_REPORT 00000000"; [ -z "$CALL" ] || { sleep 0.5; echo "$CALL" > "$H/front"; }; sleep "$2"; echo com.google.android.dialer > "$H/front"; echo "EV_KEY KEY_$1 UP"; } |
    QIN_ONCE=1 QIN_HOLD=1 QIN_SYS=$H/sys QIN_TORCH=$H/torch QIN_KEYS=$H/keys QIN_TERMUX=$H/t bash scripts/qin-keys.sh
}
hold 1 0.1; is "keys: a short press is the phone's own" "$(cat "$H/torch" "$H/did")" 0
hold 1 2; got=$(cat "$H/torch"); is "keys: 1 held: the torch, then home from the dialer" "$got $(grep -c 'input keyevent 3' "$H/did")" "255 1"
hold 1 2; is "keys: 1 held again: the torch is off" "$(cat "$H/torch")" 0
AT=com.google.android.dialer hold 1 2; is "keys: not on the home screen: nothing" "$(cat "$H/torch" "$H/did")" 0
CALL=com.google.android.dialer hold 1 2; is "keys: a call came while it was held: nothing" "$(cat "$H/torch" "$H/did")" 0
hold 3 2; is "keys: 3 held: the router in a window of its own, called forward" "$(grep -c 'startservice.*QT_LANG=ru,.*usr/bin/qin-router ' "$H/did") $(tail -1 "$H/did")" "1 am start -n com.termux/.app.TermuxActivity"
hold 2 2; is "keys: a command that is not installed opens nothing" "$(grep -c '^am' "$H/did")" 0
printf '%s\n' '1 -' '5 org.example.app' '3 torch' > "$H/keys"
hold 1 2; got=$(cat "$H/torch" "$H/did"); hold 5 2; is "keys: the owner's file: a digit off, an app" "$got $(grep -c 'am start .*LAUNCHER -n org.example.app/.Main' "$H/did")" "0 1"
hold 3 2; is "keys: the owner's file wins over ours" "$(cat "$H/torch")" 255
printf '%s\n' '4 qt' '5 games' > "$H/keys"; echo "export QT_LANG='en'" > "$H/t/files/home/.bashrc"; printf '#!/bin/bash\n' | tee "$H/sys/pkill" > "$H/sys/pgrep"
hold 4 2; is "keys: tools that are open open again, in the language of ~/.bashrc" "$(grep -c 'startservice.*QT_LANG=en,.*usr/bin/qt ' "$H/did")" 1
hold 5 2; is "keys: the menu of games that is open is only shown" "$(grep -c startservice "$H/did") $(tail -1 "$H/did")" "0 am start -n com.termux/.app.TermuxActivity"; rm -r "$H"

# uninstall: it speaks of the folder USB only while the disk is there; the second run knows no more than that
gone() { sed -n '/^F=.*qin-usb.sh; D=/,/^EOF/p' scripts/qin.sh | sed "\$d; s#^F=.*#F=$W/gone/f; D=$W/gone/d; M=$W/gone/m#" | sh; }
mkdir -p "$W/gone/d"; : > "$W/gone/d/stick.img"; echo exit > "$W/gone/f"; echo 'loop /data/media/0/USB vfat' > "$W/gone/m"
is "uninstall: the disk is in the folder USB" "$(gone)" disk
: > "$W/gone/m"; echo exit > "$W/gone/f"; is "uninstall: the phone cannot read the disk, and again without the script" "$(gone) $(gone) $(ls "$W/gone/d")" "away away stick.img"
rm "$W/gone/d/stick.img"; is "uninstall: there was no disk" "$(gone) $(ls "$W/gone")" "gone m"
gone_r() { sed -n '/^F=.*qin-router.sh; D=/,/^EOF/p' scripts/qin.sh | sed "\$d; s#^F=.*#F=$W/gone/r; D=$W/gone/rd#" | sh; }
mkdir -p "$W/gone/rd"; : > "$W/gone/rd/on"; echo "rm $W/gone/rd/on; echo off >> $W/gone/said" > "$W/gone/r"
is "uninstall: a router that is on is switched off, then taken away" "$(gone_r) $(cat "$W/gone/said") $([ -e "$W/gone/r" ] || [ -e "$W/gone/rd" ] || echo nothing)" "gone off nothing"
mkdir "$W/gone/rd"; : > "$W/gone/rd/on"; echo 'exit 1' > "$W/gone/r"
is "uninstall: one that does not switch off is left, and said" "$(gone_r) $([ -f "$W/gone/r" ] && echo left)" "it did not switch off left"
# Tailscale for the router: a copy of the installer with another SHA-256, and a phone that keeps its files here
H=$W/home; mkdir -p "$H"/{repo,adb/service.d,tmp,ts/t}; cp -R scripts config "$H/repo/"; echo cli > "$H/ts/t/tailscale"; echo daemon > "$H/ts/t/tailscaled"; tar czf "$H/ts.tgz" -C "$H/ts" t
sed "s/^TS_SUM=.*/TS_SUM=$({ sha256sum "$H/ts.tgz" 2>/dev/null || shasum -a 256 "$H/ts.tgz"; } | cut -d' ' -f1)/" scripts/qin.sh > "$H/repo/scripts/qin.sh"
stub curl "while [ \$# -gt 0 ]; do [ \"\$1\" != -o ] || o=\$2; shift; done; echo got >> $H/did; cp $H/ts.tgz \"\$o\""
stub adb "H=$H; case \"\$*\" in devices) printf 'List\nx\tdevice\n';; *product.model) echo F22Pro;; *version.sdk) echo 31;; *'command -v su'*) echo yes;; push*) cp \"\$2\" \"\$3\" \$H/tmp/; [ ! -e \$H/torn ] || echo x >> \$H/tmp/tailscaled;;
  'shell su') { echo 'id() { echo 0; }'; sed \"s#/data/adb#\$H/adb#g; s#/data/local/tmp#\$H/tmp#g\"; } | sh;; \"shell su -c\"*) echo \"\$*\" >> \$H/did; echo https://login.example/a/1; [ ! -e \$H/refused ];; esac"
at_home() { : > "$H/did"; bash "$H/repo/scripts/qin.sh" home "$@" > "$H/out" 2>&1; echo "$?"; }
is "qin.sh home: no router on the phone: said, nothing is downloaded" "$(at_home) $(grep -c 'run install.sh first' "$H/out") $(cat "$H/did")" "1 1 "
: > "$H/adb/service.d/qin-router.sh"; : > "$H/torn"
is "qin.sh home: a program that did not arrive whole is not used, and nobody is asked to sign in" "$(at_home) $(cat "$H/did") $(ls "$H/adb/qin-router/home")" "1 got "
rm "$H/torn"; is "qin.sh home: Tailscale goes onto the phone, the link is shown, the key's end is mentioned" "$(at_home nas --open 8096,8123) $(cat "$H/did") $(cat "$H"/adb/qin-router/home/{tailscale,tailscaled} | tr '\n' ' ')$(ls "$H/tmp") $(grep -c 'https://login.example\|Disable key expiry' "$H/out")" "0 got
shell su -c 'sh /data/adb/service.d/qin-router.sh login nas 8096,8123' cli daemon  2"
is "qin.sh home: again: nothing is downloaded, the computer is found by itself" "$(at_home) $(cat "$H/did")" "0 shell su -c 'sh /data/adb/service.d/qin-router.sh login - '"
: > "$H/refused"; is "qin.sh home: no sign-in: failed, no talk of the key" "$(at_home) $(grep -c 'Disable key' "$H/out")" "1 0"
is "qin.sh home: a word that would be a command on the phone is refused" "$(at_home 'x;id') $(at_home --open '1 2') $(cat "$H/did")" "1 1 "

# --- its screen: opened, it gives the disk; the first line of a computer that works is not the one that cuts it off
cp scripts/qin-usb "$W/t/"
# shellcheck disable=SC2016
stub su 'exec bash "$@"'
# shellcheck disable=SC2016
stub getprop 'case $1 in sys.usb.config) echo atm_gs0gs3;; *controller) echo musb-hdrc;; *boot_completed) echo 1;; *ce_available) echo true;; *locale) echo en-US;; esac'
mkdir "$W/rootsh"; printf '#!/bin/bash\nexec bash "$@"\n' > "$W/rootsh/sh"; chmod +x "$W/rootsh/sh"
screen() { printf '%s' "$@" | QIN_SYS=$W/rootsh QIN_USB_ROOT=$UR QIN_USB=$PWD/scripts/qin-usb.sh QT_LANG=${L:-en} bash "$W/t/qin-usb" 2>/dev/null | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g'; }
usb_new; usb boot
is "qin-usb: opened, the computer has the disk; OK leaves it there" "$(screen $'\n' | grep -c 'The computer has the disk') $(usb status)" "1 computer"
screen 2 >/dev/null; is "qin-usb: 2 takes it back" "$(back && echo back)" back
echo 'not attached' > "$UR/sys/class/udc/musb-hdrc/state"; screen $'\n' >/dev/null; is "qin-usb: OK pressed twice before the computer came leaves it on" "$(usb status)" waiting
usb off; screen 0 >/dev/null; is "qin-usb: Exit before the computer came switches it off" "$(back && echo back)" back
usb_new; mv "$UI" "$UI.away"; is "qin-usb: a boot image can be given without a disk" "$(screen 0 | grep -o 'Boot image' | sort -u)" "Boot image"; mv "$UI.away" "$UI"
is "qin-usb: lines fit big letters" "$(for l in en ru; do QT_LANG=$l LC_ALL=en_US.UTF-8 bash -c 'getprop() { :; }; . <(sed -n "/^TITLE/,/;;$/p" scripts/qin-usb | sed "s/^case.*/case \$QT_LANG in ru*)/; \$s/\$/ esac/"); for v in NEW NO_ROOM WAITING COMPUTER PHONE UNREAD GIVE TAKE FORCE BOOT KEEP NO_ROOT NO_FILE BUSY FOLDER NO_USB AGAIN; do printf "%s\n" "${!v}"; done | while IFS= read -r x; do [ ${#x} -le 32 ] || echo "$x"; done'; done)" ""
stub su 'exit 0'; stub getprop 'echo en-US'

# --- qt: driven key by key, as from the phone. UP, DOWN, ESC: what its arrows and Back send.
UP=$'\033[A'; DOWN=$'\033[B'; ESC=$'\033'
stub clear ''; stub timeout 'shift; exec "$@"'
stub ip 'echo "1.1.1.1 via 192.168.7.1 dev wlan0 table 1021 src 192.168.7.20 uid 1"'
# shellcheck disable=SC2016
stub ping 'for a in "$@"; do :; done; echo "PING $a (${a/router.lan/192.168.7.1}) 56 data bytes"; echo "rtt min/avg/max/mdev = 1.0/12.4/20/3 ms"'
# shellcheck disable=SC2016
stub traceroute 'for a in "$@"; do :; done; echo "traceroute to $a"; echo " 1  hop-to-$a"'
# shellcheck disable=SC2016
command -v sha256sum >/dev/null || stub sha256sum '[ "$1" != -- ] || shift; shasum -a 256 "$@"'
# shellcheck disable=SC2016
command -v md5sum >/dev/null || stub md5sum '[ "$1" != -- ] || shift; md5 -r "$@"'
mkdir -p "$W/files/Download/sub"; echo '{"b":[1]}' > "$W/files/Download/a.json"; printf hello > "$W/files/top.txt"
qt() { printf '%s' "$@" | QT_IP=${NETIP:-$W/bin/ip} QT_FILES=$W/files QT_LANG=en bash scripts/qt 2>&1 | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g'; }
has() { grep -c -- "$1"; }
# both RIGHT WRONG — how many lines have the right answer, and how many the wrong one
both() { local o; o=$(cat); echo "$(has "$1" <<< "$o") $(has "$2" <<< "$o")"; }
tool() { qt "$1" $'\n0' | has '^== Device'; }
is "qt: 9, w, ww, ьь open the same item, in any locale" "$(tool 9)$(tool w)$(tool ww)$(LC_ALL=C tool ьь)$(LC_ALL=en_US.UTF-8 tool ьь)" 11111
is "qt: arrows and OK open an item; up from the first line is the last, Exit" "$(qt "$DOWN$DOWN$DOWN$DOWN$DOWN$DOWN$DOWN$DOWN" $'\n\n0' | has '^== Device') $(qt "$UP" $'\n9' | has '^==')" "1 0"
is "qt: the list opens where it was left" "$(qt 8 "$ESC" $'\n' "$DOWN" $'\n\n0' | has '^== Device')" 1
# shellcheck disable=SC2016
is "qt: lines of the lists fit big letters" "$(for l in en ru; do QT_LANG=$l LC_ALL=en_US.UTF-8 bash -c '. <(sed "/^# ---- The keys/,\$d" scripts/qt); for m in "${MENU[@]}"; do [ ${#m} -le 29 ] || echo "$m"; done'; done)" ""
decode() { qt 7 "$1" $'SGk=\n\n0' | has '^Hi$'; }
is "qt: Base64, 2 decodes, also as a letter of T9; 1 does not" "$(decode 2)$(decode a)$(LC_ALL=C decode а)$(decode 1)$(decode ,)" 11100
is "qt: Base64, not Base64: said" "$(qt 72 $'%%\n\n0' | has 'not Base64')" 1
is "qt: a space or a comma in an address is a dot, never two" "$(qt 4 $'1 1,1  1\n\n0' | has 'hop-to-1\.1\.1\.1$')" 1
is "qt: a name is looked up by the phone's DNS" "$(qt 4 $'router.lan\n\n0' | has 'hop-to-192\.168\.7\.1$')" 1
is "qt: the network without a question: phone, router, internet" "$(qt $'1\n0' | grep -cE '^(this phone: 192.168.7.20|router 192.168.7.1: 12 ms|internet .*: 12 ms)$')" 3
stub mobile 'echo "1.1.1.1 dev rmnet0 table 1 src 10.0.0.5 uid 1"'
is "qt: scan does not offer the network of a mobile operator" "$(NETIP=$W/bin/mobile qt 5 "$ESC$ESC" | both 'Any address' 'this one')" "1 0"
# A network of its own, with no way out: "ip route get" finds nothing, the route of the link is there.
# shellcheck disable=SC2016
stub island 'case $2 in show) echo "192.168.7.0/24 dev wlan0 proto kernel src 192.168.7.20";; *) exit 2;; esac'
is "qt: a network without the Internet is still a network" "$(NETIP=$W/bin/island qt 5 "$ESC$ESC" | both '192.168.7.0/24' 'No network')" "1 0"
stub nonet ''; is "qt: no network is said at once, by each item" "$(for i in 1 2 3 4 5; do NETIP=$W/bin/nonet qt $i $'\n0' | has 'No network'; done | tr '\n' ' ')" "1 1 1 1 1 "
stub dig "echo ';; ->>HEADER<<- opcode: QUERY, status: NXDOMAIN, id: 1'"; is "qt: DNS, no such name" "$(qt 2 $'no.example\n\n0' | has 'no such name: no.example')" 1
: > "$W/digs"; stub dig "echo x >> $W/digs; exit 9"; is "qt: DNS does not answer: asked once" "$(qt 2 $'a.example\n\n0' | has 'did not answer') $(grep -c x "$W/digs")" "1 1"
stub dig "echo ';; ->>HEADER<<- opcode: QUERY, status: SERVFAIL, id: 1'"
is "qt: DNS, a failure of the server is not an empty name" "$(qt 2 $'a.example\n\n0' | both 'no result for: A (SERVFAIL)' 'has no A')" "1 0"
# shellcheck disable=SC2016
stub dig 'case $* in *"-t A") printf ";; opcode: QUERY, status: NOERROR, id: 1\n\na.example.\t60\tIN\tA\t192.0.2.1\n";; *"-t MX") exit 9;; *) echo ";; opcode: QUERY, status: NOERROR, id: 1";; esac'
is "qt: DNS, records and what was not received" "$(qt 2 $'a.example\n\n0' | grep -cxE '\-\- A|192.0.2.1|no result for: MX')" 3
stub traceroute 'echo "traceroute: no way" >&2; exit 1'
is "qt: a route that failed says why" "$(qt 4 $'1.1.1.1\n\n0' | has 'traceroute: no way')" 1
# a tool that failed is read before the menu comes, a question left with Back or empty is not
is "qt: Enter is asked for only when there is something to read" "$(for a in $'a.example\n\n0' $'\n0' "$ESC$ESC"; do qt 2 "$a" | has 'go on'; done | tr '\n' ' ')" "1 0 0 "
# shellcheck disable=SC2016
stub nmap 'case $* in *-sn*) printf "Nmap scan report for 192.168.7.1\nHost is up\nNmap scan report for 192.168.7.9\nHost is up\n";; *) printf "Host is up\n22/tcp open ssh-of-$4$5\n";; esac'
is "qt: scan, this network, ports of the chosen host" "$(qt $'5\n' "$DOWN" $'\n\n' "$ESC" $'\n0' | grep -oE '192.168.7.1  router|^22/tcp.*7.9' | sort -u | tr '\n' ',')" "192.168.7.1  router,22/tcp open ssh-of-25s192.168.7.9,"
stub nmap 'printf "Nmap scan report for 192.168.7.1\nHost is up\nSkipping host 192.168.7.1 due to host timeout\n"'
is "qt: a host too slow for nmap is not one without open ports" "$(qt $'5\n\n\n' "$ESC" $'\n0' | both 'ports not checked' 'no open ports')" "1 0"
tls() { stub curl "echo why-$1 >&2; exit $1"; qt 3 $'a.example\n\n0' | both "why-$1" 'certificate is not'; }
is "qt: a broken connection is not a bad certificate" "$(tls 35), $(tls 60)" "1 0, 0 1"
stub nmap 'exit 1'; is "qt: scan failed: no empty list" "$(qt $'5\n\n0' | has 'no result')" 1
is "qt: hash of a file from the list, a folder up with Back" "$(qt 6 "$ESC" $'\n' "$DOWN" $'\n\n0' | tr -d ' \n' | has "$(printf hello | sha256sum | cut -c1-64)")" 1
is "qt: JSON from a file and as text, in one line or several" "$(qt 81 "$DOWN" $'\n\n0' | has '^  "b": \[$')$(qt 82 $'{"c":1}\n\n0' | has '^  "c": 1$')$(qt 82 $'{\n"d":1\n}\n\n0' | has '^  "d": 1$')" 111
is "qt: not JSON: said, and out of it with an empty line" "$(qt 82 $'{x\n\n\n0' | has 'not JSON')" 1

# in a real terminal: Back stops a program that works too long, long text goes by pages
if command -v python3 >/dev/null; then
  rm "$W/bin/stty"; stub traceroute 'echo traceroute to x; echo first-hop; sleep 30; echo never'
  seq 90 | sed 's/.*/"n&"/' | tr '\n' ',' | sed 's/^/[/; s/,$/]/' > "$W/files/Download/a.json"
  cat > "$W/pty.drive" <<'PY'
import fcntl, os, pty, re, select, struct, sys, termios, time
pid, fd = pty.fork()
if not pid:
    os.execvp("bash", ["bash", "scripts/qt"])
fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 22, 33, 0, 0))
seen, start = b"", time.time()
def until(want):
    global seen
    end = time.time() + 12
    while want.encode() not in seen and time.time() < end:
        if select.select([fd], [], [], 0.2)[0]:
            try: seen += os.read(fd, 65536)
            except OSError: break
    ok = want.encode() in seen
    seen = b""
    return ok
out = []
for want, keys in zip(sys.argv[1::2], sys.argv[2::2]):
    out.append("1" if until(want) else "0")
    time.sleep(0.3); os.write(fd, keys.encode())
print("".join(out), "in time" if time.time() - start < 25 else "late")
os.close(fd)
PY
  term() { TERM=xterm QT_IP=$W/bin/ip QT_FILES=$W/files QT_LANG=en python3 "$W/pty.drive" "$@"; }
  is "qt: Back stops a slow program" "$(term Exit 4 'IP):' $'1.1.1.1\r' first-hop "$ESC" Exit 0)" "1111 in time"
  is "qt: started without root from the start screen, an answer is not lost" "$(QIN_ROOT=1 term Exit 4 'IP):' $'1.1.1.1\r' first-hop "$ESC" Exit 0)" "1111 in time"
  is "qt: long text by pages" "$(term Exit 8 'paste text' 1 a.json "$DOWN"$'\r' '21/92' "$DOWN" '42/92' "$ESC" Exit 0)" "111111 in time"
fi

# --- qin-remote: the keypad of the phone in, IR codes out. It needs the bash of the phone, not the old one of a Mac.
if [ "${BASH_VERSINFO[0]}" -lt 5 ]; then echo "skip  remote: bash ${BASH_VERSION%%(*} is too old for it"; else
S=$W/sys; mkdir -p "$S" "$W/input/event3/device" "$W/home"; echo mtk-kpd > "$W/input/event3/device/name"; echo /top-app > "$W/cpuset"
for x in cat grep sh kill sleep; do ln -s "$(type -P $x)" "$S/$x"; done
cat > "$S/service" <<'EOF'
#!/bin/bash
echo "$*" >> "$SENT"; echo "Result: Parcel(00000000    )"
EOF
printf '#!/bin/bash\necho 1\n' > "$S/pidof"
# The keys of a test: NAME is pressed and let go, +NAME is held for a second, -NAME is pressed with another app in front.
cat > "$S/getevent" <<'EOF'
#!/bin/bash
echo "$*" >> "$SENT.device"; sleep 0.3
for k in $PRESS; do
  case $k in -*) sleep 1; echo /foreground > "$CPUSET_FILE";; esac
  echo "EV_KEY       KEY_${k#[+-]}             DOWN"; echo 'EV_SYN       SYN_REPORT           00000000'
  case $k in +*) sleep 1;; -*) sleep 0.5; echo /top-app > "$CPUSET_FILE";; esac
  echo "EV_KEY       KEY_${k#[+-]}             UP"; echo 'EV_SYN       SYN_REPORT           00000000'
done
exec sleep 297   # the real one never ends by itself
EOF
chmod +x "$S/service" "$S/pidof" "$S/getevent"
# shellcheck disable=SC2016
jq -n 'def b($n): {image: $n, isImage: false}; def tv($base): [["UP","DOWN","LEFT","RIGHT","OK","BACK","POWER","MUTE","VOL+","VOL-"] | to_entries[] | b(.value) + {code: ($base + .key + 1)}];
  def sony($p; $a; $c): {protocol: "sony\($p)", protocolParams: {address: $a, command: $c}};
  def bits: explode | map(if . > 64 then . - 55 else . - 48 end | [8,4,2,1][] as $m | (. / $m | floor) % 2);
  def midea($h): ($h | bits) as $b | [4500, 4300, ($b[] | 600, (if . == 1 then 1550 else 470 end)), 600, 5100, 4450, 4300, ($b[] | 600, (if . == 0 then 1550 else 470 end)), 600] | map(tostring) | join(" ");
  [{name: "One key", buttons: [b("POWER") + {code: 1}]}, {name: "Another protocol", buttons: [tv(0)[] + {protocol: "rc5"}]},
   {name: "TCL", buttons: tv(16580608)}, {name: "LG", buttons: tv(551485440)},
   {name: "Air", buttons: [b("TEMP+") + {rawData: "4500 4200 600", frequency: 38000}, b("TEMP-") + {rawData: "4500 4200 700", frequency: null}, b("Fan_Speed") + {protocol: "nec", protocolParams: {hex: "80FF708F"}}]},
   {name: "Sony", buttons: [b("POWER") + sony(15; "30"; "15"), b("Vol_up") + sony(15; "30"; "12"), b("VOL-") + sony(15; "30"; "13"), b("TV") + sony(15; "30"; "6A"), b("GAME") + sony(15; "30"; "7C"), b("BD/DVD") + sony(20; "0510"; "16")]},
   {name: "Midea", buttons: [["TEMP+","A18849FFFF5B"], ["TEMP-","A18848FFFF5A"], ["POWER","A10846FFFFD0"], ["MODE","A18148FFFF57"], ["Fan_Speed","A19047FFFF49"], ["SWING","A201FFFFFF7C"], ["Sleep","A1E047FFFF29"] | b(.[0]) + {rawData: midea(.[1]), frequency: 38000}]},
   {name: "Midea", buttons: [["POWER","80FF48B7"], ["TEMP+","80FF58A7"], ["TEMP-","80FFC837"], ["TIMER","80FFD827"]] | map(b(.[0]) + {protocol: "nec", protocolParams: {hex: .[1]}})},
   {name: "Long", buttons: [b("POWER") + {code: 2, note: ("x" * 200000)}]}]' > "$W/remotes.json"
# decode — what was sent: the bits of a NEC frame, address and command of a Sony one with the number of frames, or the wave as it is.
decode() { awk '{gsub(/ i32/, ""); if ($1" "$2" "$3 != "call consumer_ir 2" || NF != $7 + 7) {print "bad:" $0; next}
  if ($6 == 38000 && $7 == 67 && $8 == 9000 && $9 == 4500) {h=""; for (i=10; i<74; i+=8) {n=0; for (j=i; j<i+8; j+=2) n = n*2 + ($(j+1) > 1000); h = h sprintf("%X", n)} print h; next}
  if ($6 == 40000 && $8 == 2400) {bits=($7+1)/6-1; len=2*bits+2; c=0; a=0; same=1; t=0
    for (b=0; b<bits; b++) {v = $(9+2*b+1) > 1000; if (b < 7) c += v*2^b; else a += v*2^(b-7)}
    for (i=8; i<8+len; i++) {t += $i; if ($i != $(i+len) || (i < 7+len && $i != $(i+2*len))) same=0}
    printf "sony%d:%X:%02X:%s:%d\n", bits, a, c, same ? "x3" : "differ", t; next}
  if ($6 == 38000 && $7 == 199 && $8 == 4400) {h=""; same=1; for (i=0; i<48; i+=8) {n=0; for (j=i; j<i+8; j++) {v = $(11+2*j) > 1000; n = n*2 + v; if (v == ($(111+2*j) > 1000)) same=0}
    h = h sprintf("%02X", n)} print "midea:" h (same ? "" : ":differ"); next}
  $1=$2=$3=$4=$5=""; sub(/^ */, ""); gsub(/ /, ","); print}' "$1" | tr '\n' ' '; }
# shellcheck disable=SC2016
remote() { : > "$W/sent"; stub su 'shift; exec sh -c "$1"'
  PRESS="$1 0" SENT=$W/sent CPUSET_FILE=$W/cpuset QIN_ROOT='' QIN_SYS=$S QIN_SCREEN=/dev/null QIN_INPUT=$W/input QIN_CPUSET=$W/cpuset \
    QIN_IR_APP=${2:-$W/remotes.json} QIN_IR_LAST=$W/home/remote QT_LANG=${3:-en} bash scripts/qin-remote < /dev/null > "$W/screen" 2>&1; decode "$W/sent"; }
is "remote: the first time a list, by a digit" "$(remote '1 UP DOWN LEFT RIGHT OK SELECT BACK NUMERIC_POUND NUMERIC_STAR 1 3')" "00FD0001 00FD0002 00FD0003 00FD0004 00FD0005 00FD0005 00FD0006 00FD0009 00FD000A 00FD0007 00FD0008 "
is "remote: in the list only what it can use" "$(sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' "$W/screen" | sed -n 's/^ *\([1-9]\)  \(TCL\|LG\|Air\|Sony\|Midea\|Mac\|One key\|Another protocol\|Long\) *$/\1 \2/p' | sort -u | tr '\n' ',')" "1 TCL,2 LG,3 Air,4 Sony,5 Midea,"
is "remote: the keypad is found by its name" "$(tail -1 "$W/sent.device")" "-ql /dev/input/event3"
is "remote: another one by arrows and OK, and 2 is Home of an LG" "$(remote '+7 DOWN SELECT UP 2')" "20DF0001 20DF3EC1 "
is "remote: the last one is remembered" "$(cat "$W/home/remote") $(remote UP)" "LG 20DF0001 "
is "remote: Back leaves the list as it was" "$(remote '+7 DOWN BACK UP')" "20DF0001 "
is "remote: 7 is the next one at once" "$(remote '7 UP 7 1 7')$(cat "$W/home/remote")" "38000,3,4500,4200,600 sony15:30:15:x3:45000 Midea"
is "remote: 7 after the last one is the first" "$(remote '7 UP')" "00FD0001 "
is "remote: a receiver, arrows are its volume" "$(remote '+7 4 1 UP DOWN 2 6 4')" "sony15:30:15:x3:45000 sony15:30:12:x3:45000 sony15:30:13:x3:45000 sony15:30:6A:x3:45000 sony15:30:7C:x3:45000 sony20:510:16:x3:45000 "
is "remote: an air conditioner, recorded signals" "$(remote '+7 3 UP DOWN 3')" "38000,3,4500,4200,600 38000,3,4500,4200,700 80FF708F "
is "remote: a held arrow does not run the temperature away" "$(remote '+UP')" "38000,3,4500,4200,600 "
is "remote: a key it does not have is not in the help, and says so" "$(remote 5)$(has '5  sleep' < "$W/screen")$(has 'has no such key' < "$W/screen")" 01
is "remote: nothing is sent for another app" "$(remote '+7 1 -UP DOWN')" "00FD0002 "
is "remote: a key held down repeats, and stops" "$(remote '+DOWN UP' | awk '{print (NF > 3 && NF < 25), $1, $NF}')" "1 00FD0002 00FD0001"
is "remote: a power key held down is sent once" "$(remote '+1')" "00FD0007 "
is "remote: Russian names stand in columns" "$(remote '' '' ru)$(sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' "$W/screen" | grep -c '^  \*  тише         #  громче$')" 1
# --- an air conditioner of Midea: every message is the whole state, and the state is ours
is "remote: two of Midea are one remote: on, warmer, colder, fan, mode, timer" "$(remote '+7 5 1 UP UP DOWN 3 OK 6')" "midea:A18047FFFF59 80FF48B7 midea:A18048FFFF56 80FF58A7 midea:A18049FFFF57 80FF58A7 midea:A18048FFFF56 80FFC837 midea:A18848FFFF5A midea:A18148FFFF57 80FFD827 "
is "remote: Midea remembers its state and shows it" "$(remote ''; sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' "$W/screen" | has '25°, dry, auto')" 1
is "remote: Midea, a key that only switches over" "$(remote 4)" "midea:A201FFFFFF7C "
is "remote: Midea, on again is on, off again is off" "$(remote '1 9 9')" "midea:A18148FFFF57 80FF48B7 midea:A10148FFFFD7 80FF48B7 midea:A10148FFFFD7 80FF48B7 "
echo garbage > "$W/home/remote.air.Midea"
is "remote: Midea, a spoilt state file" "$(remote 1)" "midea:A18047FFFF59 80FF48B7 "
jq 'map(select(.name | test("^(LG|Midea)$")))' "$W/remotes.json" > "$W/one.json"
jq 'del(.[-2]) | map(select(.name == "LG" or .name == "Midea"))' "$W/remotes.json" > "$W/one.json"; jq 'map(if .name == "TCL" then .name = "TV: Bedroom" elif .name == "LG" then .name = "TV: Living room" else . end)' "$W/remotes.json" > "$W/rooms.json"
is "remote: TVs of two rooms are one line, the rooms behind it" "$(remote '+7 1 2 UP' "$W/rooms.json")$(cat "$W/home/remote")$(sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' "$W/screen" | sed -n 's/^ *\([1-9]\)  \(TV\|Air\|Bedroom\|Living room\) *$/ \1 \2/p' | sort -u | tr -d '\n')" "20DF0001 TV: Living room 1 Bedroom 1 TV 2 Air 2 Living room"
is "remote: Back in the rooms is the whole list, Back there is the remote" "$(remote '+7 1 BACK BACK DOWN' "$W/rooms.json")" "20DF0002 "
is "remote: 7 goes through the rooms too" "$(remote '7 7 7 7 UP 7 UP' "$W/rooms.json")" "00FD0001 20DF0001 "
rm -f "$W/home/remote.air.Midea"; echo Midea > "$W/home/remote"
is "remote: one of Midea alone" "$(remote 'UP 7 7 9' "$W/one.json")" "midea:A18048FFFF56 midea:A10048FFFFD6 "
# --- names
jq 'map(select(.name == "Midea")) | .[1] = (.[0] | .name = "Other") | .[0].name = "Midea"' "$W/remotes.json" > "$W/two.json"
is "remote: another Midea has a state of its own" "$(remote 'UP 7 UP' "$W/two.json")" "midea:A18049FFFF57 midea:A18048FFFF56 "
jq 'map(select(.name == "LG" or .name == "Air") | .name = "Bedroom")' "$W/remotes.json" > "$W/two.json"
is "remote: one name for two kinds is two remotes" "$(remote '1 UP 7 UP' "$W/two.json")$(cat "$W/home/remote")" "20DF0001 38000,3,4500,4200,600 Bedroom (air)"
jq 'map(select(.name == "LG") | .buttons |= map(select(.image == "UP" or .image == "DOWN" or .image == "OK") | {image, protocol: "nec", protocolParams: {hex: "20df00FF"}}))' "$W/remotes.json" > "$W/two.json"
is "remote: Home of an LG with codes as text" "$(remote 2 "$W/two.json")" "20DF3EC1 "
jq '[.[] | select(.name == "TCL" or .name == "Air" or .name == "LG") | if .name == "LG" then .name = "Bedroom (air)" else .name = "Bedroom" end] | [.[0], .[2], .[1]]' "$W/remotes.json" > "$W/two.json"
is "remote: a name made for one is not taken from another" "$(remote '+7 1 UP 7 UP 7 UP' "$W/two.json")" "00FD0001 38000,3,4500,4200,600 20DF0001 "
jq 'map(select(.name == "Midea")) | .[1] = (.[0] | .name = "AC_1") | .[0].name = "AC-1"' "$W/remotes.json" > "$W/two.json"
is "remote: names that differ in a sign have two states" "$(remote '+7 1 UP 7 UP' "$W/two.json")" "midea:A18048FFFF56 midea:A18048FFFF56 "
jq --arg x "38000;echo bad >> $W/bad;" '[.[] | select(.name == "Air") | .buttons[0].frequency = $x | .buttons[2].protocolParams.hex = "a[$(echo bad >> \($x))]"]' "$W/remotes.json" > "$W/two.json"
is "remote: only numbers of the app's file reach root" "$(remote 'UP 3' "$W/two.json")$(cat "$W/bad" 2>/dev/null)$(has 'has no such key' < "$W/screen")" "38000,3,4500,4200,600 1"
echo "1 24 0 0 0" > "$W/home/remote.air.Midea"; echo Midea > "$W/home/remote"; mv "$S/service" "$S/service.ok"; printf '#!/bin/sh\nexit 1\n' > "$S/service"; chmod +x "$S/service"
is "remote: what was not sent is not remembered" "$(remote 9 > /dev/null; cat "$W/home/remote.air.Midea")$(has 'Not sent' < "$W/screen")" "1 24 0 0 01"; mv "$S/service.ok" "$S/service"
# --- the Mac is a line of the same list, when its app is there
# shellcheck disable=SC2016
for x in cmd am; do printf '#!%s\necho "$*" >> "$SENT.%s"; [ %s = am ] || echo package:tech.morgunov.qinmac\n' "$(type -P bash)" $x $x > "$S/$x"; chmod +x "$S/$x"; done
is "remote: the Mac is opened from the list, which stays" "$(remote '+7 6')$(cat "$W/sent.am")$(sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' "$W/screen" | has '6  Mac')" "start -n tech.morgunov.qinmac/.Remote2"
is "remote: the Mac used last is opened at once, 7 there is the next remote" "$(rm "$W/sent.am"; remote '-7 UP')$(cat "$W/sent.am")" "00FD0001 start -n tech.morgunov.qinmac/.Remote"
is "remote: 7 comes to the Mac too, and in another app nothing is sent" "$(rm "$W/sent.am"; echo Midea > "$W/home/remote"; remote '7 -UP')$(cat "$W/sent.am" "$W/home/remote")" "start -n tech.morgunov.qinmac/.Remote
Mac"
rm "$S/cmd" "$S/am"
echo '[]' > "$W/none.json"
is "remote: none in the app" "$(remote UP "$W/none.json")$(has 'No remote yet' < "$W/screen")" 1
is "remote: no root" "$(stub su 'exit 1'; QIN_ROOT='' QIN_SYS=$S QIN_SCREEN=/dev/null QT_LANG=en bash scripts/qin-remote < /dev/null 2>&1 | has 'no root')" 1
is "remote: nothing is left running" "$(pgrep -f "sleep 297" | grep -c .)" 0
fi

# --- the app "Mac": its package without Android's tools
echo dex > "$W/classes.dex"
is "mac: the package has a manifest and the code" "$(python3 mac-remote/pack.py < "$W/classes.dex" > "$W/mac.zip" && python3 -c 'import sys, zipfile
z = zipfile.ZipFile(sys.argv[1]); m = z.read("AndroidManifest.xml"); print(sorted(z.namelist()), m[:4].hex(), int.from_bytes(m[4:8], "little") == len(m))' "$W/mac.zip")" "['AndroidManifest.xml', 'classes.dex'] 03000800 True"

# --- the lists of apps, and the same in docs/APPS.md
is "apps: name, version, https, SHA-256" "$(grep -v '^#' config/apps.tsv | grep -cvE $'^[a-z0-9_.]+\t[^\t]+\t[^\t]+\thttps://[^\t]+\t[0-9a-f]{64}$')" 0
while IFS=$'\t' read -r p name _ _ sum; do
  case $p in '#'*) continue;; esac
  grep -q "$sum" docs/APPS.md || { echo "FAIL  docs/APPS.md has another SHA-256 for $name"; F=1; }
done < <(cat config/apps.tsv config/apps-games.tsv)
wait "$GAMES" || F=1
cat "$W/games.out"
rm -r "${W:?}"
exit $F
