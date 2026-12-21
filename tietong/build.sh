#!/bin/bash
# 途行 TrackGo (Tietong): bare swiftc build (no Xcode project), unsigned IPA.
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
echo "SDK:"; xcrun -sdk iphoneos --show-sdk-version
APP_DIR="build/Payload/Tietong.app"
rm -rf build artifacts
mkdir -p "$APP_DIR" artifacts
xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -parse-as-library \
  -module-name Tietong \
  -framework SwiftUI -framework UIKit -framework Foundation -framework PhotosUI -framework Photos -framework ImageIO -framework MapKit -framework CoreLocation -framework StoreKit -framework CoreImage \
  app/TietongApp.swift app/Models.swift app/OfflineData.swift app/Services.swift app/Cache.swift app/Views.swift app/RoutingViews.swift app/EmuIcons.swift app/PlanMapViews.swift app/StationCoords.swift app/StationMapViews.swift app/TrainModelViews.swift app/EmuAssignmentViews.swift app/TicketViews.swift app/MemorialTicketViews.swift \
  -o "$APP_DIR/Tietong"
cp app/Info.plist "$APP_DIR/Info.plist"
python3 -c "import base64; open('build/Payload/Tietong.app/trains.json.gz','wb').write(base64.b64decode(open('app/trains.json.gz.b64').read())); open('build/Payload/Tietong.app/trains-prev.json.gz','wb').write(base64.b64decode(open('app/trains-prev.json.gz.b64').read()))"
test -f "$APP_DIR/trains.json.gz" || { echo "ERROR offline pack missing" >&2; exit 1; }
ls -lh "$APP_DIR/trains.json.gz"
cp -R app/en.lproj app/zh-Hans.lproj "$APP_DIR/"
plutil -lint "$APP_DIR/en.lproj/InfoPlist.strings" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings"
test -f "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR en.lproj missing" >&2; exit 1; }
test -f "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh-Hans.lproj missing" >&2; exit 1; }
grep -q TrackGo "$APP_DIR/en.lproj/InfoPlist.strings" || { echo "ERROR TrackGo name missing" >&2; exit 1; }
grep -q "途行" "$APP_DIR/zh-Hans.lproj/InfoPlist.strings" || { echo "ERROR zh name missing" >&2; exit 1; }
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" --sdk iphoneos app/LaunchScreen.storyboard
python3 - << 'PY'
import base64
pairs = [
    ("icon/icon-120.png.b64", "build/Payload/Tietong.app/AppIcon60x60@2x.png"),
    ("icon/icon-180.png.b64", "build/Payload/Tietong.app/AppIcon60x60@3x.png"),
    ("icon/icon-152.png.b64", "build/Payload/Tietong.app/AppIcon76x76@2x.png"),
    ("icon/icon-167.png.b64", "build/Payload/Tietong.app/AppIcon83.5x83.5@2x.png"),
    ("icon/icon-1024.png.b64", "build/Payload/Tietong.app/AppIcon1024.png"),
    ("icon/splash-288.png.b64", "build/Payload/Tietong.app/SplashIcon.png"),
]
for src, dst in pairs:
    open(dst, "wb").write(base64.b64decode(open(src).read()))
print("icons decoded")
PY

python3 - << 'PY2'
import base64
for name in ["Goldwhite","Silverred"]:
    low=name.lower()
    for px,suffix in [(120,"60x60@2x"),(180,"60x60@3x"),(152,"76x76@2x"),(167,"83.5x83.5@2x")]:
        open(f"build/Payload/Tietong.app/AppIcon{name}{suffix}.png","wb").write(base64.b64decode(open(f"icon/alt/alt-{low}-{px}.png.b64").read()))
    open(f"build/Payload/Tietong.app/Splash{name}.png","wb").write(base64.b64decode(open(f"icon/alt/splash-{low}-288.png.b64").read()))
print("alt icons decoded")
PY2
test -f "$APP_DIR/SplashIcon.png" || { echo "ERROR splash icon missing" >&2; exit 1; }
python3 - << 'PY3'
import base64, glob, os
for src in sorted(glob.glob("icon/model-heads/*.webp.b64")):
    key = os.path.basename(src)[:-9]
    open(f"build/Payload/Tietong.app/ModelHead-{key}.webp", "wb").write(base64.b64decode(open(src).read()))
