#!/bin/bash
# Installs everything on the connected phone: the games, then the tools. Safe to run again.
#   --games, --tools   only that part
#   --no-start         Termux opens with its command line, as before
#   --dns              also ad-blocking Private DNS (it comes with the tools)
cd "$(dirname "$0")" || exit 1
PART=all; DNS=''; START=''
for a in "$@"; do
  case $a in
    --games|--tools) [ "$PART" = all ] || { echo "--games or --tools, not both: without them everything is installed"; exit 1; }; PART=${a#--};;
    --no-start) START=$a;;
    --dns) DNS=$a;;
    *) sed -n '2,5p' install.sh; echo "not '$a'"; exit 1;;
  esac
done
[ "$PART$DNS" != games--dns ] || { echo "--dns comes with the tools, not with --games"; exit 1; }
# shellcheck disable=SC2086
case $PART in
  games) exec scripts/games.sh install $START;;
  tools) exec scripts/qin.sh install $START $DNS;;
esac
# The games go first: a games menu from an old release is renewed before the start screen that both parts use.
# What is left for the owner is gathered from both and said once, at the end.
QIN_LATER=$(mktemp) || exit 1; export QIN_LATER; trap 'rm -f "$QIN_LATER"' EXIT
r=0
# shellcheck disable=SC2086
QIN_MORE=1 scripts/games.sh install $START || r=$?
[ $r -lt 2 ] || exit $r   # 2: no phone, or not this one
echo
# shellcheck disable=SC2086
scripts/qin.sh install $START $DNS || r=1
# The tools could not even start, for one because the cable came loose: what the games have left is said here.
[ ! -s "$QIN_LATER" ] || { echo "== left for you, on the phone"; sed 's/^/  [ ]   /' "$QIN_LATER"; }
[ $r = 0 ] || echo "== not everything is in place: see above, then run it again"
exit $r
