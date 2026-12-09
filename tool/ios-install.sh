#!/bin/sh
# Builds the iOS release and puts it on a connected iPhone or iPad, then starts it (I0):
#
#   tool/ios-install.sh                     # the one available device
#   tool/ios-install.sh <identifier|name>   # that one (see: xcrun devicectl list devices)
#   tool/ios-install.sh all                 # every available device
#   tool/ios-install.sh --no-build [...]    # the last build again
#
# DELVE_IOS_DEVICE may name the device instead of the argument. The device must be
# paired with this Mac and in Developer Mode. `flutter run` does not list an iOS 27
# device with Xcode 26.2, so the build is installed and started with devicectl (no hot
# reload). Signed with a free Apple ID (a Personal Team) an install runs for 7 days;
# then run this again - what the app keeps stays.
set -eu
cd "$(dirname "$0")/.."

BUNDLE_ID=hu.csakos.delve
APP=build/ios/iphoneos/Runner.app
UUID='[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}'

build=1
if [ "${1:-}" = "--no-build" ]; then
  build=0
  shift
fi
want="${1:-${DELVE_IOS_DEVICE:-}}"

available() {
  xcrun devicectl list devices 2>/dev/null | grep 'available (paired)' | grep -Eo "$UUID" || true
}

if [ -z "$want" ]; then
  ids=$(available)
  n=$(printf '%s\n' "$ids" | grep -c . || true)
  if [ "$n" -ne 1 ]; then
    xcrun devicectl list devices
    echo "ios-install: $n available devices - name one (its Identifier or name), or: all" >&2
    exit 2
  fi
  set -- "$ids"
elif [ "$want" = all ]; then
  ids=$(available)
  if [ -z "$ids" ]; then
    echo "ios-install: no available device (paired, Developer Mode, awake?)" >&2
    exit 2
  fi
  # shellcheck disable=SC2086 # one identifier per word
  set -- $ids
else
  set -- "$want"
fi

if [ "$build" -eq 1 ]; then
  flutter build ios --release
fi
if [ ! -d "$APP" ]; then
  echo "ios-install: $APP is missing - build first" >&2
  exit 1
fi

# a device that cannot start the app now (locked, the developer not trusted
# yet) still gets it; one that cannot be reached at all (CoreDevice error
# 4000: asleep, or over Wi-Fi with a VPN - a cable helps) does not stop the
# devices after it. The end lists what did not go, and the exit code is 1.
failed=""
for dev in "$@"; do
  if ! xcrun devicectl device install app --device "$dev" "$APP"; then
    echo "ios-install: not installed on $dev (unreachable? unlock it, use a cable)" >&2
    failed="$failed $dev"
    continue
  fi
  if ! xcrun devicectl device process launch --device "$dev" "$BUNDLE_ID" >/dev/null 2>&1; then
    echo "ios-install: installed on $dev, not started (locked? Settings > General > VPN & Device Management > trust the developer) - open Delve there" >&2
  fi
done
if [ -n "$failed" ]; then
  echo "ios-install: not installed on:$failed - again with --no-build and that device" >&2
  exit 1
fi