print("model head images decoded")
PY3
# Asset catalog app icon (App Store Connect requires Assets.car + CFBundleIconName)
rm -rf /tmp/Assets.xcassets
mkdir -p /tmp/Assets.xcassets/AppIcon.appiconset /tmp/Assets.xcassets/TrainTabIcon.imageset /tmp/Assets.xcassets/TrainTabIconWhite.imageset /tmp/Assets.xcassets/TrainTabIconBlack.imageset /tmp/Assets.xcassets/ModelTrainIcon.imageset
python3 -c "import base64; [open(f'/tmp/Assets.xcassets/{d}.imageset/{n}@{s}x.png','wb').write(base64.b64decode(open(f'icon/{f}-{px}.png.b64').read())) for d,n,f in [('TrainTabIcon','train-tab','train-tab'),('TrainTabIconWhite','train-tab-white','train-tab-white'),('TrainTabIconBlack','train-tab-black','train-tab-black')] for s,px in [(2,60),(3,90)]]"
python3 -c "import base64; [open(f'/tmp/Assets.xcassets/ModelTrainIcon.imageset/model-train@{s}x.png','wb').write(base64.b64decode(open(f'icon/model-train-{px}.png.b64').read())) for s,px in [(2,72),(3,108)]]"
cat > /tmp/Assets.xcassets/ModelTrainIcon.imageset/Contents.json <<'JSON4'
{"images":[{"filename":"model-train@2x.png","idiom":"universal","scale":"2x"},{"filename":"model-train@3x.png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1},"properties":{"template-rendering-intent":"template"}}
JSON4
cat > /tmp/Assets.xcassets/TrainTabIcon.imageset/Contents.json <<'JSON2'
{"images":[{"filename":"train-tab@2x.png","idiom":"universal","scale":"2x"},{"filename":"train-tab@3x.png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1},"properties":{"template-rendering-intent":"original"}}
JSON2
cat > /tmp/Assets.xcassets/TrainTabIconBlack.imageset/Contents.json <<'JSON5'
{"images":[{"filename":"train-tab-black@2x.png","idiom":"universal","scale":"2x"},{"filename":"train-tab-black@3x.png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1},"properties":{"template-rendering-intent":"original"}}
JSON5
cat > /tmp/Assets.xcassets/TrainTabIconWhite.imageset/Contents.json <<'JSON3'
{"images":[{"filename":"train-tab-white@2x.png","idiom":"universal","scale":"2x"},{"filename":"train-tab-white@3x.png","idiom":"universal","scale":"3x"}],"info":{"author":"xcode","version":1},"properties":{"template-rendering-intent":"original"}}
JSON3
cp "$APP_DIR/AppIcon60x60@2x.png" "$APP_DIR/AppIcon60x60@3x.png" "$APP_DIR/AppIcon76x76@2x.png" "$APP_DIR/AppIcon83.5x83.5@2x.png" "$APP_DIR/AppIcon1024.png" /tmp/Assets.xcassets/AppIcon.appiconset/
cat > /tmp/Assets.xcassets/AppIcon.appiconset/Contents.json <<'JSON'
{"images":[
{"filename":"AppIcon60x60@2x.png","idiom":"iphone","scale":"2x","size":"60x60"},
{"filename":"AppIcon60x60@3x.png","idiom":"iphone","scale":"3x","size":"60x60"},
{"filename":"AppIcon76x76@2x.png","idiom":"ipad","scale":"2x","size":"76x76"},
{"filename":"AppIcon83.5x83.5@2x.png","idiom":"ipad","scale":"2x","size":"83.5x83.5"},
{"filename":"AppIcon1024.png","idiom":"ios-marketing","scale":"1x","size":"1024x1024"}
],"info":{"author":"xcode","version":1}}
JSON
xcrun actool --compile "$APP_DIR" --platform iphoneos --minimum-deployment-target 16.0 --app-icon AppIcon --output-partial-info-plist /tmp/partial-info.plist /tmp/Assets.xcassets
test -f "$APP_DIR/Assets.car" || { echo "ERROR Assets.car missing" >&2; exit 1; }
test -f "$APP_DIR/Tietong" || { echo "ERROR binary missing" >&2; exit 1; }
file "$APP_DIR/Tietong"
plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
plutil -extract CFBundleDisplayName raw "$APP_DIR/Info.plist"
# Watch app (watchOS 10+, offline train query, shares trains.json.gz)
WATCH_DIR="$APP_DIR/Watch/TietongWatch.app"
mkdir -p "$WATCH_DIR"
for WARCH in arm64 arm64_32; do
  xcrun -sdk watchos swiftc -target $WARCH-apple-watchos10.0 -O -parse-as-library \
    -module-name TietongWatch \
    -framework SwiftUI -framework Foundation -lcompression \
    app/WatchApp.swift app/Models.swift app/OfflineData.swift \
    -o "/tmp/TietongWatch-$WARCH"
done
xcrun lipo -create /tmp/TietongWatch-arm64 /tmp/TietongWatch-arm64_32 -output "$WATCH_DIR/TietongWatch"
xcrun lipo -info "$WATCH_DIR/TietongWatch"
cp app/WatchInfo.plist "$WATCH_DIR/Info.plist"
cp "$APP_DIR/trains.json.gz" "$WATCH_DIR/trains.json.gz"
cp -R app/en.lproj app/zh-Hans.lproj "$WATCH_DIR/"
rm -rf /tmp/WatchAssets.xcassets
mkdir -p /tmp/WatchAssets.xcassets/AppIcon.appiconset
cp "$APP_DIR/AppIcon1024.png" /tmp/WatchAssets.xcassets/AppIcon.appiconset/AppIcon1024.png
cat > /tmp/WatchAssets.xcassets/AppIcon.appiconset/Contents.json <<'JSONW'
{"images":[{"filename":"AppIcon1024.png","idiom":"universal","platform":"watchos","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSONW
xcrun actool --compile "$WATCH_DIR" --platform watchos --minimum-deployment-target 10.0 --app-icon AppIcon --output-partial-info-plist /tmp/watch-partial-info.plist /tmp/WatchAssets.xcassets
test -f "$WATCH_DIR/Assets.car" || { echo "ERROR Watch Assets.car missing" >&2; exit 1; }
test -f "$WATCH_DIR/TietongWatch" || { echo "ERROR Watch binary missing" >&2; exit 1; }
file "$WATCH_DIR/TietongWatch"
plutil -extract CFBundleIdentifier raw "$WATCH_DIR/Info.plist"
find "$APP_DIR" -type f | sort || true
cd build
zip -qr "../artifacts/Tuxing-1.0.0-unsigned.ipa" Payload
cd ..
ls -lh artifacts/Tuxing-1.0.0-unsigned.ipa
echo "OK Tietong IPA built"
