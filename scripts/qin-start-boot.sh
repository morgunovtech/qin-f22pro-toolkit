#!/system/bin/sh
# qin-start-boot.sh — opens Termux once after the phone has started; the choice there is scripts/qin-start.
# Magisk runs it from /data/adb/service.d. Plain Android stays underneath: Home leaves for it at any time.
SYS=${J2ME_SYS:-/system/bin}
# With a screen lock the storage of the apps opens only after the first unlock.
until [ "$("$SYS/getprop" sys.boot_completed)" = 1 ] && [ "$("$SYS/getprop" sys.user.0.ce_available)" = true ]; do sleep 2; done
# The home screen may come up over it once: look, and try again.
i=0; while [ $i -lt 5 ]; do
  sleep 3
  "$SYS/dumpsys" window | grep mCurrentFocus | grep com.termux >/dev/null && exit 0
  "$SYS/wm" dismiss-keyguard
  "$SYS/am" start -n com.termux/.app.TermuxActivity >/dev/null 2>&1
  i=$((i+1))
done
