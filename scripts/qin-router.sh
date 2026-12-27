#!/system/bin/sh
# qin-router.sh — the phone as a Wi-Fi router, straight to the operator or only through a VPN app. Runs ON THE PHONE as root; the screen
# for it is qin-router. Magisk runs it at boot from /data/adb/service.d: a router that was on comes back by itself.
#
#   status    off VIA SRC | dead | on AP VPN NET CLIENTS VIA SRC    AP, VPN, NET: up or down; NET is the way out below the VPN,
#             or portal: that Wi-Fi asks to sign in; VPN is - when the router works without one, silent when it does not answer
#             and only the owner can choose another; dead: it is on, but nobody watches it
#   via       vpn | direct    how it works now, or would when switched on: through the VPN if the app has a tunnel
#   src       wifi | sim    whose internet it shares, the same way: of the Wi-Fi the phone is in, or else of the SIM card
#   page      opens the sign-in page of that Wi-Fi
#   on        Wi-Fi hotspot with the name and the password from Android's settings, mobile data on, VPN up
#   off       all of it as before
#   log       when something broke, and after how many seconds it was back
#   name      the name of the network
#   weak      succeeds while the password is the one from the factory
#
# The VPN is the app AmneziaWG: Android runs it and keeps its keys, this file never reads them. Android does not send the
# traffic of a hotspot into a VPN, so it is done here: whatever comes in from the hotspot has one table of routes, and the only
# route in it is the VPN. No VPN — "unreachable", never the operator's network. The names (DNS) go the same way.
# Which of the two ways it is, is chosen when the owner switches the router on, and kept: a VPN that is gone is not a reason
# to go straight. The same with the source: a Wi-Fi that is gone is waited for, and the SIM card is not touched — abroad it is dear.
R=${QIN_ROUTER_ROOT:-}   # a test has its own tree
D=$R/data/adb/qin-router; ON=$D/on; LOG=$D/log
CONF=$R/data/misc/apexdata/com.android.wifi/WifiConfigStoreSoftAp.xml
NETS=$R/sys/class/net
VPN=org.amnezia.awg
AP=$(getprop wifi.tethering.interface); AP=${AP:-ap0}
STEP=${QIN_ROUTER_STEP:-1}   # seconds; five of them between two looks of the watch
VIA=$D/via; SRC=$D/src
STA=$(getprop wifi.interface); STA=${STA:-wlan0}   # the phone as a client of somebody's Wi-Fi
T=5100                       # our table of routes; our rules come before Android's, which start at 10000
ASK=5102; WHO=1.0.0.1        # the table for our own question to the internet, and whom it asks

# Termux has a view of the mounts of its own.
[ -n "$R" ] || [ "$(readlink /proc/self/ns/mnt)" = "$(readlink /proc/1/ns/mnt)" ] || exec nsenter -t 1 -m -- /system/bin/sh "$0" "$@"

