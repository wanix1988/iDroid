#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Backs up dev.idroid.panel private data (files/, shared_prefs/) over adb.
# Use before uninstalling a release build to install a locally signed APK with the
# same package name. Requires a debuggable build (official CI APKs are).
set -e
PKG=dev.idroid.panel
OUT="${1:-work/idroid-app-data.tar}"
mkdir -p "$(dirname "$OUT")"
if ! adb shell "run-as $PKG true" 2>/dev/null; then
  echo "backup-app-data.sh: run-as $PKG failed (debuggable app and USB debugging?)" >&2
  exit 1
fi
adb shell am force-stop "$PKG" >/dev/null 2>&1 || true
echo "backup-app-data.sh: packing files and shared_prefs -> $OUT"
adb exec-out "run-as $PKG sh -c 'tar -c files shared_prefs 2>/dev/null || tar -c files'" >"$OUT"
bytes=$(wc -c <"$OUT" | tr -d ' ')
if [ "$bytes" -lt 1024 ]; then
  echo "backup-app-data.sh: backup looks empty ($bytes bytes)" >&2
  exit 1
fi
ls -l "$OUT"
echo "backup-app-data.sh: done"