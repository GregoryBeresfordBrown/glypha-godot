#!/bin/zsh
# Builds the game for iPhone and iPad and, given a device, installs it.
#
#   tools/ipad.sh [device id]
#
# Who signs it is not in this repository. Put it in a file `local.env` here
# (git ignores it), or in the environment:
#   TEAM=<Apple developer team id>
#   BUNDLE=<bundle identifier, such as com.example.glypha>
#
# Needs Godot 4.8 with its export templates, and Xcode.
set -e
cd "$(dirname "$0")/.."
# What the environment says goes before what the file says.
ASKED_TEAM=$TEAM
ASKED_BUNDLE=$BUNDLE
[ -f local.env ] && source ./local.env
TEAM=${ASKED_TEAM:-$TEAM}
BUNDLE=${ASKED_BUNDLE:-$BUNDLE}
: "${TEAM:?set TEAM (see the top of this script)}"
: "${BUNDLE:?set BUNDLE (see the top of this script)}"

sed -e "s/@TEAM@/$TEAM/" -e "s/@BUNDLE@/$BUNDLE/" tools/export_presets.template.cfg > export_presets.cfg
mkdir -p build/ios
godot --headless --path . --export-release iOS build/ios/Glypha.ipa

# Godot writes an empty reason for asking for the camera, the microphone and
# the photos. The game asks for none of them, and Apple refuses an empty one.
for KEY in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
  plutil -remove $KEY build/ios/Glypha/Glypha-Info.plist
done

# The little that Godot can't do itself is linked in beside it.
clang -arch arm64 -target arm64-apple-ios15.0 -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" \
  -fobjc-arc -c native/mac.m -o build/ios/mac.o

# Built for the device itself when one is named, so that Xcode can put it in
# the signing profile. A new bundle identifier needs Xcode's account, which it
# cannot reach while the Mac's screen is locked.
DESTINATION="generic/platform=iOS"
[ -n "$1" ] && DESTINATION="id=$1"
xcodebuild -project build/ios/Glypha.xcodeproj -scheme Glypha -configuration Release \
  -destination "$DESTINATION" -derivedDataPath build/ios/derived \
  -allowProvisioningUpdates CODE_SIGN_IDENTITY="Apple Development" \
  OTHER_LDFLAGS="\$(inherited) $PWD/build/ios/mac.o" build \
  | grep -E "error:|BUILD (SUCCEEDED|FAILED)" | sort -u

APP=build/ios/derived/Build/Products/Release-iphoneos/Glypha.app
codesign --verify "$APP"
echo "Built $APP"
if [ -n "$1" ]; then
  xcrun devicectl device install app --device "$1" "$APP"
fi