# ---- what is there now
ap_up()  { ip -4 addr show "$AP" 2>/dev/null | grep -q 'inet '; }
# Android has one VPN at a time, and it may be another app's: that one lets everything out past ours.
tun()    { for i in "$NETS"/tun*; do [ ! -e "$i" ] || { dumpsys vpn_management 2>/dev/null | grep -q "^ *0: $VPN\$" && echo "${i##*/}"; return; }; done; return 1; }
# answers INTERFACE — one small packet there and back; one or two lost on the way are not a break yet. A hotspot that fell
# meanwhile does not wait for the rest of them.
answers() { for i in 1 2 3; do ! ping -I "$1" -c 1 -W 2 1.1.1.1 >/dev/null 2>&1 || return 0; ! fell || return 1; done; return 1; }
via() { cat "$VIA" 2>/dev/null || { if tunnel >/dev/null; then echo vpn; else echo direct; fi; }; }
direct() { [ "$(via)" = direct ]; }
joined() { ip -4 addr show "$STA" 2>/dev/null | grep -q 'inet '; }
src() { cat "$SRC" 2>/dev/null || { if joined; then echo wifi; else echo sim; fi; }; }
wifi() { [ "$(src)" = wifi ]; }
# The interface that the hotspot goes out by.
out() { if direct; then o=$(below); [ -n "$o" ] && echo "$o"; else tun; fi; }
# A tunnel that is there but dead looks like a live one. Something came out of it since the last look: alive, no need to ask.
out_ok() {
  # In a hotel's Wi-Fi something comes in all the time, with or without the internet.
  if direct && wifi; then net_ok; return; fi
  t=$(out) || return 1
  was=$rx; rx=$(cat "$NETS/$t/statistics/rx_packets" 2>/dev/null)
  [ -n "$was" ] && [ "$rx" -gt "$was" ] 2>/dev/null || answers "$t"
}
# Android's default routes, without ours.
routes() { ip route show table all 2>/dev/null | grep -vE " table ($T|$ASK)( |\$)"; }
gw()     { routes | sed -n "s/^default via \([0-9.]*\) dev $1 .*/\1/p" | head -1; }
# The network below the VPN: switched on in a Wi-Fi — the Wi-Fi the phone is in, never mobile data; otherwise mobile data first.
below()  {
  ifs=$(routes | sed -n 's/^default .*dev \([a-z]*[0-9]*\) .*/\1/p' | grep -vE '^(tun|dummy|ap)')
  if wifi; then echo "$ifs" | grep -x "$STA" | head -1; else { echo "$ifs" | grep -v '^wlan'; echo "$ifs"; } | grep . | head -1; fi
}
# net_ok — asks the internet, and leaves in n what it found: up, down or portal.
net_ok() {
  n=down; b=$(below); [ -n "$b" ] || return 1
  if wifi; then
    # A Wi-Fi with a sign-in page answers everything itself, and may let ping through before that.
    case $(probe) in 204) n=up; return 0;; 2??|3??|511) n=portal; return 1;; esac
    ! fell || return 1
    case $(agent) in *CAPTIVE_PORTAL*) n=portal; return 1;; esac
  fi
  answers "$b" && n=up
}
# probe — the number a page that is always empty (204) answers with. The question comes from a pipe that stays open: after an end
# of input nc closes its half, and the server then says nothing.
probe() {
  rm -f "$D/ask"; mkfifo "$D/ask" && exec 7<> "$D/ask" || return 1
  printf 'GET /generate_204 HTTP/1.1\r\nHost: cp.cloudflare.com\r\nConnection: close\r\n\r\n' >&7
  timeout 2 nc $WHO 80 <&7 2>/dev/null | sed -n '1{s/^HTTP[^ ]* \([0-9]*\).*/\1/p;q;}'
}
# agent — what Android knows of the Wi-Fi the phone is in, one long line.
agent() { dumpsys connectivity networks 2>/dev/null | grep "NetworkAgentInfo{.*InterfaceName: $STA " | head -1; }
netid() { agent | sed -n 's/.*NetworkAgentInfo{network{\([0-9]*\)}.*/\1/p'; }
# host — the Wi-Fi we are in: its number among the saved ones (wid) and its own server of names (own). Asked when it is another
# one, or while it does not work.
host() {
  now="$(ip -4 addr show "$STA" 2>/dev/null | sed -n 's/.*inet \([0-9./]*\).*/\1/p' | head -1) $(gw "$STA")"
  case $now in "$seen"|' '*|*' ') return;; esac
  seen=$now; moved=''
  # Only for another one: the devices have no way out until gate.
  if [ "$now" != "$last" ]; then
    ip route flush table $T 2>/dev/null; [ -z "$last" ] || say "another Wi-Fi, or another address in it"; last=$now; moved=1
  fi
  # The same Wi-Fi may name another server of names; an empty answer is not one.
  named=$(agent | sed -n 's/.*DnsAddresses: \[\([^]]*\)\].*/\1/p' | tr -d ' /' | tr ',' '\n' | grep -xE '[0-9]+(\.[0-9]+){3}' | head -1)
  [ -z "$named" ] && [ -z "$moved" ] || own=$named
  i=$(cmd wifi status 2>/dev/null | sed -n 's/.*Net ID: \([0-9][0-9]*\).*/\1/p' | head -1); wid=${i:-$wid}
}
clients() { ip neigh show dev "$AP" 2>/dev/null | grep -c -E 'REACHABLE|DELAY|PROBE|STALE'; }

