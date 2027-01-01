#!/bin/bash
# 高考3500词 GaokaoWords3500: bare swiftc build (no Xcode project), unsigned IPA.
# 词表 data/words3500.json（4222 条，含 freq/rank）复制入包；数据不进公开仓。
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
echo "SDK:"; xcrun -sdk iphoneos --show-sdk-version
APP_DIR="build/Payload/GaokaoWords3500.app"
rm -rf build
mkdir -p "$APP_DIR" artifacts

SWIFT_FILES="app/GaokaoWordsApp.swift app/Glass.swift app/Words3500.swift app/PrintWords.swift"
for f in $SWIFT_FILES; do
  test -f "$f" || { echo "ERROR missing $f" >&2; exit 1; }
done
for f in app/*.swift; do
  case " $SWIFT_FILES " in
    *" $f "*) ;;
    *) echo "ERROR $f not listed in build.sh SWIFT_FILES" >&2; exit 1 ;;
  esac
done

xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -parse-as-library \
  -module-name GaokaoWords3500 \
  -framework SwiftUI -framework UIKit -framework Foundation \
  -framework AVFoundation -framework PDFKit \
  $SWIFT_FILES \
  -o "$APP_DIR/GaokaoWords3500"

cp app/Info.plist "$APP_DIR/Info.plist"

# 词表入包（支持 gz.b64 推送形式）
if [ -f data/words3500.json.gz.b64 ]; then
  python3 -c "import base64,gzip;open('$APP_DIR/words3500.json','wb').write(gzip.decompress(base64.b64decode(open('data/words3500.json.gz.b64','rb').read())) )"
  echo "words3500.json from data/words3500.json.gz.b64"
elif [ -f data/words3500.json ]; then
  cp data/words3500.json "$APP_DIR/words3500.json"
  echo "words3500.json from data/"
elif [ "$ALLOW_EXAMPLE_WORDS" = "1" ] && [ -f data/words3500.example.json ]; then
  # CI 代码-only 构建：词表数据不进公开仓，先用示例词表编译，完整词表本地注入 IPA
  cp data/words3500.example.json "$APP_DIR/words3500.json"
  echo "words3500.json from EXAMPLE (CI code-only build)"
else
  echo "ERROR words3500.json not found" >&2
  exit 1
fi
python3 - << 'PYEOF'
import json, collections
with open("build/Payload/GaokaoWords3500.app/words3500.json", encoding="utf-8") as f:
    wl = json.load(f).get("words", [])
ids = [w["word"].lower() for w in wl]
dups = [k for k, v in collections.Counter(ids).items() if v > 1]
print("words3500:", len(wl), "unique:", len(set(ids)), "duplicates:", dups[:10])
import os
if os.environ.get("ALLOW_EXAMPLE_WORDS") != "1":
    assert len(wl) == 4222, f"expected 4222 words, got {len(wl)}"
assert not dups, "duplicate words in words3500.json"
assert all("freq" in w and "rank" in w and "freqUnit" in w for w in wl), "freq/rank/freqUnit missing"
assert [w["rank"] for w in wl] == list(range(1, len(wl) + 1)), "rank not continuous"
assert all(wl[i]["freq"] >= wl[i + 1]["freq"] for i in range(len(wl) - 1)), "freq not descending"
print("words3500 checks ok:", len(wl), "rank continuous, freq descending, top:", wl[0]["word"], wl[0]["freq"])
PYEOF

# 图标：优先解码 .b64，否则直接用 PNG
python3 - << 'PY'
import base64, os, shutil
pairs = [
    ("icon/icon-120.png", "build/Payload/GaokaoWords3500.app/AppIcon60x60@2x.png"),
    ("icon/icon-180.png", "build/Payload/GaokaoWords3500.app/AppIcon60x60@3x.png"),
    ("icon/icon-152.png", "build/Payload/GaokaoWords3500.app/AppIcon76x76@2x.png"),
    ("icon/icon-167.png", "build/Payload/GaokaoWords3500.app/AppIcon83.5x83.5@2x.png"),
    ("icon/icon-1024.png", "build/Payload/GaokaoWords3500.app/AppIcon1024.png"),
]
for src, dst in pairs:
    if os.path.exists(src + ".b64"):
        open(dst, "wb").write(base64.b64decode(open(src + ".b64").read()))
    elif os.path.exists(src):
        shutil.copyfile(src, dst)
    else:
        raise SystemExit(f"ERROR icon missing: {src} (run icon/make_icon.py)")
print("icons ok")
PY

# Assets.car: actool 编译 AppIcon
python3 - << 'PYEOF'
import base64, json, os, shutil
base = "build/Assets.xcassets/AppIcon.appiconset"
os.makedirs(base, exist_ok=True)
images = [
    ("icon-120.png", "iphone", "60x60", "2x"),
    ("icon-180.png", "iphone", "60x60", "3x"),
    ("icon-152.png", "ipad", "76x76", "2x"),
    ("icon-167.png", "ipad", "83.5x83.5", "2x"),
    ("icon-1024.png", "ios-marketing", "1024x1024", "1x"),
]
entries = []
for fn, idiom, size, scale in images:
    src = os.path.join("icon", fn)
    if os.path.exists(src + ".b64"):
        open(os.path.join(base, fn), "wb").write(base64.b64decode(open(src + ".b64").read()))
    else:
        shutil.copyfile(src, os.path.join(base, fn))
    entries.append({"filename": fn, "idiom": idiom, "scale": scale, "size": size})
json.dump({"images": entries, "info": {"author": "xcode", "version": 1}}, open(os.path.join(base, "Contents.json"), "w"))
json.dump({"info": {"author": "xcode", "version": 1}}, open("build/Assets.xcassets/Contents.json", "w"))
print("xcassets ok")
PYEOF
xcrun actool build/Assets.xcassets --compile "$APP_DIR" --platform iphoneos \
  --minimum-deployment-target 16.0 --app-icon AppIcon \
  --output-partial-info-plist build/assetcatalog-info.plist
test -f "$APP_DIR/Assets.car" || { echo "ERROR Assets.car missing" >&2; exit 1; }
echo "Assets.car ok"

test -f "$APP_DIR/GaokaoWords3500" || { echo "ERROR binary missing" >&2; exit 1; }
test -f "$APP_DIR/words3500.json" || { echo "ERROR words3500.json missing in bundle" >&2; exit 1; }
file "$APP_DIR/GaokaoWords3500"
echo "BundleID:"; plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
echo "DisplayName:"; plutil -extract CFBundleDisplayName raw "$APP_DIR/Info.plist"
echo "Version:"; plutil -extract CFBundleShortVersionString raw "$APP_DIR/Info.plist"
plutil -extract CFBundleVersion raw "$APP_DIR/Info.plist"
echo "Bundle file count:"
find "$APP_DIR" -type f | wc -l
VERSION=$(plutil -extract CFBundleShortVersionString raw "$APP_DIR/Info.plist")
cd build
zip -qr "../artifacts/GaokaoWords3500-$VERSION-unsigned.ipa" Payload
cd ..
ls -lh "artifacts/GaokaoWords3500-$VERSION-unsigned.ipa"
unzip -l "artifacts/GaokaoWords3500-$VERSION-unsigned.ipa" | tail -3
echo "OK GaokaoWords3500 IPA built"
