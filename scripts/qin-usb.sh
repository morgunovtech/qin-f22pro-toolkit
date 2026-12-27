#!/system/bin/sh
# qin-usb.sh — the phone as a USB stick: a disk that any computer can write to. Runs ON THE PHONE as root; the screen for it
# is qin-usb. Magisk runs it at boot from /data/adb/service.d without a word: then the phone takes the disk.
#
#   status       none | phone FREE | unread | nousb | waiting | computer    no disk yet | on the phone, in the folder USB | the phone
#                cannot read it | free again, but the usual USB did not come back | given away, no computer yet | a computer has it
#   on [IMAGE]   gives the disk to the computer; with IMAGE a boot image from the folder ISO, read-only
#   off          takes it back, and the usual USB with it
#   leave        the same, but only if no computer has come
#   make GB      makes the disk; never over one that is there
#   images       the images in the folder ISO
#
# The disk is a file, and it has one side at a time: two that write to one FAT destroy it. So it goes to the computer only
# when nothing on the phone holds it, and comes back only when the kernel says that the computer's side is closed.
#
# USB of the Qin F22 Pro (kernel 4.19): in stick mode the disk is alone on the bus. TVs and car radios read it then, and a
# strange computer does not meet adb. The usual USB is built by Android's init: at vendor.usb.clear=1 it clears the gadget,
# at 2 it links MTP, adb and two modem ports again. While it is 0, init keeps its hands off.
R=${QIN_USB_ROOT:-}   # a test has its own tree
D=$R/data/adb/qin-usb; IMG=$D/stick.img; ON=$D/on
HOME_=$R/data/media/0; M=$HOME_/USB; ISO=$HOME_/ISO
G=$R/config/usb_gadget/g1; C=$G/configs/b.1; LUN=$G/functions/mass_storage.usb0/lun.0
SH=/system/bin/sh; [ -x $SH ] || SH="sh"
UDC=$(getprop sys.usb.controller); UDC=${UDC:-musb-hdrc}

