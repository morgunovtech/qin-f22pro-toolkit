#!/bin/bash
# Takes everything off the connected phone and puts the previous settings back. Apps, games and saves stay.
#   --games, --tools   only that part
cd "$(dirname "$0")" || exit 1
[ $# -le 1 ] || { echo "uninstall.sh: --games, --tools, or nothing for both"; exit 1; }
case ${1:-} in
  --games) exec scripts/games.sh uninstall;;
  --tools) exec scripts/qin.sh uninstall;;
  '') ;;
  *) echo "uninstall.sh: --games, --tools, or nothing for both; not '$1'"; exit 1;;
esac
# What both parts use goes with the last of them.
r=0
QIN_MORE=1 scripts/games.sh uninstall || r=$?
[ $r -lt 2 ] || exit $r
echo
scripts/qin.sh uninstall || r=1
[ $r = 0 ] || echo "== not everything is gone: see above, then run it again"
exit $r
