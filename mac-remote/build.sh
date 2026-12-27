#!/bin/bash
# mac-remote/build.sh — builds the app "Mac" from the source beside it and puts it on the phone, which is on the cable.
# The phone itself compiles it (Termux: ecj, dx), so no Android SDK is needed; here only Python and a JDK (jarsigner).
# The app is not in the repository and not in a release: it is signed with a key made on this computer. Keep the key:
# Android takes a newer build only with the same one. It protects nothing else, so its password is no secret.
set -eo pipefail
cd "$(dirname "$0")"
KEY=${QIN_MAC_KEY:-$HOME/.config/qin-f22pro/mac-remote.jks}; PASS=prototype
for x in adb python3 jarsigner keytool; do command -v $x >/dev/null || { echo "Not found: $x"; exit 1; }; done
# shellcheck source=scripts/qin-host.sh
. ../scripts/qin-host.sh   # TMP
preflight   # the phone is a Qin, and both steps below go to this very one
W=$TMP
in_termux() { adb shell run-as com.termux sh; }
# shellcheck disable=SC2016
{ echo 'export HOME=/data/data/com.termux/files/home PREFIX=/data/data/com.termux/files/usr
export PATH=$PREFIX/bin TMPDIR=$PREFIX/tmp LD_PRELOAD=$PREFIX/lib/libtermux-exec.so
command -v ecj dx >/dev/null || pkg install -y ecj dx >&2 || exit 1
D=$(mktemp -d); trap "rm -r $D" EXIT; cd "$D" && base64 -d > Remote.java <<END'
  base64 < src/tech/morgunov/qinmac/Remote.java
  echo 'END
ecj -d out Remote.java >&2 && dx --dex --output=classes.dex out >&2 && echo DEX && base64 classes.dex'; } | in_termux > "$W/out"
awk 'on; /^DEX/{on=1}' "$W/out" | tr -d '\r\n' | base64 -d > "$W/classes.dex"
[ -s "$W/classes.dex" ] || { echo "Not compiled:"; cat "$W/out"; exit 1; }
python3 pack.py < "$W/classes.dex" > "$W/mac.apk"
[ -e "$KEY" ] || { mkdir -p "$(dirname "$KEY")"; keytool -genkeypair -keystore "$KEY" -storepass $PASS -keypass $PASS -alias k \
  -keyalg RSA -keysize 2048 -validity 10000 -dname CN=qin-f22pro-toolkit; }
jarsigner -keystore "$KEY" -storepass $PASS "$W/mac.apk" k >/dev/null
adb install -r "$W/mac.apk"