# ---- the hotspot. Its name, password and band are those of Android's settings.
# conf NAME — a value from the file, with the marks of XML turned back into characters.
conf() { sed -n "s/.*name=\"$1\"[^>]*>\(.*\)<\/string>.*/\1/p; s/.*name=\"$1\" value=\"\([^\"]*\)\".*/\1/p" "$CONF" 2>/dev/null | head -1 | sed 's/&quot;/"/g; s/&apos;/'"'"'/g; s/&lt;/</g; s/&gt;/>/g; s/&amp;/\&/g'; }
name() { ssid=$(conf WifiSsid); [ -n "$ssid" ] || ssid=$(conf SSID); ssid=${ssid#\"}; echo "${ssid%\"}"; }
weak() { pass=$(conf Passphrase); [ -z "$pass" ] || [ "$pass" = "$(getprop odm.agn.hotspot_password)" ]; }
# ap_start [2] — with 2: in 2.4 GHz whatever the settings say; 5 GHz is not allowed everywhere.
ap_start() {
  ssid=${QIN_ROUTER_NAME:-$(name)}; pass=${QIN_ROUTER_PASS:-$(conf Passphrase)}
  [ -n "$ssid" ] && [ -n "$pass" ] || { echo "no name or password: Settings, hotspot"; return 1; }
  case ${1:+low}$(conf Band) in 2) band=5;; 3) band=any;; *) band=2;; esac
  # The way of Android's own switch comes first: a hotspot started by the command goes off after ten minutes with nobody on it,
  # whatever the settings say.
  got=''; [ -n "$1$QIN_ROUTER_NAME$QIN_ROUTER_PASS" ] || got=$(call wifi wifi framework-wifi startTetheredHotspot i32 0 s16 com.android.shell)
  case $got in *'(00000000 00000001'*) ;; *) cmd wifi start-softap "$ssid" wpa2 "$pass" -b $band >/dev/null 2>&1;; esac
  # Android makes the interface anew each time, with IPv6 on it.
  i=0; while [ ! -e "$V6" ] && [ $i -lt 20 ]; do i=$((i+1)); sleep 0.2; done; no_v6
}

ap_stop() {
  cmd wifi stop-softap >/dev/null 2>&1
  i=0; while ap_up && [ $i -lt 20 ]; do i=$((i+1)); sleep 0.5; done
  ! ap_up || { echo "the hotspot did not stop"; return 1; }
}

# call SERVICE MODULE JAR METHOD ARGUMENTS — what Android's commands do not have. The number of a method moves with updates of
# Android's modules, so it is read from the phone's own copy, by the name; without it nothing is called.
call() {
  svc=$1; j=$R/apex/com.android.$2/javalib/$3.jar; m=$4; shift 4
  [ -r "$j" ] && k=$(cksum < "$j") || return 1
  c=$(sed -n "s/^$m $k //p" "$D/codes" 2>/dev/null | head -1)
  if [ -z "$c" ]; then
    c=$("$R/apex/com.android.art/bin/dexdump" "$j" 2>/dev/null | sed -n "/name *: 'TRANSACTION_$m'/,/value *:/s/.*value *: *\([0-9][0-9]*\).*/\1/p")
    case $c in ''|*[!0-9]*) return 1;; esac
    echo "$m $k $c" >> "$D/codes"
  fi
  service call "$svc" "$c" "$@" 2>/dev/null
}

