#!/usr/bin/env bash
# Builds InkPalmPowerWake.apk (static framework RRO, see AndroidManifest.xml) into $1.
set -euo pipefail
abspath() { echo "$(cd "$(dirname "$1")" && pwd -P)/$(basename "$1")"; }
OUTAPK=$(abspath "$1")
# BT/AJ/KS given relative to where you run this: make them absolute before cd.
if [ -e "${BT:-/nonexistent}" ]; then BT=$(abspath "$BT"); fi
if [ -e "${AJ:-/nonexistent}" ]; then AJ=$(abspath "$AJ"); fi
if [ -e "${KS:-/nonexistent}" ]; then KS=$(abspath "$KS"); fi
cd "$(dirname "$0")"
# Android SDK: $ANDROID_HOME, else the default SDK location on macOS / Linux. BT, AJ, KS can be overridden.
SDK=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}
if [ -z "$SDK" ]; then
  for d in ~/Library/Android/sdk ~/Android/Sdk; do
    if [ -d "$d" ]; then SDK=$d; break; fi
  done
fi
BT=${BT:-$SDK/build-tools/36.0.0}
AJ=${AJ:-$SDK/platforms/android-36/android.jar}
KS=${KS:-../../../keys/inkpalm.jks}
[ -x "$BT/aapt2" ] || { echo "build-tools 36 not found at $BT; set ANDROID_HOME or BT=" >&2; exit 1; }
[ -f "$AJ" ] || { echo "android.jar not found at $AJ; set AJ=" >&2; exit 1; }
[ -f "$KS" ] || { echo "keystore not found at $KS; create keys/inkpalm.jks or set KS=" >&2; exit 1; }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
"$BT/aapt2" compile --dir res -o $W/res.zip
"$BT/aapt2" link -I "$AJ" --manifest AndroidManifest.xml --min-sdk-version 30 --target-sdk-version 36 \
  $W/res.zip -o $W/unsigned.apk
"$BT/zipalign" -f -P 16 4 $W/unsigned.apk $W/aligned.apk
"$BT/apksigner" sign --v4-signing-enabled false --ks "$KS" --ks-pass pass:android --out "$OUTAPK" $W/aligned.apk 2>/dev/null
