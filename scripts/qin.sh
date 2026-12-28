#!/bin/bash
# qin.sh — install, check and back up the Qin F22 Pro multitool from a Mac or a Linux box.
#   qin.sh install [--no-start] [--dns]   apps, Termux with `qt`, the start screen; safe to run again (= ./install.sh --tools)
#   qin.sh uninstall          takes it off with our app Mac and puts the previous settings back; other apps stay (= ./uninstall.sh --tools)
#   qin.sh check              read-only: is everything in place? (the games: games.sh check)
#   qin.sh backup             copy settings from the phone into backup/<date>/
#   qin.sh restore-launcher [--apply]   home-screen layout from config/launcher_4_by_4.db (dry-run unless --apply)
#   qin.sh home [COMPUTER] [--open PORTS]   the Wi-Fi router shares your home by Tailscale; sign in by the link it prints
#   qin.sh start install      the start screen: Termux opens after a reboot with tools, games or Android; start remove
# --no-start leaves Termux as it is, without the start screen; --dns turns on ad-blocking Private DNS (AdGuard).
# Never flashes, resets, uninstalls apps of others or changes security settings. No secrets are copied.
set -u
cd "$(dirname "$0")/.." || exit 1
ROOT=$PWD
SHARED=$ROOT
# shellcheck source=scripts/qin-host.sh
. "$SHARED/scripts/qin-host.sh"
DNS=dns.adguard-dns.com
TS=1.106.6   # Tailscale for the Wi-Fi router, its own build for Linux
TS_SUM=76acc25127c51ea02241030e996e986144d8b9e1097140bba84bd37853ed0c28
PACKAGES_QT="openssh dnsutils jq traceroute zip unzip nmap"

# got FILE WHAT — keep FILE if the copy wrote something; else drop the empty file and count it.
got()  { if [ -s "$1" ]; then ok "$2"; else rm -f "$1"; bad "$2 — not copied"; fi; }
setting() { adb shell settings get global "$1" </dev/null | tr -d '\r'; }

install() {
  START=1; WANT_DNS=0
  for a in "$@"; do case $a in --no-start) START=0;; --dns) WANT_DNS=1;; *) echo "install: --no-start, --dns; not '$a'"; exit 1;; esac; done
  echo "== phone"; find_root
  echo "== apps"; apps config/apps.tsv
  echo "== Termux"
  if ready_termux; then
    # shellcheck disable=SC2086
    packages $PACKAGES_QT
    put scripts/qt qt && ok "tools: the command qt in Termux"
    if [ $START = 1 ]; then
      start qt install; termux_root
      # It sends through root, by the file qin-root.sh that comes with the start screen.
      [ $ROOTED = 0 ] || { put scripts/qin-remote qin-remote && ok "remote on the phone's keys: the command qin-remote"; }
      [ $ROOTED = 0 ] || usb_on
      [ $ROOTED = 0 ] || router_on
      [ $ROOTED = 0 ] || keys_on
    fi
    if [ $WANT_DNS = 1 ]; then dns_on; fi
  fi
  todo "IR Blaster: add the remotes of your devices (docs/IR.md)"
  todo "Each app asks for its permissions when you first open it"
  echo; check
  finish
}

DNS_WAS=/data/local/tmp/qin-dns   # the setting before ours. Not in Termux: it may be gone by then, and must not write here
dns_now() { echo "$(setting private_dns_mode) $(setting private_dns_specifier)"; }

dns_on() {
  was=$(dns_now)
  [ "$was" != "hostname $DNS" ] || { ok "Private DNS $DNS"; return; }
  # Our server name is there already: a run that was cut off, the record is from before it. Otherwise the record is old.
  case $was in *" $DNS") ;; *) adb shell rm -f $DNS_WAS </dev/null;; esac
  [ "$(adb shell "[ -s $DNS_WAS ] || echo '$was' > $DNS_WAS; [ -s $DNS_WAS ] && echo kept" </dev/null | tr -d '\r')" = kept ] || { bad "Private DNS: the previous setting was not kept, nothing changed"; return; }
  adb shell "settings put global private_dns_specifier $DNS; settings put global private_dns_mode hostname" </dev/null
  [ "$(dns_now)" = "hostname $DNS" ] && ok "Private DNS $DNS" || bad "Private DNS"
}

