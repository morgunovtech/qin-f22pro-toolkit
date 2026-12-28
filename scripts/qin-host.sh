# shellcheck shell=bash
# qin-host.sh — the computer's side of what the tools (qin.sh) and the games (games.sh) do the same way: the check of
# the phone, apps from their own sources, Termux, the start screen. Before reading it: set SHARED to the folder of the
# project. When install.sh or uninstall.sh runs both parts, the first of them has QIN_MORE=1.
U=/data/data/com.termux/files
KEEP=/data/data/com.termux/files/home/.config/qin-f22pro   # what was there before the first install
FAIL=0; ROOTED=0; REFUSED=0; FRESH=0; TODO=(); LIST=/data/local/tmp/qin-added   # what the installers added, one line each

ok()   { printf '  ok    %s\n' "$*"; }
bad()  { printf '  MISS  %s\n' "$*"; FAIL=$((FAIL+1)); }
note() { printf '  note  %s\n' "$*"; }
todo() { TODO+=("$*"); }
sha()  { { if command -v sha256sum >/dev/null; then sha256sum; else shasum -a 256; fi; } < "$1" | cut -d' ' -f1; }

TMP=$(mktemp -d) && [ -d "$TMP" ] || exit 1
trap 'rm -r "${TMP:?}"' EXIT

# root, termux — run the commands on stdin on the phone, as root and as Termux. Magisk shows a notice for every `root`.
root()   { adb shell su 2>&1 | tr -d '\r'; }
termux() { adb shell run-as com.termux /system/bin/sh 2>&1 | tr -d '\r'; }
has_termux() { [ "$(echo 'echo yes' | termux)" = yes ]; }
in_termux() { [ "$(echo "[ -e $U/$1 ] && echo yes" | termux)" = yes ]; }

preflight() {
  command -v adb >/dev/null || { echo "adb not found (Mac: brew install android-platform-tools; Debian, Ubuntu: apt install adb)"; exit 2; }
  n=$(adb devices | awk 'NR>1 && $2=="device"' | wc -l | tr -d ' ')
  [ "$n" = 1 ] || { echo "need exactly one phone with USB debugging allowed, found $n (adb devices)"; exit 2; }
  # From here on every command goes to this very phone, whatever is plugged in later.
  ANDROID_SERIAL=$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}'); export ANDROID_SERIAL
  m=$(adb shell getprop ro.product.model </dev/null | tr -d '\r')
  [ "$m" = F22Pro ] || { echo "this is '$m', not the Qin F22Pro — stopping"; exit 2; }
  v=$(adb shell getprop ro.build.version.sdk </dev/null | tr -d '\r')
  [ "$v" = 31 ] || { echo "Android SDK $v; this was made and tested for Android 12 (SDK 31) — stopping"; exit 2; }
}

# find_root — sets ROOTED. On the first time Magisk asks on the phone's screen, and refuses by itself after some seconds.
find_root() {
  r=$(adb shell 'command -v su >/dev/null && echo yes' </dev/null | tr -d '\r')
  if [ "$r" != yes ]; then note "no root (Magisk is not installed)"; return; fi
  echo "  ...   asking for root: if the phone shows a Magisk window, tap Grant"
  if [ "$(echo 'id -u' | root)" = 0 ]; then ROOTED=1; ok "root"
  else REFUSED=1; note "root was refused"; todo "Magisk → Superuser: allow Shell, then run this again"; fi
}

# may_remove [COMMAND...] — a phone with root that did not give it now, or one that had root when the COMMANDs were put
# there and has lost it: half of our files would stay behind and nobody would know.
# shellcheck disable=SC2120
may_remove() {
  [ $REFUSED = 0 ] || { bad "nothing was taken off: it needs the root that was refused"; return 1; }
  [ $ROOTED = 0 ] || return 0
  for x in "$@"; do
    ! in_termux "usr/bin/$x" || { bad "nothing was taken off: '$x' was installed with root, and the phone has none now. Bring Magisk back and run this again"; return 1; }
  done
}

# ---- apps

