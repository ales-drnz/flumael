#!/bin/sh
# The Mac app for the App Store and TestFlight, one step at a time:
#   tool/store/mac.sh archive   builds it, signed for development
#   tool/store/mac.sh package   signs it for the store, as a .pkg to look at
#   tool/store/mac.sh upload    signs it again and SENDS it to App Store Connect
#
# Everything lands in build/macos/store. The last two need the team's account
# in Xcode, whose certificates for the store are made and kept by Apple: they
# may add certificates and profiles to the account. `archive` changes nothing
# outside this computer. The version is pubspec.yaml's, and the number after
# its + goes up at every upload.
set -eu
export LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
team=TWLBX27836
cd "$(dirname "$0")/../.."
out=build/macos/store
archive=$out/Flumael.xcarchive
app=$archive/Products/Applications/Flumael.app

fail() {
  echo "mac.sh: $1" >&2
  exit 1
}

# What the store refuses, looked for before it does.
check() {
  signed=$(codesign -d --entitlements - --xml "$1" 2>/dev/null | plutil -convert xml1 -o - -)
  echo "$signed" | grep -A1 'com.apple.security.app-sandbox' | grep -q '<true/>' ||
    fail 'the app is not in the sandbox'
  if echo "$signed" | grep -q temporary-exception; then
    fail 'the app asks for an exception to the sandbox'
  fi
  codesign --verify --deep --strict "$1"
  for binary in "$1"/Contents/MacOS/* "$1"/Contents/Frameworks/*.framework; do
    case $binary in *.framework) binary=$binary/$(basename "$binary" .framework) ;; esac
    archs=$(lipo -archs "$binary")
    for arch in arm64 x86_64; do
      case " $archs " in *" $arch "*) ;; *) fail "no $arch in $binary" ;; esac
    done
  done
  test -f "$1/Contents/Resources/PrivacyInfo.xcprivacy" || fail 'no privacy manifest'
}

# send <export|upload>
send() {
  test -d "$archive" || fail 'no archive: run "archive" first'
  options=$out/$1.plist
  cat > "$options" <<P
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>$1</string>
<key>teamID</key><string>$team</string>
<key>signingStyle</key><string>automatic</string>
<key>manageAppVersionAndBuildNumber</key><false/>
<key>uploadSymbols</key><true/>
</dict></plist>
P
  xcodebuild -exportArchive -archivePath "$archive" -exportPath "$out/$1" \
    -exportOptionsPlist "$options" -allowProvisioningUpdates
}

case ${1:-} in
  archive)
    flutter build macos --release --config-only
    rm -rf "$archive"
    xcodebuild archive -workspace macos/Runner.xcworkspace -scheme Runner \
      -configuration Release -destination 'generic/platform=macOS' \
      -archivePath "$archive" \
      DEVELOPMENT_TEAM=$team CODE_SIGN_STYLE=Automatic \
      CODE_SIGN_IDENTITY='Apple Development'
    check "$app"
    echo "Archived: $archive"
    ;;
  package)
    send export
    pkgutil --check-signature "$out"/export/*.pkg
    ;;
  upload)
    check "$app"
    printf 'Send Flumael %s (%s) for the Mac to App Store Connect? Type "upload": ' \
      "$(defaults read "$PWD/$app/Contents/Info" CFBundleShortVersionString)" \
      "$(defaults read "$PWD/$app/Contents/Info" CFBundleVersion)"
    read -r answer
    test "$answer" = upload || fail 'nothing was sent'
    send upload
    ;;
  *)
    sed -n '2,12p' "$0"
    exit 2
    ;;
esac
