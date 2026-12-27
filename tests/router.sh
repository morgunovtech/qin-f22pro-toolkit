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
  "rule") sed -n "s/^rule iif ap0 pref \([0-9]*\) /\1: from all iif ap0 /p" $Q/rules;; "rule add "*) shift 2; echo "rule $*" >> $Q/rules;;
  "rule del pref "*) grep -q "pref $4 " $Q/rules && { grep -v "pref $4 " $Q/rules > $Q/r; cp $Q/r $Q/rules; };;
  "route replace "*) echo "$*" > $Q/way;; "route flush "*) rm -f $Q/way;;
  "route show table all") [ -e $Q/nosim ] || echo "default via 10.0.0.1 dev ccmni0 table 1010 proto static";;
  *"addr show ap0") [ ! -e $Q/ap ] || echo "    inet 192.168.43.1/24";; "neigh show dev ap0") cat $Q/people 2>/dev/null;; esac'
qs cmd 'echo "cmd $*" >> $Q/did; case $2 in start-softap) grep -c . $Q/rules > $Q/fenced-before; [ -e $Q/broken ] || : > $Q/ap;; stop-softap) rm -f $Q/ap; grep -c . $Q/rules > $Q/fenced-after;; esac; true'
qs am 'case $* in *_UP*) mkdir -p $Q/sys/class/net/tun0/statistics; echo 0 > $Q/sys/class/net/tun0/statistics/rx_packets; echo "vpn up" >> $Q/did;; *_DOWN*) rm -rf $Q/sys/class/net/tun0; echo "vpn down" >> $Q/did;; esac'
qs dumpsys 'if [ "$1" = tethering ]; then echo "  Tether state:"; [ ! -e $Q/usb ] || echo "    rndis0 - TetheredState - lastError = 0"; exit; fi; echo "VPNs:"; echo "  0: $(cat $Q/owner)"'; echo org.amnezia.awg > "$Q/owner"; echo 0 > "$Q/proc/sys/net/ipv4/ip_forward"
qs ping 'echo "asked $2" >> $Q/did; [ ! -e $Q/fall ] || { rm $Q/fall $Q/ap; echo down > $Q/sys/class/net/ap0/operstate; }; case $2 in tun*) [ ! -e $Q/novpn ];; *) [ ! -e $Q/nosim ];; esac'
qs settings 'case $3 in airplane_mode_on) echo 1;; *) echo 0;; esac'; qs svc 'echo "svc $*" >> $Q/did'; qs getprop ''; qs flock ''
# Each rest between two looks of the watch, five sleeps, is one line of $Q/life: what happens to the phone in its first sleep. After the last one it is switched off.
qs sleep '[ "$1" = 1.0 ] || exit 0; echo slept >> $Q/did; n=$(($(cat $Q/tick)+1)); echo $n > $Q/tick; [ $((n%5)) = 1 ] || exit 0; [ -s $Q/life ] || { rm -f $Q/data/adb/qin-router/on; exit 0; }; c=$(head -1 $Q/life); sed 1d $Q/life > $Q/r; cp $Q/r $Q/life; cd $Q; eval "$c"'
router() { PATH=$Q/bin:$PATH QIN_ROUTER_ROOT=$Q QIN_NO_WATCH=1 QIN_ROUTER_STEP=1.0 sh scripts/qin-router.sh "$@"; }
life() { : > "$Q/did"; echo 0 > "$Q/tick"; rm -f "$Q/data/adb/qin-router/log"; printf '%s\n' "$@" > "$Q/life"; router watch; : > "$Q/data/adb/qin-router/on"; }
log() { router log | cut -d' ' -f3- | tr '\n' ','; }
is "router: off at first; the name as the owner wrote it" "$(router status) $(router name)" "off Tom & Co"
router on; is "router: on, with the password as it is" "$(grep -c "^cmd wifi start-softap Tom & Co wpa2 a<b c'd1 -b 2$" "$Q/did") $(cut -d' ' -f1 "$Q/data/adb/qin-router/was")" "1 1"
is "router: the fence stands before the hotspot starts" "$([ "$(cat "$Q/fenced-before")" -ge 14 ] && echo yes)" yes
# In this order: the VPN's table, then nothing. Whatever is not for the VPN is refused.
is "router: past the VPN there is no way" "$(grep -cE '^rule iif ap0 pref 5100 table 5100$|^rule iif ap0 pref 5101 unreachable$|^v4 filter qin_router -i ap0 -j REJECT$|^v6 filter (FORWARD|INPUT) -i ap0 -j DROP$' "$Q/rules") $(cat "$Q/proc/sys/net/ipv6/conf/ap0/disable_ipv6")" "5 1"
is "router: names are asked through the VPN" "$(grep -c '^v4 nat PREROUTING -i ap0 -p .* --dport 53 -j DNAT' "$Q/rules")" 2
rules=$(sort "$Q/rules"); life true true true true true true true
is "router: all well: no breaks, no rule twice, the modem is woken every 30 s with nobody there" "$(log) $([ "$rules" = "$(sort "$Q/rules")" ] && echo same) $(grep -c asked "$Q/did") $(cat "$Q/way")" " same 2 route replace default dev tun0 table 5100"
echo '192.168.43.7 lladdr 0 REACHABLE' > "$Q/people"; life true true
is "router: somebody there: a look every 5 s" "$(grep -c asked "$Q/did")" 3
echo $$ > "$Q/data/adb/qin-router/pid"; mkdir "$Q/proc/$$"; printf 'sh\0/x/qin-router.sh\0watch\0' > "$Q/proc/$$/cmdline"; is "router: the state for the screen" "$(router status)" "on up up up 1"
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
router off; is "router: off, as before: rules, airplane mode, mobile data" "$(grep -vc ' new ' "$Q/rules")$(cat "$Q/way" 2>/dev/null) $(grep -cE '^svc data disable$|airplane-mode enable$|^vpn down$' "$Q/did") $(router status)" "0 3 off"
router on; router off; router off; is "router: off: packets are not passed on any more" "$(cat "$Q/proc/sys/net/ipv4/ip_forward")" 0
PATH=$Q/bin:$PATH am _UP_; : > "$Q/did"; router on; router off; is "router: a VPN that was up before stays up" "$(grep -c vpn "$Q/did") $([ -e "$Q/sys/class/net/tun0" ] && echo up)" "0 up"
router on; : > "$Q/data/data/org.amnezia.awg/files/work.conf"; life ': > novpn' true true true true true 'rm novpn'
is "router: one of two tunnels is silent: the other one is not put in its place" "$(grep -c vpn "$Q/did") $(log | tr -d '0-9')" "0 lost: vpn,back after  s: vpn,"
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
is "router: off after straight: no rules left" "$(grep -vc ' new ' "$Q/rules")" 0; rm -rf "$Q"

