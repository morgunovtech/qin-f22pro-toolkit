#!/bin/bash
# Checks that need no phone: downloads, the check of the phone, the list on the start screen.
cd "$(dirname "$0")/.." || exit 1
W=$(mktemp -d) || exit 1
mkdir "$W/bin"
F=0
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

# qin.sh reads qin-host.sh: a function of the same name would take the place of the one there
names() { grep -oE '^[a-z_]+\(\)' "$1" | sort -u; }
is "no function of qin-host.sh is replaced in qin.sh" "$(comm -12 <(names scripts/qin-host.sh) <(names scripts/qin.sh))" ""

# --- the start screen shows what is installed
mkdir "$W/t"; cp scripts/qin-start scripts/qin-root.sh "$W/t/"
stub su 'exit 0'; stub getprop 'echo en-US'; stub am 'exit 0'; stub clear 'exit 0'; stub stty 'echo 40 40'
start() { rm -f "$W/bin/games" "$W/bin/qt"; for x in "$@"; do stub "$x" 'exit 0'; done; printf '%s' 9 | QT_LANG=en QIN_START_WAIT=1 bash "$W/t/qin-start" 2>/dev/null | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g' | sed -n 's/^ *\([1-4]\)  \(.*[^ ]\) *$/\1 \2/p' | sort -u | tr '\n' ','; }
is "start: both" "$(start games qt)" "1 Games,2 Tools,3 Plain Android,4 Command line,"
is "start: games only" "$(start games)" "1 Games,2 Plain Android,3 Command line,"
is "start: tools only" "$(start qt)" "1 Tools,2 Plain Android,3 Command line,"

# --- qt: the T9 keyboard sends a letter for a digit, sometimes twice
tool() { printf '%s\n\n0\n' "$1" | QT_LANG=en bash scripts/qt 2>/dev/null | grep -c '^== Device'; }
is "qt: 9, w, ww, ьь open the same item, in any locale" "$(tool 9)$(tool w)$(tool ww)$(LC_ALL=C tool ьь)$(LC_ALL=en_US.UTF-8 tool ьь)" 11111
decode() { printf '7\n%s\nSGk=\n\n0\n' "$1" | QT_LANG=en bash scripts/qt 2>/dev/null | grep -c '^Hi$'; }
is "qt: Base64, 2 decodes, also as a letter of T9; 1 does not" "$(decode 2)$(decode a)$(LC_ALL=C decode а)$(decode 1)$(decode ,)" 11100
stub dig 'exit 9'; stub clear ''
# shellcheck disable=SC2016
is "qt: a tool that failed is read before the menu comes, an empty answer is not" "$(for a in host ''; do printf '2\n%s\n\n0\n' "$a" | PATH=$W/bin:$PATH QT_LANG=en bash scripts/qt 2>&1 | grep -c 'Enter'; done | tr '\n' ' ')" "1 0 "

# --- one list of apps in two places
is "apps: name, version, https, SHA-256" "$(grep -v '^#' config/apps.tsv | grep -cvE $'^[a-z0-9_.]+\t[^\t]+\t[^\t]+\thttps://[^\t]+\t[0-9a-f]{64}$')" 0
while IFS=$'\t' read -r p name _ _ sum; do
  case $p in '#'*) continue;; esac
  grep -q "$sum" docs/APPS.md || { echo "FAIL  docs/APPS.md has another SHA-256 for $name"; F=1; }
done < config/apps.tsv
rm -r "${W:?}"
exit $F
