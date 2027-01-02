#!/bin/zsh
# Builds the game for TestFlight and the App Store.
#
#   tools/testflight.sh <build number>            makes build/store/Glypha.ipa
#   tools/testflight.sh <build number> upload     and sends it to App Store Connect
#
# App Store Connect takes every build number once. Who signs it is in
# `local.env`, as for tools/ipad.sh. Xcode must be signed in to that team.
set -e
cd "$(dirname "$0")/.."
BUILD=${1:?usage: tools/testflight.sh <build number> [upload]}
source ./local.env
: "${TEAM:?set TEAM in local.env}" "${BUNDLE:?set BUNDLE in local.env}"

sed -e "s/@TEAM@/$TEAM/" -e "s/@BUNDLE@/$BUNDLE/" \
  -e "s|^application/version=.*|application/version=\"$BUILD\"|" \
  tools/export_presets.template.cfg > export_presets.cfg
mkdir -p build/ios build/store
godot --headless --path . --export-release iOS build/ios/Glypha.ipa
# The game asks for none of these (see tools/ipad.sh).
for KEY in NSCameraUsageDescription NSMicrophoneUsageDescription NSPhotoLibraryUsageDescription; do
  plutil -remove $KEY build/ios/Glypha/Glypha-Info.plist
done

# The little that Godot can't do itself is linked in beside it.
clang -arch arm64 -target arm64-apple-ios15.0 -isysroot "$(xcrun --sdk iphoneos --show-sdk-path)" \
  -fobjc-arc -c native/mac.m -o build/ios/mac.o

# The archive is not signed: signing it for development would need a device in
# the team. The export below signs it for the store.
ARCHIVE=build/store/Glypha.xcarchive
xcodebuild -project build/ios/Glypha.xcodeproj -scheme Glypha -configuration Release \
  -destination "generic/platform=iOS" -derivedDataPath build/ios/derived -archivePath $ARCHIVE \
  DEVELOPMENT_TEAM=$TEAM CODE_SIGNING_ALLOWED=NO \
  OTHER_LDFLAGS="\$(inherited) $PWD/build/ios/mac.o" archive \
  | grep -E "error:|ARCHIVE (SUCCEEDED|FAILED)" | sort -u

DESTINATION=export
[ "$2" = upload ] && DESTINATION=upload
cat > build/store/options.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>$DESTINATION</string>
<key>teamID</key><string>$TEAM</string>
<key>signingStyle</key><string>automatic</string>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath $ARCHIVE -exportPath build/store \
  -exportOptionsPlist build/store/options.plist -allowProvisioningUpdates