# ---- the only way out
# fence — closes every way for the hotspot but the chosen one. Before the hotspot is on, and again whenever a part of it is gone.
fence() {
  if ! direct; then ways=tun+; elif wifi; then ways=wlan+; else ways='ccmni+ wlan+'; fi
  ip rule | grep -q "^$T:.*iif $AP " || ip rule add iif "$AP" pref $T table $T
  ip rule | grep -q "^$((T+1)):.*iif $AP " || ip rule add iif "$AP" pref $((T+1)) unreachable
  # On its own list, put in front of Android's as one piece.
  iptables -w -t filter -N qin_router 2>/dev/null && {
    for o in $ways; do
      iptables -w -A qin_router -i "$AP" -o "$o" -j ACCEPT
      iptables -w -A qin_router -i "$o" -o "$AP" -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    done
    iptables -w -A qin_router -i "$AP" -j REJECT
    iptables -w -A qin_router -o "$AP" -j DROP
  }
  iptables -w -C FORWARD -j qin_router 2>/dev/null || iptables -w -I FORWARD -j qin_router
  # Packets are smaller inside a tunnel: without TCPMSS some sites open and others hang.
  for o in $ways; do
    rule nat POSTROUTING -o "$o" -j MASQUERADE
    rule mangle FORWARD -o "$o" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
  done
  # The phone's own answers about names would come from the operator. In somebody's Wi-Fi its own server is asked: only that one
  # knows the sign-in page, which then opens on any device of the hotspot; and some let no other be asked.
  dns=1.1.1.1
  if wifi; then
    ip rule | grep -q "^$ASK:" || ip rule add to $WHO uidrange 0-0 pref $ASK table $ASK
    host; ! direct || dns=${own:-$dns}
  fi
  old=$(cat "$D/dns" 2>/dev/null)
  [ "$old" = "$dns" ] || { [ -z "$old" ] || names unrule "$old"; echo "$dns" > "$D/dns"; }
  names rule "$dns"
  # Only IPv4 goes this way. Android can pass IPv6 on below iptables, so the hotspot has none at all.
  no_v6
  for c in FORWARD INPUT; do ip6tables -w -C $c -i "$AP" -j DROP 2>/dev/null || ip6tables -w -I $c -i "$AP" -j DROP; done
  echo 1 > "$FWD"
}
names() { for p in udp tcp; do "$1" nat PREROUTING -i "$AP" -p $p --dport 53 -j DNAT --to-destination "$2"; done; }
FWD=$R/proc/sys/net/ipv4/ip_forward; V6=$R/proc/sys/net/ipv6/conf/$AP/disable_ipv6
rule() { t=$1; c=$2; shift 2; iptables -w -t "$t" -C "$c" "$@" 2>/dev/null || iptables -w -t "$t" -I "$c" "$@"; }
unrule() { t=$1; c=$2; shift 2; while iptables -w -t "$t" -D "$c" "$@" 2>/dev/null; do :; done; }
no_v6() { [ ! -e "$V6" ] || echo 1 > "$V6"; }
# gate — the way out, when there is one; without it nothing is left in the table.
gate() {
  ! wifi || way "$(below)" $ASK
  t=$(out) && way "$t" $T || { ip route flush table $T 2>/dev/null; return 1; }
  # What is next to us in that Wi-Fi, its sign-in page for one, is not behind its gateway.
  ! direct || ! wifi || { l=$(routes | sed -n "s/^\([0-9.]*\/[0-9]*\) dev $STA .*/\1/p" | head -1); [ -z "$l" ] || ip route replace "$l" dev "$STA" table $T; }
}
# way INTERFACE TABLE
way() {
  [ -n "$1" ] || return 1
  g=$(gw "$1")
  # shellcheck disable=SC2086
  ip route replace default ${g:+via $g} dev "$1" ${g:+onlink} table "$2"
}
unfence() {
  for i in $T $((T+1)) $ASK; do while ip rule del pref "$i" 2>/dev/null; do :; done; done
  ip route flush table $T 2>/dev/null; ip route flush table $ASK 2>/dev/null
  unrule filter FORWARD -j qin_router; iptables -w -F qin_router 2>/dev/null; iptables -w -X qin_router 2>/dev/null
  for o in tun+ ccmni+ wlan+; do
    unrule nat POSTROUTING -o "$o" -j MASQUERADE
    unrule mangle FORWARD -o "$o" -p tcp --tcp-flags SYN,RST SYN -j TCPMSS --clamp-mss-to-pmtu
  done
  names unrule "$(cat "$D/dns" 2>/dev/null || echo 1.1.1.1)"; rm -f "$D/dns"
  for c in FORWARD INPUT; do while ip6tables -w -D $c -i "$AP" -j DROP 2>/dev/null; do :; done; done
  if [ -e "$V6" ]; then echo 0 > "$V6"; fi
}