# fetch URL SHA256 FILE — FILE appears only when it is the very file that was tested.
fetch() {
  part=$3.part; : > "$part"
  # F-Droid moves older versions from repo/ to archive/.
  curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 --max-time 900 --retry 2 -o "$part" "$1" ||
    { case $1 in https://f-droid.org/repo/*) curl -fsSL --proto '=https' --proto-redir '=https' --connect-timeout 15 --max-time 900 -o "$part" "https://f-droid.org/archive/${1##*/}";; *) false;; esac; } ||
    { bad "not downloaded: $1"; return 1; }
  got=$(sha "$part")
  [ "$got" = "$2" ] || { bad "REFUSED: $1 is not the file that was tested (SHA-256 $got, want $2)"; return 1; }
  mv "$part" "$3"
}

version_of() { adb shell dumpsys package "$1" </dev/null 2>/dev/null | tr -d '\r' | sed -n 's/^ *versionName=//p' | head -1; }

# app PACKAGE LIST — installs it unless some version is there: an app is never replaced.
app() {
  IFS=$'\t' read -r p name version url sum <<EOF
$(awk -F '\t' -v p="$1" '$1 == p' "$2")
EOF
  [ -n "${sum:-}" ] || { bad "$1 is not in $2"; return 1; }
  have=$(version_of "$p")
  if [ "$have" = "$version" ]; then ok "$name $have"; return; fi
  if [ -n "$have" ]; then note "$name $have is installed, left as it is ($version was tested)"; return; fi
  echo "  ...   $name $version: downloading"
  fetch "$url" "$sum" "$TMP/$p.apk" || return 1
  out=$(adb install "$TMP/$p.apk" </dev/null 2>&1)
  if [ -n "$(version_of "$p")" ]; then ok "$name $version installed"; remember "$p"
  else bad "$name was not installed: $(printf '%s\n' "$out" | tail -1). If the phone shows a Play Protect window, the choice is yours; then run the installer again"; return 1; fi
}
apps() { while IFS=$'\t' read -r x _ <&3; do case $x in '#'*|'') ;; *) app "$x" "$1";; esac; done 3< "$1"; }

check_apps() {
  while IFS=$'\t' read -r p name _ <&3; do
    case $p in '#'*|'') continue;; esac
    v=$(version_of "$p"); if [ -n "$v" ]; then ok "$name $v"; else bad "$name is not installed"; fi
  done 3< "$1"
}

# ---- Termux

# ready_termux — Termux of the right build with its files unpacked.
ready_termux() {
  has_termux || { bad "Termux is not there, or it is not the build from GitHub (F-Droid's cannot be set up from a computer). Remove it yourself if nothing in it is needed, and run the installer again"; return 1; }
  if in_termux "${KEEP#"$U"/}/fresh"; then FRESH=1; fi
  if ! in_termux usr/bin/apt-get || in_termux usr-staging; then
    # The mark stays until the packages are in: a run that was cut off must not end in a half-upgraded Termux.
    FRESH=1; echo "mkdir -p $KEEP && : > $KEEP/fresh" | termux; echo "  ...   Termux unpacks its files, up to two minutes"
    adb shell am start -n com.termux/.app.TermuxActivity </dev/null >/dev/null 2>&1
    i=0; until in_termux usr/bin/apt-get && ! in_termux usr-staging; do
      i=$((i+1)); [ $i -lt 40 ] || { bad "Termux did not unpack its files: open it on the phone, then run the installer again"; return 1; }; sleep 3
    done
  fi
  ok "Termux is ready"
}