dns_back() {
  was=$(adb shell "[ ! -s $DNS_WAS ] || cat $DNS_WAS" </dev/null | tr -d '\r'); now=$(dns_now)
  [ -n "$was" ] || { [ "$now" != "hostname $DNS" ] || note "Private DNS is $DNS and there is no record of what was before: Settings → Network → Private DNS"; return 0; }
  m=${was%% *}; h=${was#* }
  # These words go into the phone's shell: only what such a setting can hold.
  case $m$h in *[!A-Za-z0-9.-]*) bad "Private DNS: previous setting not understood: $was"; return 1;; esac
  # Ours, or a return that was cut off after its first half (the mode). Anything else is the owner's.
  case $now in
    "hostname $DNS"|"$m $DNS"|"$was")
      for x in "mode $m" "specifier $h"; do
        if [ "${x#* }" = null ]; then adb shell settings delete global "private_dns_${x% *}" </dev/null >/dev/null; else adb shell settings put global "private_dns_${x% *}" "${x#* }" </dev/null; fi
      done
      [ "$(dns_now)" = "$was" ] || { bad "Private DNS is not as before ($was)"; return 1; }
      ok "Private DNS as before: $was";;
    *) note "Private DNS was changed since, left as it is";;
  esac
  adb shell rm -f $DNS_WAS </dev/null
}

# usb_on — the USB stick. Its root part also runs at boot: then it shows the disk in the folder USB. The disk itself is made on the phone.
usb_on() {
  to_boot scripts/qin-usb.sh || { bad "USB stick: $got"; return 1; }
  put scripts/qin-usb qin-usb && ok "USB stick: the command qin-usb"
}

# usb_off — the disk may be full of the owner's files, so it stays, and a line says where it is.
usb_off() {
  [ $ROOTED = 1 ] || return 0
  got=$(root <<'EOF'
F=/data/adb/service.d/qin-usb.sh; D=/data/adb/qin-usb; M=/proc/mounts
[ ! -f $F ] || sh $F off || { echo "it did not switch off"; exit 1; }
rm -f $F; [ ! -e $F ] || exit 1
[ ! -f $D/stick.img ] || { grep -q " /data/media/0/USB " $M && echo disk || echo away; exit; }
rm -rf $D; echo gone
EOF
)
  case $(printf '%s\n' "$got" | tail -1) in
    gone) ok "the USB stick is gone";;
    disk) ok "the USB stick is gone from the menu"
      note "its disk stays, with your files: until the phone restarts they are in the folder USB. To delete the disk after that: adb shell su -c 'rm -r /data/adb/qin-usb'";;
    # The phone cannot read it, or this is the second run and nobody shows it any more: nothing here may offer to delete it.
    away) ok "the USB stick is gone from the menu"
      note "its disk stays, and your files are only on it, not in the folder USB. To get them, run install.sh again and choose USB stick; if the phone cannot read the disk, a computer may";;
    *) bad "the USB stick is still there: $got"; return 1;;
  esac
}

# router_on — the Wi-Fi router. Its root part also runs at boot: a router that was on comes back. One that is on now goes over
# to the new file at once.
router_on() {
  to_boot scripts/qin-router.sh || { bad "Wi-Fi router: $got"; return 1; }
  # Only for a phone that shares a home already: it gets a newer Tailscale with a newer installer.
  [ "$(echo "cat $TSD/version 2>/dev/null || echo none" | root | tail -1)" = none ] || tailscale_on
  put scripts/qin-router qin-router && ok "Wi-Fi router: the command qin-router"
  root <<'EOF' >/dev/null
[ ! -e /data/adb/qin-router/on ] || sh /data/adb/service.d/qin-router.sh boot
EOF
}

