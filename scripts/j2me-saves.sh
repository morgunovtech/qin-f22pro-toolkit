#!/system/bin/sh
# j2me-saves.sh — keeps copies of J2ME Loader's saved games. Runs ON THE PHONE as root:
# `scripts/qin.sh saves install` puts it into /data/adb/service.d (Magisk starts it at boot).
#
#   (no argument)        copy the saves if they changed and no game is on the screen: looks every
#                        10 minutes, and every minute during a game, so the copy comes soon after it
#   now                  copy at once, even if nothing changed
#   restore FILE [GAME]  put back every game in the copy, or one; what is there now is copied first
#
# Copies: Documents/j2me-saves/saves-DATE.tar.gz, the last 20. Nothing is ever sent anywhere by this script.
M=/data/media/0
F=$M/Android/data/ru.playsoftware.j2meloader/files
OUT=$M/Documents/j2me-saves
W=/data/adb/j2me-saves
KEEP=20
umask 077

die() { echo "$*" >&2; exit 1; }
playing() { pidof ru.playsoftware.j2meloader:midlet >/dev/null; }
# A game left with the Home key stays in memory for hours: it is not being played (0 = on the screen).
on_screen() { p=$(pidof ru.playsoftware.j2meloader:midlet) && [ "$(cat "/proc/${p%% *}/oom_score_adj" 2>/dev/null)" = 0 ]; }

# state — a fingerprint of every save file; empty when there are none.
state() {
  l=$(cd "$F" 2>/dev/null && find data -type f ! -path '*/cache/*' -exec stat -c '%n %s %Y' {} + 2>/dev/null | sort)
  [ -n "$l" ] && printf '%s' "$l" | sha256sum | cut -d' ' -f1
}

copy() {
  s=$(state); [ -n "$s" ] || { echo "no saves"; return 1; }
  mkdir -p "$W" "$OUT" || return 1
  own=$(stat -c %u:%g "$M/Documents"); chown "$own" "$OUT"; chmod 2770 "$OUT"
  n=saves-$(date +%Y-%m-%d_%H%M%S).tar.gz
  # A copy counts only when it reads back whole; the folder is synced, so it appears there finished.
  (cd "$F" && tar -czf "$W/$n" data) && tar -tzf "$W/$n" >/dev/null || { rm -f "$W/$n"; echo "copy failed"; return 1; }
  cp "$W/$n" "$OUT/.$n.tmp" && cmp -s "$W/$n" "$OUT/.$n.tmp" && chown "$own" "$OUT/.$n.tmp" && chmod 660 "$OUT/.$n.tmp" && mv "$OUT/.$n.tmp" "$OUT/$n"
  r=$?; rm -f "$W/$n" "$OUT/.$n.tmp"
  [ $r = 0 ] || { echo "copy failed"; return 1; }
  # Saves written while the copy was made are not in it: keep the old mark and copy again next time.
  [ "$(state)" = "$s" ] && echo "$s" > "$W/state"
  # Names carry the date, so the oldest come first.
  set -- "$OUT"/saves-*.tar.gz; while [ $# -gt $KEEP ]; do rm -f "$1"; shift; done
  echo "$n"
}

restore() {
  a=$OUT/${1##*/}; [ -f "$a" ] || die "no such copy: $1"
  only=${2%/}; case $only in */*|.|..) die "not the name of a game: $2";; esac
  playing && die "a game is running: close it first"
  # The folder is synced, so the archive is not trusted: plain files under data/ only.
  tar -tzf "$a" >/dev/null || die "the copy is damaged"
  tar -tzf "$a" | grep -qE '^/|(^|/)\.\.(/|$)' && die "the copy has paths outside its folder"
  tar -tzf "$a" | grep -qvE '^data(/|$)' && die "the copy has something besides saves"
  tar -tvzf "$a" | grep -qE '^[^-d]| link to | -> ' && die "the copy has links or devices"
  t=$W/restore; rm -rf "$t"; mkdir -p "$t" && tar -xzf "$a" -C "$t" || { rm -rf "$t"; die "the copy does not unpack"; }
  # A hard link may be listed as a plain file: look again at what came out, before touching owners and rights.
  odd=$(find "$t" ! -type d ! -type f -o -type f -links +1) && [ -z "$odd" ] || { rm -rf "$t"; die "the copy has links or devices"; }
  [ -z "$only" ] || [ -d "$t/data/$only" ] || { rm -rf "$t"; die "no such game in this copy: $only"; }
  if [ -n "$(state)" ]; then copy >/dev/null || { rm -rf "$t"; die "the present saves were not copied: nothing changed"; }; fi
  am force-stop ru.playsoftware.j2meloader
  own=$(stat -c %u:%g "$F/data"); bad=0; done=0
  for g in "$t"/data/*/; do
    g=${g%/}; n=${g##*/}; [ -d "$g" ] || continue; [ -z "$only" ] || [ "$n" = "$only" ] || continue
    chown -R "$own" "$g"; find "$g" -type d -exec chmod 2770 {} +; find "$g" -type f -exec chmod 660 {} +
    # The old folder goes away only after the new one is in place.
    rm -rf "$F/data/.new"
    if cp -a "$g" "$F/data/.new" && { [ ! -d "$F/data/$n" ] || mv "$F/data/$n" "$t/old"; } && mv "$F/data/.new" "$F/data/$n"; then
      echo "restored: $n"; done=$((done+1))
    else
      [ -d "$F/data/$n" ] || [ ! -d "$t/old" ] || mv "$t/old" "$F/data/$n"
      echo "NOT restored: $n"; bad=1
    fi
    rm -rf "$F/data/.new" "$t/old"
  done
  restorecon -R "$F/data" 2>/dev/null
  rm -rf "$t"; [ $done -gt 0 ] || { echo "nothing restored"; return 1; }
  return $bad
}

case $1 in
  now) copy;;
  restore) [ -n "$2" ] || die "restore FILE [GAME]"; restore "$2" "$3";;
  '') while :; do
        # The storage appears only after the first unlock. A sleeping phone is not woken for this.
        if on_screen; then sleep 60; continue; fi
        if [ -d "$F/data" ]; then s=$(state); [ -n "$s" ] && [ "$s" != "$(cat "$W/state" 2>/dev/null)" ] && copy >/dev/null 2>&1; fi
        # Ten minutes, cut short when a game starts.
        i=0; while [ $i -lt 10 ] && ! on_screen; do sleep 60; i=$((i+1)); done
      done;;
  *) die "now | restore FILE [GAME]";;
esac