# --- the router's screen, key by key
mkdir -p "$W/r"; cp scripts/qin-router scripts/qin-root.sh "$W/r/"
printf '%s\n' 'case $1 in status) cat '"$W"'/r/now;; name) echo Net;; via) [ -e '"$W"'/r/vpn ] && echo vpn || echo direct;; weak) [ -e '"$W"'/r/weak ];; log) echo "12-27 10:00:00 lost: vpn";; on) [ ! -e '"$W"'/r/no ] || { echo "no name"; exit 1; }; echo "on up up up 2" > '"$W"'/r/now;; off) echo off > '"$W"'/r/now;; esac' > "$W/r/work.sh"
stub su 'shift; exec sh -c "$1"'; stub clear ''; stub stty 'echo 22 33'; stub getprop 'echo en-US'
screen() { printf '%s' "$@" | QIN_SYS=/bin QIN_SCREEN=/dev/null QIN_ROUTER=$W/r/work.sh QT_LANG=${L:-en} bash "$W/r/qin-router" 2>/dev/null | sed $'s/\033\\[[?0-9;]*[A-Za-z]//g'; }
echo off > "$W/r/now"
is "router screen: 1 switches it on, OK on the first line leaves it on" "$(screen 1 | grep -c 'Works. Devices: 2') $(screen $'\n' | grep -c 'Switch off') $(cat "$W/r/now")" "1 1 on up up up 2"
is "router screen: 2, or its letter, switches it off" "$(screen b >/dev/null; cat "$W/r/now")" off
: > "$W/r/no"; is "router screen: it did not switch on: said why" "$(screen 1 | sort -u | grep -c 'no name')" 1; rm "$W/r/no"
: > "$W/r/weak"; is "router screen: the factory's password is named" "$(screen 0 | sort -u | grep -c "The factory's password")" 1; rm "$W/r/weak"
is "router screen: with or without a VPN is said" "$(screen 0 | sort -u | grep -c 'Without a VPN') $(: > "$W/r/vpn"; screen 0 | sort -u | grep -c 'Only through the VPN')" "1 1"
is "router screen: breaks, and back" "$(screen 2 0 0 | sed 's/ *$//' | sort -u | grep -cE 'lost: vpn|^ *1  Switch on')" 2
is "router screen: the lines fit big letters" "$(sed -n '/^TITLE=/,/^trap /p' scripts/qin-router | grep -v '^trap ' > "$W/r/words"; for l in en ru; do QT_LANG=$l LC_ALL=en_US.UTF-8 W=$W bash -c '. "$W/r/words"; [ -n "$WEAK" ] || echo no words; printf "%s\n" "$IS_OFF" "$IS_DEAD" "$WORKS" "$NO_AP" "$NO_VPN" "$NO_NET" "$WEAK" "$NO_ROOT" "$NO_FILE" "$BY_VPN" "$NO_BY" "$KEEP" | while IFS= read -r x; do x=${x#  }; [ ${#x} -le 29 ] || echo "$x"; done'; done)" ""