# packages NAME... — Termux packages that are missing. A Termux that was used before is not upgraded.
packages() {
  need=$(echo "export PATH=$U/usr/bin:/system/bin; for x in $*; do dpkg -s \$x 2>/dev/null | grep -q '^Status: install ok installed' || printf '%s ' \$x; done" | termux)
  # The mark of an unfinished set-up goes only when nothing is left half-installed.
  case $need in
    '') if [ $FRESH = 1 ]; then
          got=$(echo "export PREFIX=$U/usr PATH=$U/usr/bin:/system/bin; dpkg --configure -a --force-confold </dev/null && rm -f $KEEP/fresh && echo packages-ok" | termux | tail -1)
          [ "$got" = packages-ok ] || { bad "Termux packages are not set up to the end. On the phone, in Termux: apt --fix-broken install ($got)"; return 1; }
        fi
        ok "Termux packages: $*"; return;;
    *[!a-z0-9\ -]*) bad "Termux packages: $need"; return 1;;
  esac
  echo "  ...   Termux packages: $need"
  up=''; [ $FRESH = 0 ] || up='apt-get -y -o Dpkg::Options::=--force-confold full-upgrade &&'
  for x in $need; do remember "Termux: $x"; done   # before apt: it may be cut off half-way
  out=$(termux <<EOF
export PREFIX=$U/usr HOME=$U/home TMPDIR=$U/usr/tmp LANG=en_US.UTF-8 DEBIAN_FRONTEND=noninteractive PATH=$U/usr/bin:/system/bin
cd \$HOME
dpkg --configure -a --force-confold </dev/null   # after a cut-off run; what it cannot finish, "-f install" does
{ apt-get update && apt-get -y -o Dpkg::Options::=--force-confold -f install && $up apt-get -y -o Dpkg::Options::=--force-confold install $need; } </dev/null && rm -f $KEEP/fresh && echo packages-ok
EOF
)
  if [ "$(printf '%s\n' "$out" | tail -1)" = packages-ok ]; then ok "Termux packages installed: $need"
  else bad "Termux packages. On the phone, in Termux: pkg install $need ($(printf '%s\n' "$out" | tail -1))"; return 1; fi
}

# put FILE NAME — a file of ours becomes a command in Termux; it is replaced only by a whole one.
put() {
  adb push "$1" /data/local/tmp/qin.put >/dev/null 2>&1 </dev/null
  got=$(termux <<EOF
umask 022; cp /data/local/tmp/qin.put $U/usr/bin/qin.new && chmod 755 $U/usr/bin/qin.new
[ "\$(sha256sum < $U/usr/bin/qin.new | cut -d' ' -f1)" = $(sha "$1") ] && mv $U/usr/bin/qin.new $U/usr/bin/$2 && echo in-place
EOF
)
  adb shell rm -f /data/local/tmp/qin.put </dev/null
  [ "$got" = in-place ] || { bad "$2 did not reach Termux: $got"; return 1; }
}

# remember WHAT — added by us, for the one who will uninstall it. Written at once and outside Termux: a run may stop
# at any step, and Termux itself may be gone by then.
remember() { adb shell "grep -qxF '$1' $LIST 2>/dev/null || echo '$1' >> $LIST" </dev/null; }
# added — of these, what is still on the phone.
added() {
  adb shell "[ ! -s $LIST ] || cat $LIST" </dev/null | tr -d '\r' | while read -r x; do
    case $x in
      'Termux: '*) [ "$(echo "export PATH=$U/usr/bin:/system/bin; dpkg -s '${x#Termux: }' 2>/dev/null | grep -q '^Status: install ok installed' && echo yes" | termux)" = yes ];;
      *) [ -n "$(version_of "$x")" ];;
    esac && note "added by the installers, still there: $x"
  done
  return 0
}

# to_boot FILE — puts it among the scripts Magisk runs at boot. Written aside, compared and only then moved in
# place: nothing else may run as root at boot.
to_boot() {
  b=${1##*/}
  adb push "$1" /data/local/tmp/qin.boot >/dev/null 2>&1 </dev/null
  got=$(root <<EOF
[ -d /data/adb/service.d ] && cp /data/local/tmp/qin.boot /data/adb/qin.boot.new && chmod 700 /data/adb/qin.boot.new
rm -f /data/local/tmp/qin.boot
[ "\$(sha256sum < /data/adb/qin.boot.new | cut -d' ' -f1)" = $(sha "$1") ] || { rm -f /data/adb/qin.boot.new; echo "the file did not arrive whole"; exit 1; }
mv /data/adb/qin.boot.new /data/adb/service.d/$b && echo in-place
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = in-place ]
}

# ---- the start screen and what the menus share

# newer — the phone has these files from a newer release than this copy.
newer() {
  there=$(echo "sed -n 's/^QIN_SHARED=//p' $U/usr/bin/qin-root.sh 2>/dev/null" | termux); ours=$(sed -n 's/^QIN_SHARED=//p' "$SHARED/scripts/qin-root.sh")
  case $there in ''|*[!0-9]*) return 1;; esac
  [ "$there" -gt "$ours" ]
}

