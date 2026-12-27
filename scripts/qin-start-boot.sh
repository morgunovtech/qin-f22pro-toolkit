#!/system/bin/sh
# qin-start-boot.sh — opens Termux once after the phone has started; the choice there is scripts/qin-start.
# Magisk runs it from /data/adb/service.d. Plain Android stays underneath: Home leaves for it at any time.
SYS=${QIN_SYS:-/system/bin}
# With a screen lock the storage of the apps opens only after the first unlock.
until [ "$("$SYS/getprop" sys.boot_completed)" = 1 ] && [ "$("$SYS/getprop" sys.user.0.ce_available)" = true ]; do sleep 2; done
# The big letters come back if a pinch of two fingers has made them smaller. Termux writes its size over the file while it
# runs, so this is before it opens; "font-size" says that the size was ours (qin-host.sh).
T=${QIN_TERMUX:-/data/data/com.termux}; P=$T/shared_prefs/com.termux_preferences.xml
if [ -e "$T/files/home/.config/qin-f22pro/font-size" ] && n=$(sed -n 's/.*"fontsize">\([0-9]*\)<.*/\1/p' "$P") && [ "${n:-32}" -lt 32 ]; then
  x=$(sed "s/\"fontsize\">$n</\"fontsize\">32</" "$P") && [ -n "$x" ] && printf '%s\n' "$x" > "$P"   # the same file: its owner stays
fi
seen() { "$SYS/dumpsys" window | grep mCurrentFocus | grep com.termux >/dev/null; }
sleep 3
# The home screen may come up over it: try again, but only until Termux was in front once. After that the owner chooses.
i=0; until seen || [ $i -ge 5 ]; do
  "$SYS/wm" dismiss-keyguard
  "$SYS/am" start -n com.termux/.app.TermuxActivity >/dev/null 2>&1
  n=0; while [ $n -lt 10 ]; do seen && exit 0; sleep 0.3; n=$((n+1)); done
  i=$((i+1))
done
