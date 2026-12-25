#!/system/bin/sh
# qin-start-boot.sh — opens Termux once after the phone has started; the choice there is scripts/qin-start.
# Magisk runs it from /data/adb/service.d. Plain Android stays underneath: Home leaves for it at any time.
SYS=${J2ME_SYS:-/system/bin}
# With a screen lock the storage of the apps opens only after the first unlock.
until [ "$("$SYS/getprop" sys.boot_completed)" = 1 ] && [ "$("$SYS/getprop" sys.user.0.ce_available)" = true ]; do sleep 2; done
seen() { "$SYS/dumpsys" window | grep mCurrentFocus | grep com.termux >/dev/null; }
sleep 3
# The home screen may come up over it: try again, but only until Termux was in front once. After that the owner chooses.
i=0; until seen || [ $i -ge 5 ]; do
  "$SYS/wm" dismiss-keyguard
  "$SYS/am" start -n com.termux/.app.TermuxActivity >/dev/null 2>&1
  n=0; while [ $n -lt 10 ]; do seen && exit 0; sleep 0.3; n=$((n+1)); done
  i=$((i+1))
done