# lines_of KEY [-v] — the lines of one setting of Termux, with those it goes on to after a backslash; -v: all the others.
lines_of() { awk -v k="$1" -v v="${2:-}" '{ if (!more) c = ($0 ~ ("^[ \t]*" k "[ \t]*[=:]")); more = (c || $0 !~ /^[ \t]*#/) && /\\\r?$/; if (c == !v) print }'; }

# base_install — root for the menus, the upright screen, four settings of Termux. The previous values are kept.
base_install() {
  if newer; then note "the shared part of the menus is newer on the phone, left as it is"; return 0; fi
  got=$(termux <<EOF
cd $U/home && mkdir -p .termux $KEEP || exit 1
P=.termux/termux.properties; [ ! -L \$P ] || P=\$(readlink -f \$P)   # sed -i would put a file in place of a link
K='^ *(hide-soft-keyboard-on-startup|disable-terminal-session-change-toast) *='
if [ ! -e $KEEP/termux.properties ]; then
  # The first releases kept no record: what they had set themselves is not a previous value.
  if [ -e $U/usr/bin/games ] || [ -e $U/usr/bin/qin-start ]; then : ; else grep -E "\$K" \$P 2>/dev/null; fi > $KEEP/termux.properties
  # Nor who asked for the start screen: whoever is there did.
  [ ! -e $U/usr/bin/qin-start ] || for x in qt games; do [ ! -e $U/usr/bin/\$x ] || : > $KEEP/start-\$x; done
fi
for k in hide-soft-keyboard-on-startup disable-terminal-session-change-toast; do
  grep -q "^ *\$k *= *true" \$P 2>/dev/null || { [ ! -e \$P ] || sed -i "/^ *\$k *=/d" \$P; printf '\n%s = true\n' \$k >> \$P; }
done
# Back is Escape: it leads one step back in a menu. Otherwise it closes Termux, and the owner is on Android's home screen.
# Set once, as the rows of keys below.
if [ ! -e $KEEP/back-key ]; then
  grep '^ *back-key *=' \$P > $KEEP/back-key.new
  sed -i '/^ *back-key *=/d' \$P && printf '\nback-key = escape\n' >> \$P && mv $KEEP/back-key.new $KEEP/back-key || exit 1
fi
# The rows of keys under the terminal: the phone has real ones. Set once: whoever brings them back later keeps them.
if [ ! -e $KEEP/extra-keys ]; then
  $(declare -f lines_of)
  # Written beside it and put in its place whole, with its rights.
  cp -p \$P \$P.new || exit 1
  lines_of extra-keys < \$P > $KEEP/extra-keys.new && { lines_of extra-keys -v < \$P && printf '\nextra-keys = []\n'; } > \$P.new || { rm -f \$P.new; exit 1; }
  mv $KEEP/extra-keys.new $KEEP/extra-keys && mv \$P.new \$P || { rm -f $KEEP/extra-keys; exit 1; }
fi
echo set
EOF
)
  [ "$got" = set ] || { bad "Termux settings: $got"; return 1; }
  font on || return 1
  reload
  put "$SHARED/scripts/qin-root.sh" qin-root.sh || return 1
  # A start screen that is there goes with these files, whoever put it.
  ! in_termux usr/bin/qin-start || put "$SHARED/scripts/qin-start" qin-start || return 1
  [ $ROOTED = 1 ] || { ok "shared part of the menus (no root: the screen may turn)"; return 0; }
  adb push "$SHARED/scripts/qin-screen.sh" /data/local/tmp/qin.screen >/dev/null 2>&1 </dev/null
  got=$(root <<EOF
umask 077; mkdir -p /data/adb/qin-start/state && cp /data/local/tmp/qin.screen /data/adb/qin-start/new; rm -f /data/local/tmp/qin.screen
[ "\$(sha256sum < /data/adb/qin-start/new | cut -d' ' -f1)" = $(sha "$SHARED/scripts/qin-screen.sh") ] && mv /data/adb/qin-start/new /data/adb/qin-start/qin-screen.sh || { echo "the file did not arrive whole"; exit 1; }
# Up to 1.5.0 the rotation to give back was kept in the folder of the games menu.
# It is given back at once: a menu of that release that is open now would not find it when it closes.
[ ! -s /data/adb/j2me-menu/state/rotation ] || { mv /data/adb/j2me-menu/state/rotation /data/adb/qin-start/state/rotation && sh /data/adb/qin-start/qin-screen.sh as-was; }
echo in-place
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = in-place ] && ok "shared part of the menus" || { bad "shared part of the menus: $got"; return 1; }
}

