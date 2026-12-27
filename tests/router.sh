# shellcheck shell=bash
# shellcheck disable=SC2016
# The Wi-Fi router, without a phone. tests/run.sh reads this file: `is`, `stub` and $W are from there.

# --- the Wi-Fi router: its rules are kept in files here, one line a rule, as iptables and ip would keep them
Q=$W/rt; mkdir -p "$Q"/data/{adb/qin-router,data/org.amnezia.awg/files,misc/apexdata/com.android.wifi} "$Q"/sys/{power,class/net/ap0} "$Q"/proc/{1,sys/net/ipv4,sys/net/ipv6/conf/ap0}
echo up > "$Q/sys/class/net/ap0/operstate"
: > "$Q/data/data/org.amnezia.awg/files/home.conf"; echo '100.0 1' > "$Q/proc/uptime"; echo 0 > "$Q/proc/sys/net/ipv6/conf/ap0/disable_ipv6"; : > "$Q/rules"; : > "$Q/set"; : > "$Q/did"
cat > "$Q/data/misc/apexdata/com.android.wifi/WifiConfigStoreSoftAp.xml" <<'XML'
<string name="WifiSsid">&quot;Tom &amp; Co&quot;</string>
<string name="Passphrase">a&lt;b c&apos;d1</string>
<int name="Band" value="1" />
XML
mkdir "$Q/bin"
qs() { printf '#!/bin/bash\nQ=%q\n%s\n' "$Q" "$2" > "$Q/bin/$1"; chmod +x "$Q/bin/$1"; }
tables='t=filter; [ "$1" != -w ] || shift; [ "$1" != -t ] || { t=$2; shift 2; }; o=$1; shift; l="$me $t $*"
case $o in
  -N) ! grep -qxF "$me $t new $1" $Q/rules && echo "$me $t new $1" >> $Q/rules;; -C) grep -qxF -- "$l" $Q/rules;; -A|-I) echo "$l" >> $Q/rules;;
  -D) grep -qxF -- "$l" $Q/rules && { grep -vxF -- "$l" $Q/rules > $Q/r; cp $Q/r $Q/rules; };; -F|-X) grep -v "$me $t.* $1" $Q/rules > $Q/r; cp $Q/r $Q/rules;; esac'
qs iptables "me=v4; $tables"; qs ip6tables "me=v6; $tables"
qs ip 'case "$*" in
  "rule") sed -n "s/^rule iif ap0 pref \([0-9]*\) /\1: from all iif ap0 /p; s/^rule to 1.0.0.1 .* pref \([0-9]*\) /\1: from all to 1.0.0.1 /p" $Q/rules;; "rule add "*) shift 2; echo "rule $*" >> $Q/rules;;
  "rule del pref "*) grep -q "pref $4 " $Q/rules && { grep -v "pref $4 " $Q/rules > $Q/r; cp $Q/r $Q/rules; };;
  "route replace default "*) case $* in *5102) echo "$*" > $Q/ask;; *) echo "$*" > $Q/way;; esac;; "route replace "*) echo "$*" > $Q/near;; "route flush table 5100") echo "way flushed" >> $Q/did; rm -f $Q/way;;
  "route show table all") [ -e $Q/nosim ] || echo "default via 10.0.0.1 dev ccmni0 table 1010 proto static"
    [ ! -e $Q/way ] || sed "s/^route replace //" $Q/way
    [ ! -e $Q/wlan ] || { echo "default via $(cat $Q/wlan).1 dev wlan0 table 1021 proto static"; echo "$(cat $Q/wlan).0/24 dev wlan0 table 1021 proto static scope link"; };;
  *"addr show wlan0") [ ! -e $Q/wlan ] || echo "    inet $(cat $Q/wlan).7/24 brd";;
  *"addr show ap0") [ ! -e $Q/ap ] || echo "    inet 192.168.43.1/24";; "neigh show dev ap0") cat $Q/people 2>/dev/null;; esac'
