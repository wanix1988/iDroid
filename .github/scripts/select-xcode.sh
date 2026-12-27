#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Chooses DEVELOPER_DIR on a Mac runner: upstream has Xcode_27.2.app; GitHub-hosted
# macos-15 images ship Xcode_26.x with the iOS SDK for this tree (set APK_XCODE_APP to override).
set -e
pick_dev() {
  for app in "$@"; do
    dev="/Applications/${app}.app/Contents/Developer"
    if [ -d "$dev" ]; then
      printf '%s\n' "$dev"
      return 0
    fi
  done
  return 1
}
if [ -n "${APK_XCODE_APP:-}" ]; then
  DEV=$(pick_dev "$APK_XCODE_APP") || {
    echo "::error::APK_XCODE_APP=$APK_XCODE_APP not found under /Applications" >&2
    exit 1
  }
elif DEV=$(pick_dev "Xcode_${XCODE_VERSION}"); then
  :
elif DEV=$(pick_dev Xcode_27.2 Xcode_26.3 Xcode_26.2.0 Xcode_26.2 Xcode_26.1.1); then
  echo "::warning::Xcode_${XCODE_VERSION}.app missing; using $(basename "$(dirname "$DEV")")" >&2
else
  echo "::error::No suitable Xcode in /Applications" >&2
  ls -1 /Applications/Xcode*.app 2>/dev/null >&2 || ls -1 /Applications >&2
  exit 1
fi
echo "DEVELOPER_DIR=$DEV" >> "$GITHUB_ENV"
xcrun --sdk iphoneos --show-sdk-version