TSD=/data/adb/qin-router/home
# tailscale_on — two programs from Tailscale's own archive, 74 MB on the phone. One that works now is replaced when it starts again.
tailscale_on() {
  [ "$(echo "cat $TSD/version 2>/dev/null" | root | tail -1)" != "$TS" ] || { ok "Tailscale $TS"; return; }
  echo "  ...   Tailscale $TS, 38 MB"
  fetch "https://pkgs.tailscale.com/stable/tailscale_${TS}_arm64.tgz" $TS_SUM "$TMP/ts.tgz" || return 1
  mkdir "$TMP/ts" && tar xzf "$TMP/ts.tgz" -C "$TMP/ts" --strip-components 1 || { bad "Tailscale: the archive did not open"; return 1; }
  adb push "$TMP/ts/tailscale" "$TMP/ts/tailscaled" /data/local/tmp/ >/dev/null 2>&1 </dev/null
  got=$(root <<EOF
umask 077; T=/data/local/tmp; mkdir -p $TSD
for x in tailscale:$(sha "$TMP/ts/tailscale") tailscaled:$(sha "$TMP/ts/tailscaled"); do
  f=\${x%%:*}; cp \$T/\$f $TSD/\$f.new; rm -f \$T/\$f
  [ "\$(sha256sum < $TSD/\$f.new | cut -d' ' -f1)" = "\${x#*:}" ] || { rm -f $TSD/*.new; echo "\$f did not arrive whole"; exit 1; }
done
chmod 700 $TSD/*.new && mv $TSD/tailscale.new $TSD/tailscale && mv $TSD/tailscaled.new $TSD/tailscaled && echo $TS > $TSD/version && echo in-place
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = in-place ] && ok "Tailscale $TS" || { bad "Tailscale: $got"; return 1; }
}

# home — the owner signs in by himself: the phone prints a link, he opens it where he is signed in already.
home() {
  c=-; o=''
  while [ $# -gt 0 ]; do case $1 in --open) o=${2:-}; shift;; -*) echo "home: a computer's name, --open PORTS; not '$1'"; exit 1;; *) c=$1;; esac; shift; done
  # These words go into the phone's shell.
  case $c$o in *[!A-Za-z0-9.,-]*) echo "home: letters, digits, dots, commas and '-' only"; exit 1;; esac
  find_root; [ $ROOTED = 1 ] || { bad "it needs root"; finish; return; }
  [ "$(echo "[ -f /data/adb/service.d/qin-router.sh ] && echo yes" | root)" = yes ] || { bad "no Wi-Fi router on the phone: run install.sh first"; finish; return; }
  tailscale_on || { finish; return; }
  echo "  ...   open the link in a browser where you are signed in to Tailscale; it waits ten minutes"
  if adb shell "su -c 'sh /data/adb/service.d/qin-router.sh login $c $o'" </dev/null; then
    ok "the Wi-Fi router goes through home; its screen can switch that"
    todo "login.tailscale.com, Machines, qin: Disable key expiry. Otherwise it asks to sign in again in half a year"
  else bad "home: see the line above"; fi
  finish
}

# keys_on — digits held down on the home screen. The one that runs is replaced at once, without a restart of the phone.
keys_on() {
  to_boot scripts/qin-keys.sh || { bad "digits held down: $got"; return 1; }
  got=$(root <<'EOF'
pkill -f service.d/qin-keys.sh
setsid sh /data/adb/service.d/qin-keys.sh >/dev/null 2>&1 </dev/null &
sleep 1; pgrep -f service.d/qin-keys.sh >/dev/null && echo runs
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = runs ] && ok "hold a digit on the home screen: 1 torch, 2 remote, 3 router" || { bad "digits held down: $got"; return 1; }
}

keys_off() {
  [ $ROOTED = 1 ] || return 0
  got=$(root <<'EOF'
F=/data/adb/service.d/qin-keys.sh; rm -f $F /data/adb/qin-start/keys
pkill -f service.d/qin-keys.sh
[ -e $F ] || echo gone
EOF
)
  [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "a digit held down does nothing of ours" || { bad "digits held down are still there: $got"; return 1; }
}

# router_off — switches it off first: that puts back airplane mode, mobile data and the rules of the network.
router_off() {
  [ $ROOTED = 1 ] || return 0
  got=$(root <<'EOF'
F=/data/adb/service.d/qin-router.sh; D=/data/adb/qin-router
[ ! -s $D/home/at ] || echo tailscale
[ ! -f $F ] || [ ! -e $D/on ] || sh $F off || { echo "it did not switch off"; exit 1; }
rm -rf $F $D; [ -e $F ] || [ -e $D ] || echo gone
EOF
)
  case $got in *tailscale*) todo "login.tailscale.com, Machines: remove qin, the phone is still in the list";; esac
  [ "$(printf '%s\n' "$got" | tail -1)" = gone ] && ok "the Wi-Fi router is gone" || { bad "the Wi-Fi router is still there: $got"; return 1; }
}

uninstall() {
  echo "== uninstall"; find_root
  may_remove qin-usb qin-router || { finish; return; }
  dns_back; usb_off; router_off; keys_off
  if [ -n "$(version_of com.termux)" ]; then
    # A remote that is open now would go on sending without its file.
    [ "$(echo "/system/bin/pkill -f $U/usr/bin/qin-remote; rm -f $U/usr/bin/qt $U/usr/bin/qin-remote $U/usr/bin/qin-usb $U/usr/bin/qin-router $KEEP/remote $KEEP/remote.air.*; [ -e $U/usr/bin/qt ] || [ -e $U/usr/bin/qin-remote ] || echo gone" | termux)" = gone ] && ok "qt and the remote are gone" || bad "qt or the remote is still there"
  fi
  [ -z "$(version_of tech.morgunov.qinmac)" ] || { adb uninstall tech.morgunov.qinmac </dev/null >/dev/null && ok "the app Mac is gone" || bad "the app Mac is still there"; }
  base_remove qt games
  echo "  The other apps stay, with what you keep in them. To remove one: adb uninstall PACKAGE (config/apps.tsv)"
  finish
}

check() {
  echo "== apps"; check_apps config/apps.tsv
  v=$(version_of de.kai_morich.simple_usb_terminal); [ -n "$v" ] && ok "Simple USB Terminal $v" || note "Simple USB Terminal is optional and built by hand (docs/APPS.md)"
  echo "== Termux"
  in_termux usr/bin/qt && ok "qt installed" || bad "qt missing"
  in_termux usr/bin/qin-remote && ok "remote on the keys installed" || note "no remote on the keys (it needs root and the start screen)"
  in_termux usr/bin/qin-usb && ok "USB stick installed" || note "no USB stick (it needs root and the start screen)"
  in_termux usr/bin/qin-router && ok "Wi-Fi router installed" || note "no Wi-Fi router (it needs root and the start screen)"
  in_termux usr/bin/qin-start && ok "start screen installed" || note "no start screen (qin.sh start install)"
  in_termux usr/bin/games && ok "games menu installed" || note "no games menu (install.sh --games; it needs root)"
  echo "== settings"
  d="$(setting private_dns_mode) $(setting private_dns_specifier)"
  [ "$d" = "hostname $DNS" ] && ok "Private DNS $DNS" || note "Private DNS: $d (install --dns blocks ads and trackers)"
}

backup() {
  B="$ROOT/backup/$(date +%Y-%m-%d_%H%M%S)"; mkdir -p "$B"
  echo "== into $B"
  adb shell su -c "'cd /data/data/org.nslabs.ir_blaster && tar cf - app_flutter shared_prefs files/macros.json 2>/dev/null'" > "$B/irblaster.tar" </dev/null
  got "$B/irblaster.tar" "IR Blaster remotes+macros (root)"
  adb shell su -c "'cat /data/data/com.android.launcher3/databases/launcher_4_by_4.db'" > "$B/launcher_4_by_4.db" </dev/null
  got "$B/launcher_4_by_4.db" "home-screen layout (root)"
  adb shell run-as com.termux cat $U/usr/bin/qt > "$B/qt" </dev/null; got "$B/qt" "qt"
  for x in .bashrc:termux.bashrc .termux/termux.properties:termux.properties .ssh/config:termux-ssh-config; do
    adb shell run-as com.termux cat "$U/home/${x%%:*}" > "$B/${x#*:}" 2>/dev/null </dev/null
    [ -s "$B/${x#*:}" ] && ok "${x%%:*}" || rm -f "$B/${x#*:}"
  done
  (cd "$B" && for f in *; do [ "$f" = SHA256SUMS ] || printf '%s  %s\n' "$(sha "$f")" "$f"; done > SHA256SUMS) && ok "SHA256SUMS written" || bad "SHA256SUMS"
  echo "  not copied on purpose: Syncthing keys/config, Termux ~/.ssh keys, app accounts"
  finish
}

restore_launcher() {
  f=config/launcher_4_by_4.db; [ -s "$f" ] || { echo "no $f, or it is empty"; exit 1; }
  run() { if [ "${1:-}" = --apply ]; then eval "$2" || bad "the command above"; else echo "  would $2"; fi; }
  run "${1:-}" "adb push $f /data/local/tmp/l.db >/dev/null && adb shell su -c \"'am force-stop com.android.launcher3; D=/data/data/com.android.launcher3/databases; O=\\\$(stat -c %u:%g \\\$D); cp /data/local/tmp/l.db \\\$D/launcher_4_by_4.db; rm -f \\\$D/launcher_4_by_4.db-journal; chown \\\$O \\\$D/launcher_4_by_4.db; chmod 660 \\\$D/launcher_4_by_4.db; restorecon \\\$D/launcher_4_by_4.db; rm /data/local/tmp/l.db'\" && adb shell input keyevent KEYCODE_HOME"
}

case "${1:-}" in
  install) preflight; shift; install "$@";;
  uninstall) preflight; uninstall;;
  home) preflight; shift; home "$@";;
  start) preflight; find_root; start qt "${2:-}"; finish;;
  check) preflight; check; finish;;
  backup) preflight; backup;;
  restore-launcher) preflight; restore_launcher "${2:-}"; [ "$FAIL" = 0 ];;
  *) sed -n '2,11p' scripts/qin.sh; exit 1;;
esac