# reload — a Termux that is open reads its settings again.
reload() { adb shell am broadcast -a com.termux.app.reload_style com.termux </dev/null >/dev/null 2>&1; }

# font on|off — bigger letters in Termux, unless the owner has chosen a size. Ours that has become smaller, by a pinch of
# two fingers, is set again, here and after every start of the phone (qin-start-boot.sh). Termux keeps the size in its memory and
# writes it over the file, so it is closed first.
FONT=32
PREFS=${U%/files}/shared_prefs/com.termux_preferences.xml
font() {
  got=$(termux <<EOF
n=\$(sed -n 's/.*"fontsize">\([0-9]*\)<.*/\1/p' $PREFS 2>/dev/null)
if [ $1 = on ]; then if [ -e $KEEP/font-size ]; then [ "\${n:-$FONT}" -ge $FONT ] || echo change; else [ -n "\$n" ] || echo change; fi
elif [ -e $KEEP/font-size ]; then if grep -q '"fontsize">$FONT<' $PREFS 2>/dev/null; then echo change; else rm $KEEP/font-size; fi; fi
EOF
)
  [ "$got" = change ] || return 0
  adb shell am force-stop com.termux </dev/null
  got=$(termux <<EOF
mkdir -p ${PREFS%/*} $KEEP || exit 1
if [ $1 = off ]; then sed -i '/"fontsize">$FONT</d' $PREFS && rm $KEEP/font-size && echo changed; exit; fi
grep -q '</map>' $PREFS 2>/dev/null || printf '%s\n' "<?xml version='1.0' encoding='utf-8' standalone='yes' ?>" '<map>' '</map>' > $PREFS
sed -i '/"fontsize"/d' $PREFS
sed -i 's|</map>|<string name="fontsize">$FONT</string>\\
</map>|' $PREFS && : > $KEEP/font-size && echo changed
EOF
)
  [ "$got" = changed ] || { bad "the size of letters in Termux: $got"; return 1; }
  if [ "$1" = on ]; then ok "bigger letters in Termux (it was closed for this; open it again)"; fi
}

# start_install ME — ME is the command of the part that wants the start screen: qt or games.
start_install() {
  if newer; then
    [ "$(echo "[ -e $U/usr/bin/qin-start ] && grep -q '# qin-start\$' $U/home/.bashrc && echo yes" | termux)" = yes ] || { bad "the shared files on the phone are newer than this copy of the project: git pull, then run it again"; return 1; }
    echo "mkdir -p $KEEP && : > $KEEP/start-$1" | termux; note "the start screen is newer on the phone, left as it is"; return 0
  fi
  echo "mkdir -p $KEEP && : > $KEEP/start-$1" | termux
  put "$SHARED/scripts/qin-start" qin-start || return 1
  # The line in .bashrc is one line with a mark at its end, so it can be taken out again. It comes first, and
  # .hushlogin keeps the greeting of Termux away: nothing flashes by before the start screen.
  got=$(termux <<EOF
umask 022
cd $U/home && { printf '%s\n' '[ -n "\$QIN_STARTED\$SSH_CONNECTION" ] || [ ! -t 0 ] || ! command -v qin-start >/dev/null || { export QIN_STARTED=1; qin-start && exit; } # qin-start'; [ ! -s .bashrc ] || grep -v '# qin-start\$' .bashrc || [ \$? = 1 ]; } > .bashrc.new && { [ ! -e .bashrc ] || chmod \$(stat -Lc %a .bashrc) .bashrc.new; } && mv .bashrc.new "\$(readlink -f .bashrc || echo .bashrc)"
[ -e .hushlogin ] || echo qin-start > .hushlogin
grep -c '# qin-start\$' .bashrc
EOF
)
  [ "$got" = 1 ] && ok "Termux opens with the start screen" || { bad "start screen: $got"; return 1; }
  [ $ROOTED = 1 ] || { note "without root Termux does not open by itself after a reboot: tap its icon"; return 0; }
  if to_boot "$SHARED/scripts/qin-start-boot.sh"; then ok "Termux opens by itself after a reboot"; else bad "opening after a reboot: $got"; return 1; fi
}

start_remove() {
  if [ $ROOTED = 1 ]; then
    [ "$(echo 'rm -f /data/adb/service.d/qin-start-boot.sh; [ -e /data/adb/service.d/qin-start-boot.sh ] || echo gone' | root)" = gone ] &&
      ok "Termux no longer opens after a reboot" || bad "still opens after a reboot"
  fi
  got=$(termux <<EOF
cd $U/home || exit 1
[ ! -e .bashrc ] || sed -i '/# qin-start\$/d' "\$(readlink -f .bashrc)"; [ -s .bashrc ] || rm -f .bashrc
rm -f $U/usr/bin/qin-start; ! grep -qx qin-start .hushlogin 2>/dev/null || rm -f $U/home/.hushlogin
grep -q '# qin-start\$' .bashrc 2>/dev/null || echo gone
EOF
)
  [ "$got" = gone ] && ok "Termux opens with the command line" || bad "the start screen is still in Termux: $got"
}

rows_note() { ! in_termux "${KEEP#"$U"/}/extra-keys" || note "the settings of Termux stay, the other part uses them: no on-screen keys, Back as Escape, bigger letters. To change them: 'extra-keys' and 'back-key' in ~/.termux/termux.properties (yours from before: ~/.config/qin-f22pro), and a pinch for the letters"; }

# base_remove ME OTHER — what the two parts share, unless the other one (its command in Termux) still needs it.
base_remove() {
  # The other part is taken off next, and all of this with it.
  if [ -n "${QIN_MORE:-}" ]; then ! has_termux || echo "rm -f $KEEP/start-$1" | termux; return 0; fi
  added
  if has_termux; then T_THERE=1; else T_THERE=0; fi
  if [ $T_THERE = 1 ]; then
    echo "rm -f $KEEP/start-$1" | termux
    if in_termux "usr/bin/$2" && in_termux "${KEEP#"$U"/}/start-$2"; then note "the start screen stays: it was installed with '$2' too"; rows_note; return 0; fi
    # This copy does not know what a newer release has set up, so it could not put all of it back.
    if newer; then bad "the shared files on the phone are newer than this copy of the project: git pull, then run it again"; return 1; fi
    # Without the start screen the menus of the other part still read the shared files; only qt does without them.
    for x in $([ "$2" = games ] && echo games || echo qin-remote qin-usb qin-router); do
      if in_termux "usr/bin/$x"; then start_remove; rows_note; return; fi
    done
    start_remove
  fi
  if [ $ROOTED = 1 ]; then
    # A menu that is open now would keep the screen upright, and give nothing back after its files are gone.
    got=$(root <<'EOF'
rm -f /data/adb/service.d/qin-start-boot.sh
rm -rf /data/adb/qin-start/state/open
[ ! -f /data/adb/qin-start/qin-screen.sh ] || sh /data/adb/qin-start/qin-screen.sh as-was
[ ! -e /data/adb/qin-start/state/rotation ] || { echo "the rotation was not given back"; exit 1; }
rm -rf /data/adb/qin-start; [ -e /data/adb/qin-start ] || [ -e /data/adb/service.d/qin-start-boot.sh ] || echo gone
EOF
)
    [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "the screen turns as before" || { bad "/data/adb/qin-start is still there: $got"; return 1; }
  fi
  [ $T_THERE = 1 ] && in_termux "usr/bin/$2" || adb shell rm -f $LIST </dev/null   # the other part names them when it goes
  [ $T_THERE = 1 ] || return 0
  font off || return 1
  got=$(termux <<EOF
cd $U/home || exit 1
P=.termux/termux.properties; [ ! -L \$P ] || P=\$(readlink -f \$P)
# Only our own line goes. The rows from before come back, unless somebody has set others since.
if [ -e $KEEP/extra-keys ]; then
  [ -e \$P ] || : > \$P
  $(declare -f lines_of)
  cp -p \$P \$P.new || exit 1
  sed '/^extra-keys = \[\]\$/d' \$P > \$P.new || exit 1
  lines_of extra-keys < \$P.new | grep -q . || { echo; cat $KEEP/extra-keys; } >> \$P.new || exit 1   # the last line may have no end
  mv \$P.new \$P || exit 1
fi
if [ -e $KEEP/back-key ] && [ -e \$P ]; then
  sed -i '/^back-key = escape\$/d' \$P || exit 1
  grep -q '^ *back-key *=' \$P || { echo; cat $KEEP/back-key; } >> \$P || exit 1
fi
if [ -e $KEEP/termux.properties ] || [ -e $U/usr/bin/qin-root.sh ]; then
  # The record goes only after everything is back: a run that failed can be repeated.
  [ ! -e \$P ] || sed -E -i '/^ *(hide-soft-keyboard-on-startup|disable-terminal-session-change-toast) *=/d' \$P || exit 1
  [ ! -e \$P ] || sed -i -e :a -e '/^\n*\$/{\$d;N;ba' -e '}' \$P || exit 1   # the empty lines before them
  [ ! -s $KEEP/termux.properties ] || cat $KEEP/termux.properties >> \$P || exit 1
fi
rm -f $U/usr/bin/qin-root.sh $KEEP/termux.properties $KEEP/extra-keys $KEEP/back-key $KEEP/back-key.new $KEEP/fresh $KEEP/start-qt $KEEP/start-games; rmdir $KEEP 2>/dev/null; echo gone
EOF
)
  [ "$got" = gone ] && { reload; ok "Termux settings as before"; } || bad "Termux settings: $got"
}

# start ME install|remove
start() {
  case "${2:-}" in
    install) echo "== start screen"
      # The games menu up to 1.5.0 works only with the shared files of its own release: they are replaced together with it.
      if [ "$1" != games ] && [ "$(echo "[ ! -e $U/usr/bin/games ] || grep -q SCREEN $U/usr/bin/games || echo old" | termux)" = old ]; then
        note "left as it is: the games menu on the phone is from an older release and needs it"
        todo "Run ./install.sh --games, then ./install.sh --tools: this renews the games menu and the start screen"
        return 0
      fi
      base_install && start_install "$1";;
    remove) echo "== start screen: remove"
      # shellcheck disable=SC2119
      may_remove && start_remove && echo "rm -f $KEEP/start-qt $KEEP/start-games" | termux;;
    *) bad "start: install, remove";;
  esac
}

# termux_root — does Termux itself have root? Read from Magisk, so that nothing pops up on the phone.
termux_root() {
  [ $ROOTED = 1 ] || return 0
  # shellcheck disable=SC2016
  got=$(echo 'magisk --sqlite "SELECT policy FROM policies WHERE uid=$(stat -c %u /data/data/com.termux)"' | root | tail -1)
  if [ "$got" = policy=2 ]; then ok "Termux has root"
  else todo "Magisk → Superuser: allow Termux (if it is not in the list: open Termux, and tap Grant when Magisk asks)"; fi
}

# finish — what is left for the owner of the phone, and the result. The first of two parts leaves its lines in the
# file QIN_LATER, and the last one says them all, each once.
finish() {
  if [ -n "${QIN_LATER:-}" ]; then
    [ ${#TODO[@]} = 0 ] || printf '%s\n' "${TODO[@]}" >> "$QIN_LATER"
    TODO=(); [ -n "${QIN_MORE:-}" ] || while IFS= read -r x; do TODO+=("$x"); done < <(awk '!seen[$0]++' "$QIN_LATER"; : > "$QIN_LATER")
  fi
  if [ ${#TODO[@]} -gt 0 ]; then echo "== left for you, on the phone"; printf '  [ ]   %s\n' "${TODO[@]}"; fi
  echo "== result: $FAIL failed"
  [ "$FAIL" = 0 ]
}
