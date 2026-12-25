# shellcheck shell=bash
# qin-host.sh — the computer's side of what two projects do the same way: the check of the phone, apps from their own
# sources, Termux, the start screen. Read by scripts/qin.sh here and by scripts/games.sh of ultimate-java-gaming-machine,
# which fetches this file and its companions by commit and SHA-256. Before reading it: set SHARED to the folder that
# holds scripts/ and config/ of this project.
U=/data/data/com.termux/files
KEEP=/data/data/com.termux/files/home/.config/qin-f22pro   # what was there before the first install
FAIL=0; ROOTED=0; FRESH=0; TODO=(); ADDED=(); PACKAGES=''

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
in_termux() { [ "$(echo "[ -e $U/$1 ] && echo yes" | termux)" = yes ]; }

preflight() {
  command -v adb >/dev/null || { echo "adb not found (Mac: brew install android-platform-tools; Debian, Ubuntu: apt install adb)"; exit 2; }
  n=$(adb devices | awk 'NR>1 && $2=="device"' | wc -l | tr -d ' ')
  [ "$n" = 1 ] || { echo "need exactly one phone with USB debugging allowed, found $n (adb devices)"; exit 2; }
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
  else note "root was refused"; todo "Magisk → Superuser: allow Shell, then run the installer again. It adds what needs root."; fi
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
  if [ -n "$(version_of "$p")" ]; then ok "$name $version installed"; ADDED+=("$p")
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
  [ "$(echo 'echo yes' | termux)" = yes ] || { bad "Termux is not there, or it is not the build from GitHub (F-Droid's cannot be set up from a computer). Remove it yourself if nothing in it is needed, and run the installer again"; return 1; }
  if ! in_termux usr/bin/apt-get || in_termux usr-staging; then
    FRESH=1; echo "  ...   Termux unpacks its files, up to two minutes"
    adb shell am start -n com.termux/.app.TermuxActivity </dev/null >/dev/null 2>&1
    i=0; until in_termux usr/bin/apt-get && ! in_termux usr-staging; do
      i=$((i+1)); [ $i -lt 40 ] || { bad "Termux did not unpack its files: open it on the phone, then run the installer again"; return 1; }; sleep 3
    done
  fi
  ok "Termux is ready"
}

# packages NAME... — Termux packages that are missing. A Termux that was used before is not upgraded.
packages() {
  need=$(echo "export PATH=$U/usr/bin:/system/bin; for x in $*; do dpkg -s \$x 2>/dev/null | grep -q '^Status: install ok' || printf '%s ' \$x; done" | termux)
  case $need in '') ok "Termux packages: $*"; return;; *[!a-z0-9\ -]*) bad "Termux packages: $need"; return 1;; esac
  echo "  ...   Termux packages: $need"
  up=''; [ $FRESH = 0 ] || up='apt-get -y -o Dpkg::Options::=--force-confnew full-upgrade &&'
  out=$(termux <<EOF
export PREFIX=$U/usr HOME=$U/home TMPDIR=$U/usr/tmp LANG=en_US.UTF-8 DEBIAN_FRONTEND=noninteractive PATH=$U/usr/bin:/system/bin
cd \$HOME
{ apt-get update && $up apt-get -y -o Dpkg::Options::=--force-confold install $need; } </dev/null && echo packages-ok
EOF
)
  if [ "$(printf '%s\n' "$out" | tail -1)" = packages-ok ]; then ok "Termux packages installed: $need"; PACKAGES=$need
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

