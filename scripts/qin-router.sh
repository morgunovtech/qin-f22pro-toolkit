#!/system/bin/sh
# qin-router.sh — the phone as a Wi-Fi router whose traffic goes only through a VPN app. Runs ON THE PHONE as root; the screen
# for it is qin-router. Magisk runs it at boot from /data/adb/service.d: a router that was on comes back by itself.
#
#   status    off | dead | on AP VPN NET CLIENTS    AP, VPN, NET: up or down; NET is the way out below the VPN; dead: it is
#             on, but nobody watches it
#   on        Wi-Fi hotspot with the name and the password from Android's settings, mobile data on, VPN up
#   off       all of it as before
#   log       when something broke, and after how many seconds it was back
#   name      the name of the network
#   weak      succeeds while the password is the one from the factory
#
# The VPN is the app AmneziaWG: Android runs it and keeps its keys, this file never reads them. Android does not send the
# traffic of a hotspot into a VPN, so it is done here: whatever comes in from the hotspot has one table of routes, and the only
# route in it is the VPN. No VPN — "unreachable", never the operator's network. The names (DNS) go the same way.
R=${QIN_ROUTER_ROOT:-}   # a test has its own tree
D=$R/data/adb/qin-router; ON=$D/on; LOG=$D/log
CONF=$R/data/misc/apexdata/com.android.wifi/WifiConfigStoreSoftAp.xml
NETS=$R/sys/class/net
VPN=org.amnezia.awg
AP=$(getprop wifi.tethering.interface); AP=${AP:-ap0}
STEP=${QIN_ROUTER_STEP:-5}   # seconds between two looks of the watch
T=5100                       # our table of routes; our rules come before Android's, which start at 10000

# Termux has a view of the mounts of its own.
[ -n "$R" ] || [ "$(readlink /proc/self/ns/mnt)" = "$(readlink /proc/1/ns/mnt)" ] || exec nsenter -t 1 -m -- /system/bin/sh "$0" "$@"

# ---- what is there now
ap_up()  { ip -4 addr show "$AP" 2>/dev/null | grep -q 'inet '; }
tun()    { for i in "$NETS"/tun*; do [ ! -e "$i" ] || { echo "${i##*/}"; return 0; }; done; return 1; }
# answers INTERFACE — one small packet there and back; one or two lost on the way are not a break yet.
answers() { for i in 1 2 3; do ! ping -I "$1" -c 1 -W 2 1.1.1.1 >/dev/null 2>&1 || return 0; done; return 1; }
# A tunnel that is there but dead looks like a live one. Something came out of it since the last look: alive, no need to ask.
vpn_ok() {
  t=$(tun) || return 1
  was=$rx; rx=$(cat "$NETS/$t/statistics/rx_packets" 2>/dev/null)
  [ -n "$was" ] && [ "$rx" -gt "$was" ] 2>/dev/null || answers "$t"
}
# The network below the VPN: mobile data, or Wi-Fi when the phone is a client somewhere.
below()  { ip route show table all 2>/dev/null | sed -n 's/^default .*dev \([a-z]*[0-9]*\) .*/\1/p' | grep -vE '^(tun|dummy|ap)' | head -1; }
net_ok() { b=$(below); [ -n "$b" ] && answers "$b"; }
clients() { ip neigh show dev "$AP" 2>/dev/null | grep -c -E 'REACHABLE|DELAY|PROBE|STALE'; }

# ---- the hotspot. Its name, password and band are those of Android's settings.
# conf NAME — a value from the file, with the marks of XML turned back into characters.
conf() { sed -n "s/.*name=\"$1\"[^>]*>\(.*\)<\/string>.*/\1/p; s/.*name=\"$1\" value=\"\([^\"]*\)\".*/\1/p" "$CONF" 2>/dev/null | head -1 | sed 's/&quot;/"/g; s/&apos;/'"'"'/g; s/&lt;/</g; s/&gt;/>/g; s/&amp;/\&/g'; }
name() { n=$(conf WifiSsid); [ -n "$n" ] || n=$(conf SSID); n=${n#\"}; echo "${n%\"}"; }
weak() { p=$(conf Passphrase); [ -z "$p" ] || [ "$p" = "$(getprop odm.agn.hotspot_password)" ]; }
ap_start() {
  n=${QIN_ROUTER_NAME:-$(name)}; p=${QIN_ROUTER_PASS:-$(conf Passphrase)}
  [ -n "$n" ] && [ -n "$p" ] || { echo "no name or password: Settings, hotspot"; return 1; }
  case $(conf Band) in 2) b=5;; 3) b=any;; *) b=2;; esac
  cmd wifi start-softap "$n" wpa2 "$p" -b $b >/dev/null 2>&1
}

