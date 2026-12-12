#!/bin/sh
# Builds the download: dist/BalatroLiveTracker-<version>.zip, holding one BalatroLiveTracker
# folder ready to drop into Balatro's Mods folder.
#
#   build/package.sh           uses the version in BalatroLiveTracker.json
#   build/package.sh 1.2.3     stamps that version into the packaged copy
set -eu
cd "$(dirname "$0")/.."

current=$(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' BalatroLiveTracker.json)
version=${1:-$current}

stage=dist/stage/BalatroLiveTracker
rm -rf dist/stage
mkdir -p "$stage"
cp -R BalatroLiveTracker.json main.lua config.lua src localization assets LICENSE README.md "$stage/"
sed -i.bak "s/\"version\": *\"[^\"]*\"/\"version\": \"$version\"/" "$stage/BalatroLiveTracker.json"
rm "$stage/BalatroLiveTracker.json.bak"

zip="BalatroLiveTracker-$version.zip"
rm -f "dist/$zip"
(cd dist/stage && zip -qr "../$zip" BalatroLiveTracker)
rm -rf dist/stage
echo "dist/$zip"