# ---- the VPN
# Only the name of the tunnel is taken, from the name of its file.
tunnel() { for f in "$R/data/data/$VPN/files"/*.conf; do [ ! -f "$f" ] || { f=${f##*/}; echo "${f%.conf}"; return 0; }; done; return 1; }
vpn() { conn=$(tunnel) || return 1; am broadcast -a "$VPN.action.SET_TUNNEL_$1" -n "$VPN/.model.TunnelManager\$IntentReceiver" -e tunnel "$conn" >/dev/null 2>&1; }
# single — of several tunnels nobody here knows which one is up.
single() { many=0; for i in "$R/data/data/$VPN/files"/*.conf; do many=$((many+1)); done; [ $many -lt 2 ]; }

# ---- mobile data
get() { settings get global "$1"; }
data()  { svc data "$1"; }
plane() { cmd connectivity airplane-mode "$1" >/dev/null 2>&1; }

say() { echo "$(date '+%m-%d %H:%M:%S') $*" >> "$LOG"; [ "$(wc -l < "$LOG")" -lt 2000 ] || { tail -n 1000 "$LOG" > "$LOG.new" && mv "$LOG.new" "$LOG"; }; }

on() {
  # The way and the source are chosen after `off`. After a restart, or when it stopped by itself, they are those from before: a
  # Wi-Fi may be gone at this very moment, and that must not bring the SIM card in. By hand in a Wi-Fi it is always the Wi-Fi.
  old=$(cat "$VIA" "$SRC" 2>/dev/null | tr '\n' ' ')
  [ -e "$ON" ] || rm -f "$VIA" "$SRC"
  nvia=$(via); nsrc=$(src); [ "$1" = again ] || ! joined || nsrc=wifi
  # Another way, as after an update: nobody may be on the hotspot while there is no fence. Written down only when that is done.
  [ -z "$old" ] || [ "$old" = "$nvia $nsrc " ] || { ap_stop || return 1; unfence; }
  echo "$nvia" > "$VIA"; echo "$nsrc" > "$SRC"
  if [ ! -e "$D/was" ]; then echo "$(get airplane_mode_on) $(get mobile_data) $(tun >/dev/null && echo 1 || echo 0) $(cat "$FWD") $(get wifi_on)" > "$D/was"; fi
  : > "$ON"
  fence
  # In a Wi-Fi mobile data is off, so that nothing of the phone's goes by it either, and airplane mode stays as it is.
  if wifi; then data disable; else [ "$(get airplane_mode_on)" != 1 ] || plane disable; data enable; fi
  # Asleep, the phone would neither watch nor answer in time.
  echo qin-router > "$R/sys/power/wake_lock"
  # Any tunnel of the app that is up already is the one to use.
  direct || tun >/dev/null || vpn UP
  ap_up || ap_start || { off; return 1; }
  say on; echo "down down down" > "$D/state"
  # Not `||` and `&` in one line: that leaves a copy of this shell waiting, with the lock in its hands.
  if [ -z "$QIN_NO_WATCH" ]; then setsid /system/bin/sh "$0" watch </dev/null >/dev/null 2>&1 9>&- & fi
}

off() {
  # First nobody is on the hotspot, then the fence goes. The watch waits for the lock meanwhile and finds itself not needed.
  ap_stop || return 1
  rm -f "$ON" "$D/pid" "$D/state"
  a=''; m=''; v=''; f=''; net=''; [ ! -s "$D/was" ] || read -r a m v f net < "$D/was"
  # A tunnel that was up before the router stays up.
  direct || [ "$v" = 1 ] || vpn DOWN
  unfence; wifi; w=$?; rm -f "$VIA" "$SRC"
  if [ -s "$D/was" ]; then
    # Not while Android shares by the cable or Bluetooth too.
    [ "$f" != 0 ] || dumpsys tethering 2>/dev/null | grep -q '^ *[a-z0-9-]* - TetheredState' || echo 0 > "$FWD"
    if [ "$m" = 0 ]; then data disable; elif [ $w = 0 ]; then data enable; fi
    [ "$a" != 1 ] || [ "$(get airplane_mode_on)" = 1 ] || {
      plane enable
      # Airplane mode takes Wi-Fi away (3 in wifi_on), also one that was on in it before (2).
      case $net in 1|2) i=0; until [ "$(get wifi_on)" = 3 ] || [ $i = 10 ]; do i=$((i+1)); sleep 0.5; done; svc wifi enable;; esac
    }
    rm -f "$D/was"
  fi
  echo qin-router > "$R/sys/power/wake_unlock"
  say off
}

# rest — till the next look. The hotspot is seen every second, for nothing: in seven seconds without it an iPhone is gone to
# another network it knows, in four it is not. One that has just come up is looked at in a second too; one that did not, in its turn.
rest() { k=0; while [ $k -lt 5 ]; do k=$((k+1)); sleep "$STEP"; if [ $a = up ]; then air || return 0; else [ $noap != 0 ] && ! ap_up || return 0; fi; done; }
# air — the hotspot is on the air. Without a new process; a fallen one keeps its interface for a while, "down".
fell() { [ "$a" = up ] && ! air && ! ap_up; }
air() { o=''; { read -r o < "$NETS/$AP/operstate"; } 2>/dev/null; [ "$o" = up ]; }

# watch — every few seconds: is each part there, and does a packet come back? What is gone is put up again, the gentle way first.
watch() {
  echo $$ > "$D/pid"; noap=0; bad=0; rx=''; seen=''; last=''; asked=0; page=''; at_hotspot=''; at_vpn=''; at_net=''
  while :; do
    # Under the lock, so that `off` never meets a hotspot that is being put up again.
    lock; [ -e "$ON" ] && [ "$(cat "$D/pid")" = $$ ] || return 0
    fence; now=$(cut -d. -f1 "$R/proc/uptime"); w=''; a=up; v=up; n=up; ! direct || v=-
    if ap_up; then noap=0; else noap=$((noap+1)); a=down; w=hotspot; fi
    # Each part has its own count of looks: one that fell must not wait for the other's turn.
    # The hotspot first: a look at a network that is silent takes seconds.
    # The second try comes at the next look, the others every fourth.
    [ $noap != 2 ] && [ $((noap%4)) != 1 ] || { cmd wifi stop-softap; ! air || sleep 1; if [ $noap = 1 ]; then ap_start; else ap_start 2; fi; ! ap_up || noap=0; } >/dev/null 2>&1
    if gate && out_ok; then bad=0
    elif fell; then exec 9>&-; continue
    elif direct; then [ "$n" != up ] || n=down; w="$w net"
    # Of several tunnels a silent one stays, and only the owner can choose another.
    elif net_ok; then v=down; ! tun >/dev/null || single || v=silent; w="$w vpn"
    else v=down; w="$w net"; fi
    # The Wi-Fi is asked again once a minute too.
    [ $n = up ] && [ $((now-asked)) -lt 60 ] || { seen=''; asked=$now; }
    w=${w# }; echo "$a $v $n" > "$D/state"
    for q in hotspot vpn net; do
      eval "z=\$at_$q"
      case " $w " in
        *" $q "*) [ -n "$z" ] || { eval "at_$q=$now"; say "lost: $q"; };;
        # Without the network below it nobody knows whether the VPN is back.
        *) [ -z "$z" ] || { [ $q = vpn ] && [ $n != up ]; } || { eval "at_$q="; say "back after $((now-z)) s: $q"; };;
      esac
    done
    # Android looks at a Wi-Fi once, when it joins it: told that this has changed, it shows its own "Sign in", or takes it away.
    if [ $n = portal ]; then [ -n "$page" ] || { page=1; say "the Wi-Fi asks to sign in"; tell 0; }
    elif [ $n = up ] && [ -n "$page" ]; then page=''; tell 1; fi
    [ "$n$v" = up- ] || [ "$n$v" = upup ] || { bad=$((bad+1)); mend; }
    exec 9>&-
    # Every packet wakes the modem. With nobody on the hotspot it is asked now and then; the hotspot itself is seen for nothing.
    j=0; while rest; j=$((j+1)); [ -z "$w" ] && [ $j -lt 6 ] && ap_up && [ "$(clients)" = 0 ]; do :; done
  done
}

# mend — the way out: by what is missing and for how many looks. A lost packet is not a reason to tear a tunnel down.
mend() {
  case $w in
    *vpn*) if ! tun >/dev/null; then [ $((bad%3)) != 1 ] || vpn UP
      # Of several, a silent one stays: the first by name would take the place of the one the owner chose.
      elif [ $((bad%6)) = 0 ] && single; then say "VPN restarted"; vpn DOWN; sleep 1; vpn UP; fi;;
    # A Wi-Fi without internet is not ours to mend. One that is gone is looked for; Android may have put it aside for having no
    # internet, for minutes, so now and then it is told to join.
    *net*) if wifi; then joined || { [ $((bad%3)) != 1 ] || cmd wifi start-scan >/dev/null 2>&1; [ $((bad%6)) != 0 ] || rejoin; }
      # Not by airplane mode: it takes the hotspot down too, for twenty seconds.
      else [ $((bad%12)) != 0 ] || { say "mobile data restarted"; data disable; sleep 2; data enable; }; fi;;
  esac
}
rejoin() { [ -z "$wid" ] || { say "told to join the Wi-Fi"; call wifi wifi framework-wifi enableNetwork i32 "$wid" i32 1 s16 com.android.shell >/dev/null; }; }
# tell 0|1 — tells Android that the Wi-Fi has no internet, or has it again. It looks for itself then.
tell() { i=$(netid); [ -z "$i" ] || call connectivity tethering framework-connectivity reportNetworkConnectivity i32 1 i32 "$i" i32 "$1" >/dev/null; }
page() {
  case $(agent) in *CAPTIVE_PORTAL*) ;; *) tell 0; j=0; until [ $j = 10 ] || case $(agent) in *CAPTIVE_PORTAL*) ;; *) false;; esac; do j=$((j+1)); sleep 0.5; done;; esac
  case $(agent) in *CAPTIVE_PORTAL*) case $(call connectivity tethering framework-connectivity startCaptivePortalApp i32 1 i32 "$(netid)") in *'(00000000 '*) return;; esac;; esac
  # Its line in Android's list of networks opens the page too.
  am start -a android.settings.WIFI_SETTINGS >/dev/null 2>&1
}

status() {
  [ -e "$ON" ] || { echo "off $(via) $(src)"; return; }
  p=$(cat "$D/pid" 2>/dev/null); [ -n "$p" ] && tr '\0' ' ' 2>/dev/null < "$R/proc/$p/cmdline" | grep -q 'qin-router.* watch' || { echo dead; return; }
  # Switched on without a Wi-Fi, it may have only a Wi-Fi to share later: said as it is.
  s=$(src); read -r _ _ n < "$D/state"; [ "$s$n" != simup ] || case $(below) in wlan*) s=wifi;; esac
  echo "on $(cat "$D/state") $(clients) $(via) $s"
}

boot() {
  until [ "$(getprop sys.boot_completed)" = 1 ] && [ "$(getprop sys.user.0.ce_available)" = true ]; do sleep 2; done
  [ ! -e "$ON" ] || on again
}

# Android's sh keeps its own 9 from the commands it runs, so flock gets a copy; the lock is the same.
lock() { exec 9> "$D/lock"; flock 8 8>&9; }

case ${1:-boot} in
  status) status; exit;;
  watch) watch; exit;;
  via) via; exit;;
  src) src; exit;;
  page) page; exit;;
  name) name; exit;;
  weak) weak; exit;;
  log) cat "$LOG" 2>/dev/null; exit;;
  on|off|boot) ;;
  *) sed -n '5,17p' "$0"; exit 1;;
esac
umask 077; mkdir -p "$D"; lock
"${1:-boot}"