# ---- the only way out
# fence — closes every way for the hotspot but the VPN. Before the hotspot is on, and again whenever a part of it is gone.
fence() {
  ip rule | grep -q "^$T:.*iif $AP " || ip rule add iif "$AP" pref $T table $T
  ip rule | grep -q "^$((T+1)):.*iif $AP " || ip rule add iif "$AP" pref $((T+1)) unreachable
  # On its own list, put in front of Android's as one piece.
  iptables -w -t filter -N qin_router 2>/dev/null && {
    iptables -w -A qin_router -i "$AP" -o tun+ -j ACCEPT
    iptables -w -A qin_router -i tun+ -o "$AP" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    iptables -w -A qin_router -i "$AP" -j REJECT
    iptables -w -A qin_router -o "$AP" -j DROP
  }
  iptables -w -C FORWARD -j qin_router 2>/dev/null || iptables -w -I FORWARD -j qin_router
  rule nat POSTROUTING -o tun+ -j MASQUERADE
  # Packets are smaller inside a tunnel: without this some sites open and others hang.
  rule mangle FORWARD -o tun+ -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
  # The phone's own answers about names would come from the operator.
  rule nat PREROUTING -i "$AP" -p udp --dport 53 -j DNAT --to-destination "$DNS"
  rule nat PREROUTING -i "$AP" -p tcp --dport 53 -j DNAT --to-destination "$DNS"
  # The VPN carries IPv4 only. Android can pass IPv6 on below iptables, so the hotspot has none at all.
  echo 1 > "$V6" 2>/dev/null
  for c in FORWARD INPUT; do ip6tables -w -C $c -i "$AP" -j DROP 2>/dev/null || ip6tables -w -I $c -i "$AP" -j DROP; done
  echo 1 > "$R/proc/sys/net/ipv4/ip_forward"
}
DNS=1.1.1.1; V6=$R/proc/sys/net/ipv6/conf/$AP/disable_ipv6
rule() { t=$1; c=$2; shift 2; iptables -w -t "$t" -C "$c" "$@" 2>/dev/null || iptables -w -t "$t" -I "$c" "$@"; }
unrule() { t=$1; c=$2; shift 2; while iptables -w -t "$t" -D "$c" "$@" 2>/dev/null; do :; done; }
# gate — the way through the VPN, when there is one. It goes away with the tunnel by itself.
gate() { t=$(tun) || return 1; ip route replace default dev "$t" table $T; }
unfence() {
  while ip rule del pref $T 2>/dev/null; do :; done; while ip rule del pref $((T+1)) 2>/dev/null; do :; done
  ip route flush table $T 2>/dev/null
  unrule filter FORWARD -j qin_router; iptables -w -F qin_router 2>/dev/null; iptables -w -X qin_router 2>/dev/null
  unrule nat POSTROUTING -o tun+ -j MASQUERADE
  unrule mangle FORWARD -o tun+ -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
  unrule nat PREROUTING -i "$AP" -p udp --dport 53 -j DNAT --to-destination "$DNS"
  unrule nat PREROUTING -i "$AP" -p tcp --dport 53 -j DNAT --to-destination "$DNS"
  for c in FORWARD INPUT; do while ip6tables -w -D $c -i "$AP" -j DROP 2>/dev/null; do :; done; done
  echo 0 > "$V6" 2>/dev/null
}

# ---- the VPN
# Only the name of the tunnel is taken, from the name of its file.
tunnel() { for f in "$R/data/data/$VPN/files"/*.conf; do [ ! -f "$f" ] || { f=${f##*/}; echo "${f%.conf}"; return 0; }; done; return 1; }
vpn() { n=$(tunnel) || return 1; am broadcast -a "$VPN.action.SET_TUNNEL_$1" -n "$VPN/.model.TunnelManager\$IntentReceiver" -e tunnel "$n" >/dev/null 2>&1; }

# ---- mobile data
get() { settings get global "$1"; }
data()  { svc data "$1"; }
plane() { cmd connectivity airplane-mode "$1" >/dev/null 2>&1; }

say() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; [ "$(wc -l < "$LOG")" -lt 2000 ] || { tail -n 1000 "$LOG" > "$LOG.new" && mv "$LOG.new" "$LOG"; }; }