# remember — what this run added, for the one who will uninstall it.
remember() {
  [ ${#ADDED[@]} -gt 0 ] || [ -n "$PACKAGES" ] || return 0
  printf 'mkdir -p %s; echo "%s" >> %s/added\n' "$KEEP" "${ADDED[*]:-} ${PACKAGES:+(Termux: $PACKAGES)}" "$KEEP" | termux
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

# newer — the phone has these files from a newer release of the other project.
newer() {
  there=$(echo "sed -n 's/^QIN_SHARED=//p' $U/usr/bin/qin-root.sh 2>/dev/null" | termux); ours=$(sed -n 's/^QIN_SHARED=//p' "$SHARED/scripts/qin-root.sh")
  case $there in ''|*[!0-9]*) return 1;; esac
  [ "$there" -gt "$ours" ]
}

# base_install — root for the menus, the upright screen, two settings of Termux. The previous values are kept.
base_install() {
  if newer; then note "the shared part of the menus is newer on the phone, left as it is"; return 0; fi
  got=$(termux <<EOF
cd $U/home && mkdir -p .termux $KEEP || exit 1
P=.termux/termux.properties; K='^ *(hide-soft-keyboard-on-startup|disable-terminal-session-change-toast) *='
if [ ! -e $KEEP/termux.properties ]; then
  # The first releases kept no record: what they had set themselves is not a previous value.
  if [ -e $U/usr/bin/games ] || [ -e $U/usr/bin/qin-start ]; then : ; else grep -E "\$K" \$P 2>/dev/null; fi > $KEEP/termux.properties
fi
for k in hide-soft-keyboard-on-startup disable-terminal-session-change-toast; do
  grep -q "^ *\$k *= *true" \$P 2>/dev/null || { [ ! -e \$P ] || sed -i "/^ *\$k *=/d" \$P; printf '\n%s = true\n' \$k >> \$P; }
done
echo set
EOF
)
  [ "$got" = set ] || { bad "Termux settings: $got"; return 1; }
  put "$SHARED/scripts/qin-root.sh" qin-root.sh || return 1
  # Up to 1.5.0 the games menu read the place of its settings script from this file.
  [ "$(echo "[ ! -e $U/usr/bin/games ] || grep -q '^SET=' $U/usr/bin/games || echo old" | termux)" != old ] || todo "The games menu is from an older release: run install.sh of https://github.com/morgunovtech/ultimate-java-gaming-machine"
  [ $ROOTED = 1 ] || { ok "shared part of the menus (no root: the screen may turn)"; return 0; }
  adb push "$SHARED/scripts/qin-screen.sh" /data/local/tmp/qin.screen >/dev/null 2>&1 </dev/null
  got=$(root <<EOF
umask 077; mkdir -p /data/adb/qin-start/state && cp /data/local/tmp/qin.screen /data/adb/qin-start/new; rm -f /data/local/tmp/qin.screen
[ "\$(sha256sum < /data/adb/qin-start/new | cut -d' ' -f1)" = $(sha "$SHARED/scripts/qin-screen.sh") ] && mv /data/adb/qin-start/new /data/adb/qin-start/qin-screen.sh || { echo "the file did not arrive whole"; exit 1; }
# Up to 1.5.0 the rotation to give back was kept in the folder of the games menu.
[ ! -s /data/adb/j2me-menu/state/rotation ] || mv /data/adb/j2me-menu/state/rotation /data/adb/qin-start/state/rotation
echo in-place
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = in-place ] && ok "shared part of the menus" || { bad "shared part of the menus: $got"; return 1; }
}

start_install() {
  if newer; then note "the start screen is newer on the phone, left as it is"; return 0; fi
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

# base_remove OTHER — everything the two projects share, unless the other one (its command in Termux) still needs it.
base_remove() {
  if in_termux "usr/bin/$1"; then note "the start screen stays: '$1' of the other project uses it"; return 0; fi
  start_remove
  if [ $ROOTED = 1 ]; then
    got=$(root <<'EOF'
[ ! -f /data/adb/qin-start/qin-screen.sh ] || sh /data/adb/qin-start/qin-screen.sh as-was
rm -rf /data/adb/qin-start; [ -e /data/adb/qin-start ] || echo gone
EOF
)
    [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "the screen turns as before" || bad "/data/adb/qin-start is still there: $got"
  fi
  got=$(termux <<EOF
cd $U/home || exit 1
P=.termux/termux.properties
if [ -e $KEEP/termux.properties ]; then
  [ ! -e \$P ] || sed -E -i '/^ *(hide-soft-keyboard-on-startup|disable-terminal-session-change-toast) *=/d' \$P
  [ ! -s $KEEP/termux.properties ] || cat $KEEP/termux.properties >> \$P
fi
[ ! -s $KEEP/added ] || sed 's/^/  note  added by the installers, still there: /' $KEEP/added
rm -f $U/usr/bin/qin-root.sh; rm -rf $KEEP; echo gone
EOF
)
  printf '%s\n' "$got" | sed '$d'
  [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "Termux settings as before" || bad "Termux settings: $got"
}

start() {
  case "${1:-}" in
    install) echo "== start screen"; base_install && start_install;;
    remove) echo "== start screen: remove"; start_remove;;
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

# finish — what is left for the owner of the phone, and the result.
finish() {
  if [ ${#TODO[@]} -gt 0 ]; then echo "== left for you, on the phone"; printf '  [ ]   %s\n' "${TODO[@]}"; fi
  echo "== result: $FAIL failed"
  [ "$FAIL" = 0 ]
}