qs cmd 'echo "cmd $*" >> $Q/did; case $2 in start-softap) grep -c . $Q/rules > $Q/fenced-before; [ -e $Q/broken ] || : > $Q/ap;; stop-softap) [ -e $Q/stuck ] || rm -f $Q/ap; grep -c . $Q/rules > $Q/fenced-after;; status) echo "WifiInfo: SSID: x, Net ID: 4, Metered";; airplane-mode) [ $3 = enable ] && echo 1 > $Q/plane || echo 0 > $Q/plane;; esac; true'
qs am 'case $* in *_UP*) mkdir -p $Q/sys/class/net/tun0/statistics; echo 0 > $Q/sys/class/net/tun0/statistics/rx_packets; echo "vpn up" >> $Q/did;; *_DOWN*) rm -rf $Q/sys/class/net/tun0; echo "vpn down" >> $Q/did;; esac'
qs dumpsys '[ "$1" != connectivity ] || { [ ! -e $Q/wlan ] || echo "NetworkAgentInfo{network{104}  handle{9}  ni{WIFI CONNECTED extra: }  lp{{InterfaceName: wlan0 LinkAddresses: [ fe80::1/64,$(cat $Q/wlan).7/24 ] DnsAddresses: [ $(cat $Q/ns 2>/dev/null || echo /fe80::1,/$(cat $Q/wlan).53,/8.8.8.8) ] Domains: null}}  nc{[ Transports: WIFI Capabilities: INTERNET$(cat $Q/caps 2>/dev/null) ]}}"; exit; }; if [ "$1" = tethering ]; then echo "  Tether state:"; [ ! -e $Q/usb ] || echo "    rndis0 - TetheredState - lastError = 0"; exit; fi; echo "VPNs:"; echo "  0: $(cat $Q/owner)"'; echo org.amnezia.awg > "$Q/owner"; echo 0 > "$Q/proc/sys/net/ipv4/ip_forward"
qs ping 'echo "asked $2" >> $Q/did; [ ! -e $Q/fall ] || { rm $Q/fall $Q/ap; echo down > $Q/sys/class/net/ap0/operstate; }; case $2 in tun*) [ ! -e $Q/novpn ];; wlan*) [ ! -e $Q/noping ];; *) [ ! -e $Q/nosim ];; esac'
echo 1 > "$Q/plane"; echo 3 > "$Q/wifi_on"; qs settings 'case $3 in airplane_mode_on) cat $Q/plane;; wifi_on) if [ "$(cat $Q/plane)" = 1 ]; then cat $Q/wifi_on; else echo 1; fi;; *) cat $Q/mobile 2>/dev/null || echo 0;; esac'; qs svc 'echo "svc $*" >> $Q/did'; qs getprop ''; qs flock ''
# Each rest between two looks of the watch, five sleeps, is one line of $Q/life: what happens to the phone in its first sleep. After the last one it is switched off.
qs sleep '[ "$1" = 1.0 ] || exit 0; echo slept >> $Q/did; n=$(($(cat $Q/tick)+1)); echo $n > $Q/tick; [ $((n%5)) = 1 ] || exit 0; [ -s $Q/life ] || { rm -f $Q/data/adb/qin-router/on; exit 0; }; c=$(head -1 $Q/life); sed 1d $Q/life > $Q/r; cp $Q/r $Q/life; cd $Q; eval "$c"'
router() { PATH=$Q/bin:$PATH QIN_ROUTER_ROOT=$Q QIN_NO_WATCH=1 QIN_ROUTER_STEP=1.0 sh scripts/qin-router.sh "$@"; }
life() { : > "$Q/did"; echo 0 > "$Q/tick"; rm -f "$Q/data/adb/qin-router/log"; printf '%s\n' "$@" > "$Q/life"; router watch; : > "$Q/data/adb/qin-router/on"; }
log() { router log | cut -d' ' -f3- | tr '\n' ','; }
is "router: off at first; the name as the owner wrote it" "$(router status) $(router name)" "off vpn sim Tom & Co"
router on; is "router: on, with the password as it is" "$(grep -c "^cmd wifi start-softap Tom & Co wpa2 a<b c'd1 -b 2$" "$Q/did") $(cut -d' ' -f1 "$Q/data/adb/qin-router/was")" "1 1"
is "router: the fence stands before the hotspot starts" "$([ "$(cat "$Q/fenced-before")" -ge 14 ] && echo yes)" yes
# In this order: the VPN's table, then nothing. Whatever is not for the VPN is refused.
is "router: past the VPN there is no way" "$(grep -cE '^rule iif ap0 pref 5100 table 5100$|^rule iif ap0 pref 5101 unreachable$|^v4 filter qin_router -i ap0 -j REJECT$|^v6 filter (FORWARD|INPUT) -i ap0 -j DROP$' "$Q/rules") $(cat "$Q/proc/sys/net/ipv6/conf/ap0/disable_ipv6")" "5 1"
is "router: names are asked through the VPN" "$(grep -c '^v4 nat PREROUTING -i ap0 -p .* --dport 53 -j DNAT' "$Q/rules")" 2
rules=$(sort "$Q/rules"); life true true true true true true true
is "router: all well: no breaks, no rule twice, the modem is woken every 30 s with nobody there" "$(log) $([ "$rules" = "$(sort "$Q/rules")" ] && echo same) $(grep -c asked "$Q/did") $(cat "$Q/way")" " same 2 route replace default dev tun0 table 5100"
echo '192.168.43.7 lladdr 0 REACHABLE' > "$Q/people"; life true true
is "router: somebody there: a look every 5 s" "$(grep -c asked "$Q/did")" 3
echo $$ > "$Q/data/adb/qin-router/pid"; mkdir "$Q/proc/$$"; printf 'sh\0/x/qin-router.sh\0watch\0' > "$Q/proc/$$/cmdline"; is "router: the state for the screen" "$(router status)" "on up up up 1 vpn sim"
printf 'other\0' > "$Q/proc/$$/cmdline"; is "router: its number went to another program: said" "$(router status)" dead
rm -r "${Q:?}/proc/$$"; is "router: nobody watches it: said" "$(router status)" dead
life 'rm ap; echo "down up up" > data/adb/qin-router/state' 'cp data/adb/qin-router/state seen'; is "router: the hotspot fell: the internet is still said to be there" "$(cat "$Q/seen")" "down up up"
life 'echo other.app > owner' 'cat way > left 2>/dev/null; echo org.amnezia.awg > owner'
is "router: the VPN of another app is not ours: no way out by it" "$(log | tr -d '0-9') $(cat "$Q/left")" "lost: vpn,back after  s: vpn, "
life 'touch novpn nosim fall' true 'rm novpn nosim'; echo up > "$Q/sys/class/net/ap0/operstate"
is "router: the hotspot falls while the internet is asked: not after all the questions" "$(sed '/start-softap/q' "$Q/did" | grep -c 'asked tun0')" 2
life 'rm ap; echo 300.0 1 > proc/uptime' ': > novpn; echo 310.0 1 > proc/uptime' 'rm novpn; echo 330.0 1 > proc/uptime'
is "router: one break after another: each with its own time" "$(log)" "lost: hotspot,back after 10 s: hotspot,lost: vpn,back after 20 s: vpn,"; echo '100.0 1' > "$Q/proc/uptime"
is "router: the hotspot is not left waiting while the operator is silent" "$(life ': > nosim; : > novpn' true true 'rm ap' true; grep -c start-softap "$Q/did"; rm "$Q/nosim" "$Q/novpn")" 1
life 'rm ap; echo 107.0 1 > proc/uptime' 'echo 113.0 1 > proc/uptime'
is "router: the hotspot fell: put up again, with the time" "$(log)" "lost: hotspot,back after 6 s: hotspot,"
life 'rm ap; echo down > sys/class/net/ap0/operstate'; echo up > "$Q/sys/class/net/ap0/operstate"
is "router: it is seen in a second, not at the next look" "$(sed '/start-softap/q' "$Q/did" | grep -c slept)" 1
life 'rm ap; echo down > sys/class/net/ap0/operstate; echo 0 > tick' 'rm ap'; echo up > "$Q/sys/class/net/ap0/operstate"
is "router: it fell again at once: put up again at once" "$(grep -c start-softap "$Q/did") $(awk '/start-softap/ && ++n == 2 {exit} /slept/ {print}' "$Q/did" | grep -c .)" "2 2"
life 'rm -r sys/class/net/tun0; echo 200.0 1 > proc/uptime' 'echo 206.0 1 > proc/uptime'
is "router: the VPN is gone: connected again" "$(log) $(grep -c 'vpn up' "$Q/did")" "lost: vpn,back after 6 s: vpn, 1"
life ': > novpn' true true true true true 'rm novpn'
is "router: a silent VPN is restarted, once, not at the first look" "$(log | tr -d '0-9') $(grep -c 'vpn down' "$Q/did")" "lost: vpn,VPN restarted,back after  s: vpn, 1"
life ': > novpn; : > nosim' true true true 'rm novpn nosim'
is "router: no operator: the VPN is left alone" "$(log | tr -d '0-9') $(grep -c 'vpn' "$Q/did")" "lost: net,back after  s: net, 0"
router off; is "router: off, as before: rules, airplane mode, mobile data" "$(grep -vc ' new ' "$Q/rules")$(cat "$Q/way" 2>/dev/null) $(grep -cE '^svc data disable$|airplane-mode enable$|^vpn down$' "$Q/did") $(router status)" "0 3 off vpn sim"
router on; router off; is "router: off: a Wi-Fi that was off stays off" "$(grep -c "svc wifi" "$Q/did")" 0; echo 2 > "$Q/wifi_on"; router on; router off; is "router: off: Wi-Fi that was on in airplane mode is on again" "$(tail -1 "$Q/did")" "svc wifi enable"; echo 3 > "$Q/wifi_on"
router on; router off; router off; is "router: off: packets are not passed on any more" "$(cat "$Q/proc/sys/net/ipv4/ip_forward")" 0
PATH=$Q/bin:$PATH am _UP_; : > "$Q/did"; router on; router off; is "router: a VPN that was up before stays up" "$(grep -c vpn "$Q/did") $([ -e "$Q/sys/class/net/tun0" ] && echo up)" "0 up"
router on; : > "$Q/data/data/org.amnezia.awg/files/work.conf"; life ': > novpn' true true true true true 'rm novpn'
is "router: one of two tunnels is silent: the other one is not put in its place" "$(grep -c vpn "$Q/did") $(log | tr -d '0-9')" "0 lost: vpn,back after  s: vpn,"
life ': > novpn' true 'cat data/adb/qin-router/state > seen; rm novpn'; is "router: one of two is silent: the owner is told to choose" "$(cat "$Q/seen")" "up silent up"
life 'rm -r sys/class/net/tun0' true; is "router: none of the two is up: the first one is connected" "$(grep -c 'vpn up' "$Q/did")" 1; rm "$Q/data/data/org.amnezia.awg/files/work.conf"; router off; rm -r "$Q/sys/class/net/tun0"
router on; : > "$Q/usb"; router off; is "router: off: another hotspot of Android keeps its internet" "$(cat "$Q/proc/sys/net/ipv4/ip_forward")" 1; rm "$Q/usb"; echo 0 > "$Q/proc/sys/net/ipv4/ip_forward"
is "router: the fence goes only after the hotspot" "$([ "$(cat "$Q/fenced-after")" -ge 14 ] && echo yes)" yes
: > "$Q/did"; : > "$Q/data/adb/qin-router/on"; qs getprop 'case $1 in sys.boot_completed) echo 1;; sys.user.0.ce_available) echo true;; esac'
router boot; is "router: after a restart it is on again" "$(grep -c start-softap "$Q/did")" 1; router off
: > "$Q/did"; router boot; is "router: it was off: a restart leaves it off" "$(grep -c . "$Q/did")" 0
: > "$Q/data/adb/qin-router/on"; echo vpn > "$Q/data/adb/qin-router/via"; rm "$Q/data/data/org.amnezia.awg/files/home.conf"
router boot; is "router: it went through the VPN: a restart without one does not let it go straight" "$(router via) $(grep -c '^v4 filter qin_router -i ap0 -o ccmni' "$Q/rules")" "vpn 0"; router off
: > "$Q/did"; router on; is "router: no VPN in the app: straight to the operator, and nowhere else" "$(router via) $(grep -cE '^v4 filter qin_router -i ap0 -(o (ccmni|wlan)[+] -j ACCEPT|j REJECT)$|^v4 nat POSTROUTING -o ccmni[+] -j MASQUERADE$' "$Q/rules") $(grep -c 'vpn' "$Q/did")" "direct 4 0"
: > "$Q/data/data/org.amnezia.awg/files/home.conf"; life ': > nosim; echo 300.0 1 > proc/uptime' 'rm nosim; echo 306.0 1 > proc/uptime'
is "router: straight: the operator fell and came back" "$(log) $(cat "$Q/way") $(cat "$Q/data/adb/qin-router/state")" "lost: net,back after 6 s: net, route replace default via 10.0.0.1 dev ccmni0 onlink table 5100 up - up"
is "router: a VPN added meanwhile waits for the next switching on" "$(router via) $(router off; router via)" "direct vpn"
is "router: off after straight: no rules left" "$(grep -vc ' new ' "$Q/rules")" 0
# In a Wi-Fi. The question to the internet is answered by what is in $Q/page; without that file, by nothing.
qs timeout 'shift; exec "$@"'; qs nc 'IFS= read -r l; echo "asked $1 $l" >> $Q/did; [ ! -s $Q/page ] || { printf "HTTP/1.1 %s x\r\nLocation: /login\r\n\r\n" "$(cat $Q/page)"; }'
mkdir -p "$Q"/apex/com.android.{art/bin,wifi/javalib,tethering/javalib}; echo 1 > "$Q/apex/com.android.wifi/javalib/framework-wifi.jar"; echo 1 > "$Q/apex/com.android.tethering/javalib/framework-connectivity.jar"
qs dexdump 'echo read >> $Q/dumped; n=40; for m in factoryReset startTetheredHotspot startTetheredHotspotX enableNetwork reportNetworkConnectivity startCaptivePortalApp; do n=$((n+1)); printf "    #1              : (in Lx;)\n      name          : \047TRANSACTION_%s\047\n      type          : \047I\047\n      access        : 0x0018 (STATIC FINAL)\n      value         : %s\n" $m $n; done'; mv "$Q/bin/dexdump" "$Q/apex/com.android.art/bin/"
qs service 'echo "service $*" >> $Q/did; case "$3" in 42) : > $Q/ap;; esac; echo "Result: Parcel(00000000 00000001   ........)"'
mv "$Q/data/data/org.amnezia.awg/files/home.conf" "$Q/home.conf"; echo 1 > "$Q/plane"; echo 1 > "$Q/mobile"; echo 192.168.7 > "$Q/wlan"; echo 204 > "$Q/page"; : > "$Q/did"; rm -f "$Q/data/adb/qin-router/was"
router on; is "router: in a Wi-Fi: mobile data off, airplane mode untouched, no way but the Wi-Fi" "$(router src) $(grep -cE '^svc data disable$' "$Q/did") $(grep -c 'airplane\|data enable' "$Q/did") $(grep -c 'ccmni' "$Q/rules")" "wifi 1 0 0"
is "router: the hotspot is started as Android's own switch does it, by the number of exactly that method" "$(grep softap "$Q/did"; grep '^service' "$Q/did")" "service call wifi 42 i32 0 s16 com.android.shell"
router off; router on; is "router: the number is looked up once" "$(grep -c . "$Q/dumped")" 1
echo 2 > "$Q/apex/com.android.wifi/javalib/framework-wifi.jar"; router off; router on; is "router: Android was updated: looked up again" "$(grep -c . "$Q/dumped")" 2
is "router: names are asked where the Wi-Fi asks them, its neighbours are not behind the gateway" "$(router src; life true; grep -c 'DNAT --to-destination 192.168.7.53$' "$Q/rules"; cat "$Q/way" "$Q/near" "$Q/ask")" "wifi
2
route replace default via 192.168.7.1 dev wlan0 onlink table 5100
route replace 192.168.7.0/24 dev wlan0 table 5100
route replace default via 192.168.7.1 dev wlan0 onlink table 5102"
life true true; is "router: the internet is asked for its empty page, not guessed by what comes in" "$(grep -c 'asked 1.0.0.1 GET /generate_204' "$Q/did") $(grep -c 'asked wlan0' "$Q/did") $(log)" "3 0 "
life 'echo 302 > page' true 'cat data/adb/qin-router/state > seen; echo 204 > page' true
is "router: the Wi-Fi asks to sign in: said, though ping goes through; Android is told, once each way" "$(cat "$Q/seen") $(log | tr -d '0-9') $(grep '^service' "$Q/did" | tr '\n' ,)" "up - portal lost: net,the Wi-Fi asks to sign in,back after  s: net, service call connectivity 45 i32 1 i32 104 i32 0,service call connectivity 45 i32 1 i32 104 i32 1,"
life 'rm page; echo "&CAPTIVE_PORTAL&x" > caps' 'cat data/adb/qin-router/state > seen; rm caps; echo 204 > page' true; is "router: silence, and Android knows of a sign-in page: said too" "$(cat "$Q/seen")" "up - portal"
life 'rm page; : > noping' 'cat data/adb/qin-router/state > seen' true true true true true true true true true true true 'rm noping; echo 204 > page'
is "router: no internet in the Wi-Fi: waited for, mobile data is left alone" "$(cat "$Q/seen") $(grep -c '^svc\|start-scan\|^service' "$Q/did")" "up - down 0"
life 'mv wlan gone; : > noping' 'cat way > left 2>/dev/null' true true true true true 'mv gone wlan; rm noping' true
is "router: the Wi-Fi is gone: no way out by the SIM card, it is looked for and joined again" "$(cat "$Q/left") $(grep -c '^svc' "$Q/did") $(grep -c start-scan "$Q/did") $(grep '^service' "$Q/did") $(log | tr -d '0-9')" " 0 3 service call wifi 44 i32 4 i32 1 s16 com.android.shell lost: net,told to join the Wi-Fi,back after  s: net,"
life 'echo 10.1.2 > wlan' true; is "router: another Wi-Fi: its own names and gateway, nothing left of the first" "$(grep -c 'DNAT.*10.1.2.53$' "$Q/rules") $(grep -c 'DNAT' "$Q/rules") $(cat "$Q/way")" "2 2 route replace default via 10.1.2.1 dev wlan0 onlink table 5100"
life 'echo /10.1.2.75 > ns; echo 500.0 1 > proc/uptime' true true; is "router: the same Wi-Fi names another server of names: asked there, the way out stays" "$(grep -c 'DNAT.*10.1.2.75$' "$Q/rules") $(grep -c 'DNAT' "$Q/rules") $(grep -c 'way flushed' "$Q/did")" "2 2 1"; echo '100.0 1' > "$Q/proc/uptime"
life 'echo 10.1.3 > wlan; echo /fe80::1 > ns' true; is "router: a Wi-Fi without a server of names we can ask: the open one" "$(grep 'DNAT' "$Q/rules" | sed 's/.* //' | sort | uniq -c | tr -s ' ')" " 2 1.1.1.1"; rm "$Q/ns"; echo 10.1.2 > "$Q/wlan"
: > "$Q/did"; echo '&CAPTIVE_PORTAL' > "$Q/caps"; router page; is "router: the sign-in page is opened by Android" "$(cat "$Q/did")" "service call connectivity 46 i32 1 i32 104"
rm "$Q/caps"; qs am 'echo "am $*" >> $Q/did'; : > "$Q/did"; router page; is "router: Android knows of no page: its list of networks" "$(grep -c '^am start -a android.settings.WIFI_SETTINGS$' "$Q/did")" 1
rm -f "$Q/ap"; life 'rm -f ap; rm -r apex' true; is "router: without the numbers the old command does it" "$(grep -c start-softap "$Q/did")" 1
: > "$Q/did"; router off; is "router: off after a Wi-Fi: no rules, mobile data as before" "$(grep -vc ' new ' "$Q/rules") $(grep '^svc\|airplane' "$Q/did")" "0 svc data enable"
router on; mv "$Q/wlan" "$Q/gone"; : > "$Q/did"; router on; is "router: it stopped by itself, the Wi-Fi is gone, switched on again: still no SIM card" "$(router src) $(grep -c 'data enable\|airplane' "$Q/did") $(grep -c ccmni "$Q/rules")" "wifi 0 0"; mv "$Q/gone" "$Q/wlan"
rm "$Q/data/adb/qin-router/src"; : > "$Q/did"; grep -c . "$Q/rules" > "$Q/n"; : > "$Q/fenced-after"; router boot; is "router: updated while it was on: the hotspot stops before the fence changes" "$(cmp "$Q/n" "$Q/fenced-after" && echo whole) $(grep -c stop-softap "$Q/did") $([ -e "$Q/ap" ] && echo again)" "whole 1 again"
router off; mv "$Q/wlan" "$Q/gone"; router on; mv "$Q/gone" "$Q/wlan"; router boot; is "router: on the SIM card, after a restart in a Wi-Fi: the same" "$(router src)" sim
echo $$ > "$Q/data/adb/qin-router/pid"; mkdir "$Q/proc/$$"; printf 'sh\0/x/qin-router.sh\0watch\0' > "$Q/proc/$$/cmdline"; echo 'up - up' > "$Q/data/adb/qin-router/state"
is "router: on the SIM card, but only a Wi-Fi is there: said as it is" "$(router status | cut -d' ' -f6-) $(: > "$Q/nosim"; router status | cut -d' ' -f6-)" "direct sim direct wifi"; rm -r "$Q/nosim" "${Q:?}/proc/$$"
: > "$Q/stuck"; router on >/dev/null; is "router: the hotspot does not stop: nothing is changed" "$(router src) $(grep -c ccmni "$Q/rules" | sed 's/[1-9][0-9]*/kept/')" "sim kept"; rm "$Q/stuck"
: > "$Q/did"; router on; is "router: on the SIM card, switched on by hand in a Wi-Fi: the Wi-Fi" "$(router src) $(grep -c 'data enable' "$Q/did") $(grep -c 'data disable' "$Q/did") $(grep -c ccmni "$Q/rules")" "wifi 0 1 0"
echo 302 > "$Q/page"; life true true true; is "router: while a sign-in page waits, the way out is not taken away at each look" "$(grep -c 'way flushed' "$Q/did")" 1; echo 204 > "$Q/page"
sed 's/.*Band.*//' "$Q/data/misc/apexdata/com.android.wifi/WifiConfigStoreSoftAp.xml" > "$Q/x"; cp "$Q/x" "$Q/data/misc/apexdata/com.android.wifi/WifiConfigStoreSoftAp.xml"; life 'rm ap; : > broken; rm -rf apex' true 'rm broken' true true true; is "router: no band in the settings: the second try is in 2.4 GHz too" "$(grep -c 'start-softap.*-b 2$' "$Q/did") $(grep -c 'start-softap.*-b 5$' "$Q/did")" "3 0"
router off
rm "$Q/wlan"; : > "$Q/data/adb/qin-router/on"; echo wifi > "$Q/data/adb/qin-router/src"; echo direct > "$Q/data/adb/qin-router/via"; : > "$Q/did"
router boot; is "router: after a restart, before the Wi-Fi is there: still no SIM card" "$(router src) $(grep -c 'data enable' "$Q/did") $(grep -c ccmni "$Q/rules")" "wifi 0 0"; router off
mv "$Q/home.conf" "$Q/data/data/org.amnezia.awg/files/"; echo 192.168.7 > "$Q/wlan"; router on; life true 'echo 500.0 1 > proc/uptime' true; is "router: by the VPN in a Wi-Fi: names go by the VPN too, also when the Wi-Fi is asked again" "$(grep 'DNAT' "$Q/rules" | sed 's/.* //' | sort | uniq -c | tr -s ' ') $(grep -c 'DNAT.*192' "$Q/did")" " 2 1.1.1.1 0"; echo '100.0 1' > "$Q/proc/uptime"; echo 302 > "$Q/page"; life ': > novpn' 'cat data/adb/qin-router/state > seen'
is "router: through the VPN, and the Wi-Fi asks to sign in: that is what is wrong" "$(cat "$Q/seen") $(grep -c 'wlan' "$Q/rules")" "up down portal 0"; router off; rm -rf "$Q"

