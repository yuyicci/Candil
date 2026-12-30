#!/usr/bin/env bash
# Builds build/candil.apk. Usage: bash tools/export_apk.sh
# Keeps its own Godot settings and signing key in ~/.local/share/candil: the key must not be lost,
# because Android only updates an app when it is signed with the same one.
set -euo pipefail
cd "$(dirname "$0")/.."
home="$HOME/.local/share/candil"
sdk="${ANDROID_HOME:-$HOME/Android/Sdk}"
java="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk}"
mkdir -p "$home/config/godot" build
touch build/.gdignore
if [ ! -f "$home/firma.keystore" ]; then
	(umask 077; head -c 18 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' >"$home/clave")
	keytool -genkeypair -keystore "$home/firma.keystore" -storepass:file "$home/clave" -alias candil -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Candil" >/dev/null 2>&1
fi
version="$(godot --version | cut -d. -f1,2)"
cat >"$home/config/godot/editor_settings-$version.tres" <<T
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$sdk"
export/android/java_sdk_path = "$java"
T
# The version lives in project.godot only; Android needs a number that always grows.
app="$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)"
IFS=. read -r major minor patch <<<"$app"
sed -i "s/^version\/code=.*/version\/code=$((major * 10000 + minor * 100 + patch))/; s/^version\/name=.*/version\/name=\"$app\"/" export_presets.cfg
export XDG_CONFIG_HOME="$home/config"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$home/firma.keystore" GODOT_ANDROID_KEYSTORE_RELEASE_USER=candil
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$home/clave")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
godot --headless --path . --export-release Android build/candil.apk >"$home/exportar.log" 2>&1 || { grep -A6 "ERROR" "$home/exportar.log"; exit 1; }
ls -lh build/candil.apk