# At boot Magisk runs this in its BusyBox, whose losetup and mount are others; and Termux has a view of the mounts of its own: what
# is mounted there, Android would not see. So it always goes on in Android's own shell, in the view of the whole phone.
if [ -z "$R" ] && [ "$QIN_USB_IN" != 1 ]; then
  unset ASH_STANDALONE; export QIN_USB_IN=1 PATH="/system/bin:$PATH"
  case $0 in /*) me=$0;; *) me=$PWD/$0;; esac   # nsenter starts in /
  exec /system/bin/nsenter -t 1 -m -- $SH "$me" "$@"
fi

mounted() { grep -q " $M " "$R/proc/mounts"; }
# The kernel may take the boot code of a FAT for partitions: loop29p1 is not the disk, loop29 is.
loop() { losetup -j "$IMG" | cut -d: -f1 | grep 'loop[0-9]*$' | head -1; }
given() { cat "$LUN/file"; }   # the file that the computer's side has open
state() { cat "$R/sys/class/udc/$UDC/state"; }
# A cable is in: to a computer or a charger.
power() { cat "$R/sys/class/power_supply/usb/online" "$R/sys/class/power_supply/ac/online" 2>/dev/null | grep -q 1; }

# start_of — where the file system begins, in bytes. A computer that formatted the disk anew may have left out the partition.
start_of() {
  if [ "$(dd if="$IMG" bs=1 skip=82 count=5 2>/dev/null)" = FAT32 ]; then echo 0; return; fi
  dd if="$IMG" bs=1 skip=454 count=4 2>/dev/null | od -An -tu1 | { read -r a b c d; echo $(( (a + b*256 + c*65536 + d*16777216) * 512 )); }
}

# folder — while the computer has the disk, the empty folder takes no files: they would be lost from sight later.
folder() { mkdir -p "$M"; chown 0:1023 "$M"; chmod 0550 "$M"; }

# to_phone — checks the disk and shows it in the folder USB. The check repairs what a pulled cable has left.
to_phone() {
  [ -f "$IMG" ] || return 0
  ! mounted || return 0
  [ -z "$(given)" ] || { echo "the computer still has the disk"; return 1; }
  [ -d "$M" ] || folder   # deleted in a file manager, while the disk was away
  l=$(loop); [ -n "$l" ] || l=$(losetup -o "$(start_of)" -sf "$IMG") || return 1
  fsck_msdos -y "$l" >/dev/null 2>&1; rc=$?
  [ $rc != 4 ] || { fsck_msdos -y "$l" >/dev/null 2>&1; rc=$?; }   # 4: repaired; look once more
  rw=rw; [ $rc = 0 ] || rw=ro
  # Without a label of our own: SELinux refuses it, and vfat is what Android expects of a stick.
  mount -t vfat -o $rw,nosuid,nodev,noexec,noatime,utf8,shortname=mixed,uid=1023,gid=1023,fmask=0007,dmask=0007 "$l" "$M" 2>/dev/null ||
    { losetup -d "$l"; return 1; }
  [ -z "$R" ] || return 0
  # Android remembers names: a file that the computer has deleted could not be made again. And its apps learn of new pictures and music.
  echo 2 > /proc/sys/vm/drop_caches
  content call --uri content://media/ --method scan_volume --arg external_primary </dev/null >/dev/null 2>&1 9>&- &
}

# from_phone — fails while an app has a file of the disk open.
from_phone() {
  i=0
  while mounted; do
    umount "$M" 2>/dev/null && break
    i=$((i+1)); [ $i -lt 5 ] || { echo busy; return 1; }; sleep 1
  done
  # Mounted in a view of its own, some process may still have it: then the loop device stays.
  l=$(loop); [ -z "$l" ] || losetup -d "$l" 2>/dev/null
  i=0; while [ -n "$(loop)" ]; do i=$((i+1)); [ $i -lt 5 ] || { to_phone; echo busy; return 1; }; sleep 1; done
}

factory() { case $(getprop sys.usb.config) in atm_*) return 0;; esac; return 1; }
unbind() { setprop vendor.usb.clear 0; echo "" > "$G/UDC"; sleep 0.5; } 2>/dev/null
bind() {
  i=0
  while [ $i -lt 15 ]; do
    echo "$UDC" > "$G/UDC"; [ "$(cat "$G/UDC")" != "$UDC" ] || return 0
    i=$((i+1)); sleep 1
  done 2>/dev/null
  return 1
}

# free — takes the file from the computer's side. As a CD this kernel says yes and keeps the file: so first it stops being a CD.
free() {
  i=0
  while echo 0 > "$LUN/cdrom"; echo "" > "$LUN/file"; [ -n "$(given)" ]; do i=$((i+1)); [ $i -lt 10 ] || return 1; sleep 0.5; done
} 2>/dev/null

# usual — the USB the phone had before.
usual() {
  if factory; then rm -f "$C"/f[0-9]; setprop vendor.usb.clear 1; rm -f "$D/links"; return; fi
  # Another set of functions than the one from the factory: what was there is linked again.
  if [ -f "$D/links" ]; then
    rm -f "$C"/f[0-9]
    while read -r a b; do case $a in id) echo "$b" > "$G/idProduct";; *) ln -s "$G/functions/$b" "$C/$a";; esac; done < "$D/links"
  fi
  bind && rm -f "$D/links"
}

on() {
  file=${1:-$IMG}; [ -f "$file" ] || { echo "no file: $file"; return 1; }
  [ ! -e "$ON" ] || off || return 1
  [ -n "$1" ] || from_phone || return 1
  # Most images of today start from a disk as well: they have a boot sector. Only the others become a CD, which macOS cannot read
  # from this kernel.
  cd=0; case $file in *.iso|*.ISO) [ "$(dd if="$file" bs=1 skip=510 count=2 2>/dev/null | od -An -tx1 | tr -d ' ')" = 55aa ] || cd=1;; esac
  mkdir -p "$D"; { echo "$file"; echo $$; } > "$ON"
  if [ ! -f "$D/links" ]; then
    { echo "id $(cat "$G/idProduct")"; for l in "$C"/f[0-9]; do [ ! -L "$l" ] || { t=$(readlink "$l"); echo "${l##*/} ${t##*/}"; }; done; } > "$D/links"
  fi
  unbind; rm -f "$C"/f[0-9]
  free; echo $cd > "$LUN/cdrom"; echo 1 > "$LUN/removable"
  if [ -n "$1" ]; then echo 1; else echo 0; fi > "$LUN/ro"
  # An open file cannot change these; what the computer will see is read back.
  echo "$file" > "$LUN/file"
  if [ "$(given)" = "$file" ] && ln -s "$G/functions/mass_storage.usb0" "$C/f1" && echo 0x2002 > "$G/idProduct" && bind; then
    # Without this lock the phone falls asleep and the watch with it.
    echo qin-usb > "$R/sys/power/wake_lock"
    # On a line of its own: a list like `a || b &` leaves a shell behind that holds the lock, and the watch would wait for it for ever.
    setsid "$SH" "$0" watch $$ </dev/null >/dev/null 2>&1 9>&- &
    return 0
  fi
  off; echo "USB did not switch"; return 1
}

# off — works also when the phone cannot read what the computer has made of the disk: status says unread then.
off() {
  if [ ! -e "$ON" ]; then
    [ -z "$(given)" ] || { echo "the computer still has the disk"; return 1; }
    to_phone
    [ ! -f "$D/links" ] || { unbind; usual; } || { echo "the usual USB did not come back"; return 1; }
    return 0
  fi
  # A computer may have locked the disk; without the bus it cannot.
  unbind; free; usual; back=$?
  # Still open: the phone does not touch the disk, and the mode stays on until this works.
  [ -z "$(given)" ] || { echo "the disk is not free yet"; return 1; }
  echo 0 > "$LUN/ro"
  to_phone
  rm -f "$ON"; echo qin-usb > "$R/sys/power/wake_unlock"
  # What was linked before is still written down in "links": the next "off" tries again.
  [ $back = 0 ] || { echo "the usual USB did not come back"; return 1; }
} 2>/dev/null

