#!/bin/bash
# 途行实时 RouteX Live: bare swiftc build (no Xcode project), unsigned IPA.
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
echo "SDK:"; xcrun -sdk iphoneos --show-sdk-version
APP_DIR="build/Payload/TuxingLive.app"
rm -rf build artifacts
mkdir -p "$APP_DIR" artifacts
xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -parse-as-library \
  -module-name TuxingLive \
  -framework SwiftUI -framework UIKit -framework PhotosUI -framework Foundation -framework Compression \
  app/TietongApp.swift app/Models.swift app/OfflineData.swift app/Services.swift app/Cache.swift app/Views.swift app/RoutingViews.swift app/EMUIcon.swift \
  -o "$APP_DIR/TuxingLive"
cp app/Info.plist "$APP_DIR/Info.plist"
python3 -c "import base64; open('build/Payload/TuxingLive.app/trains.json.gz','wb').write(base64.b64decode(open('app/trains.json.gz.b64').read()))"
test -f "$APP_DIR/trains.json.gz" || { echo "ERROR offline pack missing" >&2; exit 1; }
ls -lh "$APP_DIR/trains.json.gz"
cp -R app/en.lproj app/zh-Hans.lproj "$APP_DIR/"
plutil -lint "$APP_DIR/en.lproj/InfoPlist.strings" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings"
test -f "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR en.lproj missing" >&2; exit 1; }
test -f "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh-Hans.lproj missing" >&2; exit 1; }
grep -q "RouteX Live" "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR RouteX Live name missing" >&2; exit 1; }
grep -q "途行实时" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh name missing" >&2; exit 1; }
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" --sdk iphoneos app/LaunchScreen.storyboard
python3 - << 'PY'
import base64
pairs = [
    ("icon/icon-120.png.b64", "build/Payload/TuxingLive.app/AppIcon60x60@2x.png"),
    ("icon/icon-180.png.b64", "build/Payload/TuxingLive.app/AppIcon60x60@3x.png"),
    ("icon/icon-152.png.b64", "build/Payload/TuxingLive.app/AppIcon76x76@2x.png"),
    ("icon/icon-167.png.b64", "build/Payload/TuxingLive.app/AppIcon83.5x83.5@2x.png"),
    ("icon/icon-1024.png.b64", "build/Payload/TuxingLive.app/AppIcon1024.png"),
]
for src, dst in pairs:
    open(dst, "wb").write(base64.b64decode(open(src).read()))
print("icons decoded")
PY
test -f "$APP_DIR/TuxingLive" || { echo "ERROR binary missing" >&2; exit 1; }
file "$APP_DIR/TuxingLive"
plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
plutil -extract CFBundleDisplayName raw "$APP_DIR/Info.plist"
test "$(plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist")" = "com.andytransport.tuxinglive" || { echo "ERROR bundle id mismatch" >&2; exit 1; }
test "$(plutil -extract CFBundleVersion raw "$APP_DIR/Info.plist")" = "1" || { echo "ERROR build version mismatch" >&2; exit 1; }
strings "$APP_DIR/TuxingLive" | grep -q "kyfw.12306.cn" || { echo "ERROR 12306 host missing in binary" >&2; exit 1; }
if strings "$APP_DIR/TuxingLive" | grep -q "WKWebView"; then echo "ERROR WebView found" >&2; exit 1; fi
find "$APP_DIR" -type f | sort
cd build
zip -qr "../artifacts/TuxingLive-1.0.0-unsigned.ipa" Payload
cd ..
ls -lh artifacts/TuxingLive-1.0.0-unsigned.ipa
unzip -l artifacts/TuxingLive-1.0.0-unsigned.ipa
echo "OK TuxingLive IPA built"
