#!/bin/bash
# 音色克隆器 VoiceClone: bare swiftc build (no Xcode project), unsigned IPA.
# 模型随包打包（.app/Model/），只复制必需文件：
#   不打包 espeak-ng-data（sherpa-onnx v2.x 已移除 espeak-ng，走 lexicon 路径）
#   不打包 test_wavs（模型自带测试音频不进 App）
set -e
cd "$(dirname "$0")"
echo "Xcode:"; xcodebuild -version
echo "SDK:"; xcrun -sdk iphoneos --show-sdk-version

APP_DIR="build/Payload/VoiceClone.app"
rm -rf build artifacts
mkdir -p "$APP_DIR/Model" artifacts vendor/extracted models

# 图标以 .b64 文本入仓（连接器只能推文本），构建时解码
for p in icon/*.png.b64; do
  [ -f "$p" ] || continue
  out="${p%.b64}"
  [ -f "$out" ] || base64 -D < "$p" > "$out" 2>/dev/null || base64 -d < "$p" > "$out"
done

# ---- 第三方静态库（版本与官方 Package.swift 锁定一致，校验 SHA-256）----
SHERPA_ZIP="vendor/sherpa-onnx-v2.0.4-ios-static.xcframework.zip"
SHERPA_SHA="4a4e58ea56acfb240003cb2fcf15c88117b3afbc75e779ab7fa12c7a005c8979"
ORT_ZIP="vendor/onnxruntime-ios-static-xcframework-1.28.2.xcframework.zip"
ORT_SHA="2c2299acbb461d26d4bac4bc85985d40e7c7177ed6072703ae0846d88b0b4599"

fetch_zip() {
  local file="$1" sha="$2" url="$3"
  if [ ! -f "$file" ]; then
    echo "Downloading $url"
    curl -sL --retry 3 -o "$file" "$url"
  fi
  echo "$sha  $file" | shasum -a 256 -c -
}
fetch_zip "$SHERPA_ZIP" "$SHERPA_SHA" \
  "https://github.com/k2-fsa/sherpa-onnx/releases/download/xcframework/sherpa-onnx-v2.0.4-ios-static.xcframework.zip"
fetch_zip "$ORT_ZIP" "$ORT_SHA" \
  "https://github.com/csukuangfj/onnxruntime-libs/releases/download/v1.28.2/onnxruntime-ios-static-xcframework-1.28.2.xcframework.zip"
unzip -qo "$SHERPA_ZIP" -d vendor/extracted
unzip -qo "$ORT_ZIP" -d vendor/extracted
test -f "vendor/extracted/sherpa-onnx.xcframework/ios-arm64/SherpaOnnxC.framework/SherpaOnnxC" \
  || { echo "ERROR SherpaOnnxC arm64 slice missing" >&2; exit 1; }
test -f "vendor/extracted/onnxruntime.xcframework/ios-arm64/onnxruntime.framework/onnxruntime" \
  || { echo "ERROR onnxruntime arm64 slice missing" >&2; exit 1; }

# ---- 模型文件（缺失时从官方 release 下载）----
MODEL_SRC="models/sherpa-onnx-zipvoice-distill-int8-zh-en-emilia"
if [ ! -f "$MODEL_SRC/decoder.int8.onnx" ]; then
  echo "Downloading ZipVoice model"
  curl -sL --retry 3 -o models/sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2 \
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2"
  tar xf models/sherpa-onnx-zipvoice-distill-int8-zh-en-emilia.tar.bz2 -C models
fi
if [ ! -f "models/vocos_24khz.onnx" ]; then
  curl -sL --retry 3 -o models/vocos_24khz.onnx \
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/vocoder-models/vocos_24khz.onnx"
fi
if [ ! -f "models/lexicon-en-us.txt" ]; then
  curl -sL --retry 3 -o models/lexicon-en-us.txt \
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/lexicon-en-us.txt"
fi

for f in encoder.int8.onnx decoder.int8.onnx tokens.txt lexicon.txt; do
  cp "$MODEL_SRC/$f" "$APP_DIR/Model/$f"
done
cp models/vocos_24khz.onnx "$APP_DIR/Model/vocos_24khz.onnx"
cp models/lexicon-en-us.txt "$APP_DIR/Model/lexicon-en-us.txt"
ls -lh "$APP_DIR/Model"
# 明确禁止进包
test ! -e "$APP_DIR/Model/espeak-ng-data" || { echo "ERROR espeak-ng-data must not ship" >&2; exit 1; }
test ! -e "$APP_DIR/Model/test_wavs" || { echo "ERROR test_wavs must not ship" >&2; exit 1; }

# ---- Swift 源码（新增文件记得同步这里）----
SWIFT_FILES="app/VoiceCloneApp.swift app/Store.swift app/Audio.swift app/Engine.swift app/Views.swift app/SherpaOnnx.swift"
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
  -module-name VoiceClone \
  -D SWIFT_PACKAGE \
  -F vendor/extracted/sherpa-onnx.xcframework/ios-arm64 \
  -F vendor/extracted/onnxruntime.xcframework/ios-arm64 \
  -framework SwiftUI -framework UIKit -framework Foundation \
  -framework AVFoundation -framework Speech -framework UniformTypeIdentifiers \
  -framework SherpaOnnxC -framework onnxruntime \
  -lc++ \
  $SWIFT_FILES \
  -o "$APP_DIR/VoiceClone"

cp app/Info.plist "$APP_DIR/Info.plist"
cp icon/splash-288.png "$APP_DIR/SplashIcon.png"
xcrun ibtool --compile "$APP_DIR/LaunchScreen.storyboardc" --sdk iphoneos app/LaunchScreen.storyboard

# Asset catalog app icon (App Store Connect 需要 Assets.car + CFBundleIconName)
rm -rf /tmp/vc-Assets.xcassets
mkdir -p /tmp/vc-Assets.xcassets/AppIcon.appiconset
cp icon/icon-120.png /tmp/vc-Assets.xcassets/AppIcon.appiconset/AppIcon60x60@2x.png
cp icon/icon-180.png /tmp/vc-Assets.xcassets/AppIcon.appiconset/AppIcon60x60@3x.png
cp icon/icon-152.png /tmp/vc-Assets.xcassets/AppIcon.appiconset/AppIcon76x76@2x.png
cp icon/icon-167.png /tmp/vc-Assets.xcassets/AppIcon.appiconset/AppIcon83.5x83.5@2x.png
cp icon/icon-1024.png /tmp/vc-Assets.xcassets/AppIcon.appiconset/AppIcon1024.png
cat > /tmp/vc-Assets.xcassets/AppIcon.appiconset/Contents.json <<'JSON'
{"images":[
{"filename":"AppIcon60x60@2x.png","idiom":"iphone","scale":"2x","size":"60x60"},
{"filename":"AppIcon60x60@3x.png","idiom":"iphone","scale":"3x","size":"60x60"},
{"filename":"AppIcon76x76@2x.png","idiom":"ipad","scale":"2x","size":"76x76"},
{"filename":"AppIcon83.5x83.5@2x.png","idiom":"ipad","scale":"2x","size":"83.5x83.5"},
{"filename":"AppIcon1024.png","idiom":"ios-marketing","scale":"1x","size":"1024x1024"}
],"info":{"author":"xcode","version":1}}
JSON
xcrun actool --compile "$APP_DIR" --platform iphoneos --minimum-deployment-target 16.0 \
  --app-icon AppIcon --output-partial-info-plist /tmp/vc-partial-info.plist /tmp/vc-Assets.xcassets

# ---- 验包 ----
test -f "$APP_DIR/Assets.car" || { echo "ERROR Assets.car missing" >&2; exit 1; }
test -f "$APP_DIR/VoiceClone" || { echo "ERROR binary missing" >&2; exit 1; }
file "$APP_DIR/VoiceClone"
plutil -extract CFBundleIdentifier raw "$APP_DIR/Info.plist"
plutil -extract CFBundleDisplayName raw "$APP_DIR/Info.plist"
plutil -extract CFBundleShortVersionString raw "$APP_DIR/Info.plist"
for f in encoder.int8.onnx decoder.int8.onnx tokens.txt lexicon.txt lexicon-en-us.txt vocos_24khz.onnx; do
  test -s "$APP_DIR/Model/$f" || { echo "ERROR model file missing/empty: $f" >&2; exit 1; }
done
du -sh "$APP_DIR"
cd build
zip -qr "../artifacts/VoiceClone-1.0.0-unsigned.ipa" Payload
cd ..
ls -lh artifacts/VoiceClone-1.0.0-unsigned.ipa
echo "OK VoiceClone IPA built"