# mine — the mode is still the one this watch was started for, not one switched on since.
mine() { [ "$(sed -n 2p "$ON" 2>/dev/null)" = "$ID" ]; }

# watch ID — ends the mode by itself: the computer has ejected the disk, the cable is out, or no computer came in five minutes.
watch() {
  ID=$1; seen=''; gone=0; idle=0
  # A computer that starts from an image cuts the power of its ports for a while.
  grace=5; [ "$(head -1 "$ON")" = "$IMG" ] || grace=120
  while mine; do
    [ -n "$(given)" ] || break
    # Somebody chose another USB mode in Android's settings.
    case $(readlink "$C/f1") in *mass_storage*) ;; *) break;; esac
    case $(state) in configured) seen=1; idle=0;; *) idle=$((idle+1));; esac
    if power; then gone=0; else gone=$((gone+1)); fi
    [ -z "$seen" ] || [ $gone -lt $grace ] || break
    [ -n "$seen" ] || [ $idle -lt 300 ] || break
    sleep 1
  done
  lock
  ! mine || off
}

status() {
  if [ -e "$ON" ]; then case $(state) in configured|suspended) echo computer;; *) echo waiting;; esac
  elif [ -f "$D/links" ]; then echo nousb
  elif [ ! -f "$IMG" ]; then echo none
  elif mounted; then echo "phone $(df -h "$M" | awk 'NR==2 {print $4}')"
  else echo unread; fi
}

# Android's sh keeps its own 9 from the commands it runs, so flock gets a copy; the lock is the same.
lock() { exec 9> "$D/lock"; flock 8 8>&9; }

# room — whole GB that a new disk may take: four are left for the phone.
room() { df -k "$R/data" | awk 'NR==2 {n=int($4/1048576)-4; if (n < 0) n=0; print n}'; }

make() {
  case $1 in ''|*[!0-9]*) echo "make GB"; return 1;; esac
  [ ! -e "$IMG" ] || { echo "there is a disk already"; return 1; }
  [ "$1" -ge 1 ] && [ "$1" -le "$(room)" ] || { echo "no room for $1 GB"; return 1; }
  # What lies in the folder would be out of sight under the disk.
  rmdir "$M/docs" 2>/dev/null; mkdir -p "$D" "$M"
  [ -z "$(ls -A "$M")" ] || { echo "folder"; return 1; }
  folder
  # The space is taken at once: a disk that grows would break when the phone is full. This shell counts in 32 bits, so not in bytes.
  rm -f "$IMG.new"; fallocate -l "${1}G" "$IMG.new" || { rm -f "$IMG.new"; return 1; }
  chcon u:object_r:magisk_file:s0 "$IMG.new"   # the kernel's own threads may not touch other files of /data
  # One partition from the first megabyte to the end, FAT32: some TVs and BIOSes take nothing else.
  n=$(($1 * 2097152 - 2048))
  # shellcheck disable=SC2059
  { printf '\000\376\377\377\014\376\377\377\000\010\000\000'; printf "$(printf '\\%03o\\%03o\\%03o\\%03o' $((n&255)) $((n>>8&255)) $((n>>16&255)) $((n>>24&255)))"; } |
    dd of="$IMG.new" bs=1 seek=446 conv=notrunc 2>/dev/null
  printf '\125\252' | dd of="$IMG.new" bs=1 seek=510 conv=notrunc 2>/dev/null
  l=$(losetup -o 1048576 -sf "$IMG.new") || { rm -f "$IMG.new"; return 1; }
  newfs_msdos -F 32 -c 32 -o 2048 -L QIN -O QIN "$l" >/dev/null 2>&1; rc=$?
  losetup -d "$l"
  [ $rc = 0 ] || { rm -f "$IMG.new"; echo "not formatted"; return 1; }
  mv "$IMG.new" "$IMG" && to_phone
}

boot() {
  # With a screen lock the storage opens only after the first unlock.
  until [ "$(getprop sys.boot_completed)" = 1 ] && [ "$(getprop sys.user.0.ce_available)" = true ]; do sleep 2; done
  rm -f "$ON" "$D/links" "$IMG.new"   # the mode does not outlive a restart
  to_phone
}

# One at a time: the watch and a key pressed on the phone may want the same.
case ${1:-boot} in
  status) status; exit;;
  watch) watch "$2"; exit;;
  room) room; exit;;
  images) for f in "$ISO"/*.iso "$ISO"/*.ISO "$ISO"/*.img "$ISO"/*.IMG; do [ ! -f "$f" ] || echo "$f"; done; exit;;
  on|off|leave|make|boot) ;;
  *) sed -n '5,12p' "$0"; exit 1;;
esac
mkdir -p "$D"; lock
case ${1:-boot} in on) on "$2";; off) off;; leave) [ "$(status)" != waiting ] || off;; make) make "$2";; boot) boot;; esac
