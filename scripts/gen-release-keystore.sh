#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
#
# Creates build/release.keystore for local builds and CI (secret ANDROID_KEYSTORE).
# Default passwords match scripts/build-apk.sh when secrets are unset: android / alias debug.
set -e
cd "$(dirname "$0")/.."
KS=build/release.keystore
ALIAS="${ANDROID_KS_ALIAS:-debug}"
STORE="${ANDROID_KS_STOREPASS:-android}"
KEY="${ANDROID_KS_KEYPASS:-$STORE}"
DN="${ANDROID_KS_DN:-CN=iDroid release}"
mkdir -p build
if [ -f "$KS" ]; then
  echo "gen-release-keystore.sh: $KS already exists (remove it to recreate)" >&2
  exit 1
fi
keytool -genkeypair -keystore "$KS" -storepass "$STORE" -keypass "$KEY" -alias "$ALIAS" \
  -keyalg RSA -keysize 2048 -validity 10000 -dname "$DN"
echo "gen-release-keystore.sh: wrote $KS (alias $ALIAS)"
if command -v base64 >/dev/null 2>&1; then
  B64=$(base64 -w 0 "$KS" 2>/dev/null || base64 <"$KS" | tr -d '\n')
  echo
  echo "GitHub → Settings → Secrets → Actions → New repository secret"
  echo "  Name: ANDROID_KEYSTORE"
  echo "  Value: (paste the base64 line below)"
  echo
  echo "$B64"
  echo
  if [ "$STORE" != android ] || [ "$KEY" != android ]; then
    echo "Also set secrets ANDROID_KS_STOREPASS, ANDROID_KS_KEYPASS, and ANDROID_KS_ALIAS=$ALIAS"
  fi
else
  echo "gen-release-keystore.sh: install base64 to print ANDROID_KEYSTORE for GitHub" >&2
fi