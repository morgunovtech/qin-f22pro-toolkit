# shellcheck shell=bash
# qin-root.sh — one root shell for a whole visit to the start screen or the games menu; both read this file.
# Magisk shows a notice for every su, so su is called once. Commands go in through descriptor 7, answers come from 8;
# `games` started from the start screen uses the same shell (QIN_ROOT).
# The number grows when the files that games and tools share on the phone change: an older installer leaves newer ones alone.
QIN_SHARED=6
SCREEN=${QIN_SCREEN:-/data/adb/qin-start/qin-screen.sh}
SYS=${QIN_SYS:-/system/bin}

# When the last of us is gone, even killed, the shell reads the end of its input and gives the screen its rotation back.
root_open() {
  local d
  [ -z "$QIN_ROOT" ] || return 0
  d=$(mktemp -d) && mkfifo "$d/in" "$d/out" || return 1
  su -c "QIN_OWNER=\$\$; export QIN_OWNER; unset LD_PRELOAD; PATH=$SYS:\$PATH; export PATH; $SYS/sh; $SYS/sh '$SCREEN' as-was </dev/null >/dev/null" < "$d/in" > "$d/out" 2>/dev/null &
  exec 7> "$d/in" 8< "$d/out"
  rm -r "$d"; export QIN_ROOT=1
}

# root SCRIPT [ARG...] — runs it as root with the phone's own commands (Termux has others under the same names).
# Every word is quoted: names have spaces and apostrophes. Its output ends with a line nobody else can write.
# The output is gathered on the root side first: Android's services (settings, am) refuse to write into a pipe of an app,
# and the command then fails with "Failed transaction".
root() {
  local c='' a line out='' mark="end-$RANDOM$RANDOM$RANDOM"
  for a in "$@"; do c="$c '$(printf '%s' "$a" | sed "s/'/'\\\\''/g")'"; done
  # In a subshell: without root nobody reads, and the broken pipe must not end the menu.
  ( printf '%s\n' "r=\$($SYS/sh$c </dev/null 2>&1); s=\$?; printf '%s\\n$mark %s\\n' \"\$r\" \$s" >&7 ) 2>/dev/null || return 1
  while IFS= read -r line <&8; do
    case $line in "$mark "*) printf '%s' "${out%$'\n'}"; return "${line#* }";; esac
    out=$out$line$'\n'
  done
  return 1
}
