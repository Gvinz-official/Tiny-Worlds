#!/usr/bin/env bash
# Builds the signed Android APK: build/android/TinyWorlds.apk
#
#   tools/android/export_apk.sh <release.keystore> <password file>
#
# The keystore and its password stay outside the repository. Keep both safe:
# every update of the app must be signed with the same key, or phones refuse
# to install it over the old version.
set -euo pipefail
ks="${1:?keystore path}"
pw_file="${2:?password file}"
cd "$(dirname "$0")/../.."
mkdir -p build/android
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$(realpath "$ks")" \
GODOT_ANDROID_KEYSTORE_RELEASE_USER=tinyworlds \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$pw_file")" \
	godot --headless --path . --export-release "Android" build/android/TinyWorlds.apk
apksigner verify build/android/TinyWorlds.apk && echo "OK: build/android/TinyWorlds.apk"