# --- the router's screen, key by key
mkdir -p "$W/r"; cp scripts/qin-router scripts/qin-root.sh "$W/r/"
printf '%s\n' 'case $1 in status) cat '"$W"'/r/now;; name) echo Net;; via) [ -e '"$W"'/r/vpn ] && echo vpn || echo direct;; weak) [ -e '"$W"'/r/weak ];; log) echo "12-27 10:00:00 lost: vpn";; on) [ ! -e '"$W"'/r/no ] || { echo "no name"; exit 1; }; echo "on up - up 2 direct sim" > '"$W"'/r/now;; off) echo "off direct sim" > '"$W"'/r/now;; page) echo opened > '"$W"'/r/page;; esac' > "$W/r/work.sh"
stub su 'shift; exec sh -c "$1"'; stub clear ''; stub stty 'echo 22 33'; stub getprop 'echo en-US'
screen() { printf '%s' "$@" | QIN_SYS=/bin QIN_SCREEN=/dev/null QIN_ROUTER=$W/r/work.sh QT_LANG=${L:-en} bash "$W/r/qin-router" 2>/dev/null | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g'; }
echo "off direct sim" > "$W/r/now"
is "router screen: 1 switches it on, OK on the first line leaves it on" "$(screen 1 | grep -c 'Works. Devices: 2') $(screen $'\n' | grep -c 'Switch off') $(cat "$W/r/now")" "1 1 on up - up 2 direct sim"
is "router screen: 2, or its letter, switches it off" "$(screen b >/dev/null; cat "$W/r/now")" "off direct sim"
: > "$W/r/no"; is "router screen: it did not switch on: said why" "$(screen 1 | sort -u | grep -c 'no name')" 1; rm "$W/r/no"
: > "$W/r/weak"; is "router screen: the factory's password is named" "$(screen 0 | sort -u | grep -c "The factory's password")" 1; rm "$W/r/weak"
says() { echo "$1" > "$W/r/now"; screen 0 | sort -u | grep -c "$2"; }
is "router screen: whose internet, and with or without a VPN" "$(says 'off direct sim' 'Internet: SIM card, no VPN') $(says 'off direct wifi' 'Internet: Wi-Fi, no VPN') $(says 'on up up up 2 vpn wifi' 'Internet: Wi-Fi by VPN')" "1 1 1"
is "router screen: a silent VPN of several, a Wi-Fi without internet, an operator without it" "$(says 'on up silent up 2 vpn sim' 'another one in AmneziaWG') $(says 'on up - down 2 direct wifi' 'SIM card not used') $(says 'on up - down 2 direct sim' 'operator, waiting')" "1 1 1"
echo 'on up - portal 2 direct wifi' > "$W/r/now"; is "router screen: 1 opens the sign-in page, 2 still switches off" "$(screen 1 | sort -u | grep -c 'Open the sign-in page') $(cat "$W/r/page"; cat "$W/r/now"; screen 2 > /dev/null; cat "$W/r/now")" "1 opened
on up - portal 2 direct wifi
off direct sim"
is "router screen: breaks, and back" "$(screen 2 0 0 | sed 's/ *$//' | sort -u | grep -cE 'lost: vpn|^ *1  Switch on')" 2
is "router screen: the lines fit big letters" "$(sed -n '/^TITLE=/,/^trap /p' scripts/qin-router | grep -v '^trap ' > "$W/r/words"; for l in en ru; do QT_LANG=$l LC_ALL=en_US.UTF-8 W=$W bash -c '. "$W/r/words"; [ -n "$WEAK" ] || echo no words; printf "%s\n" "$IS_OFF" "$IS_DEAD" "$WORKS" "$NO_AP" "$NO_VPN" "$NO_NET" "$WEAK" "$NO_ROOT" "$NO_FILE" "$IS_OFF" "$SIM$BY_VPN" "$SIM$NO_BY" "$SILENT" "$NO_WIFI" "$PORTAL" "$PORTAL_VPN" "$PAGE" "$KEEP" | while IFS= read -r x; do x=${x#  }; [ ${#x} -le 29 ] || echo "$x"; done'; done)" ""