on() {
  tunnel >/dev/null || { echo "no VPN"; return 1; }
  if [ ! -e "$D/was" ]; then echo "$(get airplane_mode_on) $(get mobile_data)" > "$D/was"; fi
  : > "$ON"
  fence
  [ "$(get airplane_mode_on)" != 1 ] || plane disable
  data enable
  # Asleep, the phone would neither watch nor answer in time.
  echo qin-router > "$R/sys/power/wake_lock"
  vpn UP; ap_up || ap_start || { off; return 1; }
  say on; echo "down down down" > "$D/state"
  [ -n "$QIN_NO_WATCH" ] || setsid /system/bin/sh "$0" watch </dev/null >/dev/null 2>&1 9>&- &
}

off() {
  # First nobody is on the hotspot, then the fence goes. The watch waits for the lock meanwhile and finds itself not needed.
  cmd wifi stop-softap >/dev/null 2>&1
  i=0; while ap_up && [ $i -lt 20 ]; do i=$((i+1)); sleep 0.5; done
  ! ap_up || { echo "the hotspot did not stop"; return 1; }
  rm -f "$ON" "$D/pid" "$D/state"
  vpn DOWN; unfence
  if [ -s "$D/was" ]; then
    read -r a m < "$D/was"
    [ "$m" != 0 ] || data disable
    [ "$a" != 1 ] || plane enable
    rm -f "$D/was"
  fi
  echo qin-router > "$R/sys/power/wake_unlock"
  say off
}

# watch — every few seconds: is each part there, and does a packet come back? What is gone is put up again, the gentle way first.
watch() {
  echo $$ > "$D/pid"; bad=0; since=0; what=''; rx=''
  while :; do
    # Under the lock, so that `off` never meets a hotspot that is being put up again.
    lock; [ -e "$ON" ] && [ "$(cat "$D/pid")" = $$ ] || return 0
    fence; now=$(cut -d. -f1 "$R/proc/uptime"); w=''; a=up; v=up; n=up
    ap_up || { a=down; w=hotspot; }
    if gate && vpn_ok; then :; elif net_ok; then v=down; w="$w vpn"; else v=down; n=down; w="$w net"; fi
    w=${w# }; echo "$a $v $n" > "$D/state"
    if [ -z "$w" ]; then
      [ -z "$what" ] || say "back after $((now-since)) s: $what"
      what=''; bad=0
    else
      [ -n "$what" ] || { since=$now; say "lost: $w"; }
      what=$w; bad=$((bad+1)); mend
    fi
    exec 9>&-
    # Every packet wakes the modem. With nobody on the hotspot a look now and then is enough.
    if [ -z "$w" ] && [ "$(clients)" = 0 ]; then sleep $((STEP*6)); else sleep "$STEP"; fi
  done
}

# mend — by what is missing and for how many looks. A lost packet is not a reason to tear a tunnel down.
mend() {
  case $w in *hotspot*) [ $((bad%4)) != 1 ] || { cmd wifi stop-softap; sleep 1; ap_start; } >/dev/null 2>&1;; esac
  case $w in
    *vpn*) if ! tun >/dev/null; then [ $((bad%3)) != 1 ] || vpn UP
      elif [ $((bad%6)) = 0 ]; then say "VPN restarted"; vpn DOWN; sleep 1; vpn UP; fi;;
    *net*) case $((bad%36)) in
        12) say "mobile data restarted"; data disable; sleep 2; data enable;;
        24) say "radio restarted"; plane enable; sleep 3; plane disable;;
      esac;;
  esac
}

status() {
  [ -e "$ON" ] || { echo off; return; }
  p=$(cat "$D/pid" 2>/dev/null); [ -n "$p" ] && [ -d "$R/proc/$p" ] || { echo dead; return; }
  echo "on $(cat "$D/state") $(clients)"
}

boot() {
  until [ "$(getprop sys.boot_completed)" = 1 ] && [ "$(getprop sys.user.0.ce_available)" = true ]; do sleep 2; done
  [ ! -e "$ON" ] || on
}

# Android's sh keeps its own 9 from the commands it runs, so flock gets a copy; the lock is the same.
lock() { exec 9> "$D/lock"; flock 8 8>&9; }

case ${1:-boot} in
  status) status; exit;;
  watch) watch; exit;;
  name) name; exit;;
  weak) weak; exit;;
  log) cat "$LOG" 2>/dev/null; exit;;
  on|off|boot) ;;
  *) sed -n '5,11p' "$0"; exit 1;;
esac
umask 077; mkdir -p "$D"; lock
"${1:-boot}"
