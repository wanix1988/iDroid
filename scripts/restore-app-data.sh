#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Restores a tarball from backup-app-data.sh into a freshly installed dev.idroid.panel.
# Install the new APK first, then run this once before opening the app.
set -e
PKG=dev.idroid.panel
ARCHIVE="${1:?usage: restore-app-data.sh ARCHIVE}"
[ -f "$ARCHIVE" ] || { echo "restore-app-data.sh: no $ARCHIVE" >&2; exit 1; }
if ! adb shell pm path "$PKG" >/dev/null 2>&1; then
  echo "restore-app-data.sh: install $PKG before restore" >&2
  exit 1
fi
if ! adb shell "run-as $PKG true" 2>/dev/null; then
  echo "restore-app-data.sh: run-as $PKG failed (debuggable build?)" >&2
  exit 1
fi
adb shell am force-stop "$PKG" >/dev/null 2>&1 || true
TMP="/data/local/tmp/idroid-restore-$$.tar"
adb push -q "$ARCHIVE" "$TMP" >/dev/null
adb shell "cat '$TMP' | run-as $PKG tar -x -C ."
adb shell rm -f "$TMP"
echo "restore-app-data.sh: restored into app data (open iDroid when ready)"