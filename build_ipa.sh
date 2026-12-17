#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

rm -rf assets/iOSAssets.xcassets assets/tvOSAssets.xcassets
mkdir -p dist assets/iOSAssets.xcassets/AppIcon.appiconset
mkdir -p "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon.imagestack/Front.imagestacklayer/Content.imageset"
mkdir -p "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon.imagestack/Back.imagestacklayer/Content.imageset"
mkdir -p "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack/Front.imagestacklayer/Content.imageset"
mkdir -p "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack/Back.imagestacklayer/Content.imageset"

echo "=== 1. Generating opaque iOS & tvOS AppIcon assets from Kinoteko logo ==="
swift - <<'SWIFT'
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

func renderIcon(srcPath: String, dstPath: String, width: Int, height: Int, paddingRatio: CGFloat, opaque: Bool) {
    let srcURL = URL(fileURLWithPath: srcPath)
    guard let src = CGImageSourceCreateWithURL(srcURL as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load \(srcPath)")
    }
    let cs = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo: UInt32 = opaque
        ? CGImageAlphaInfo.noneSkipLast.rawValue
        : CGImageAlphaInfo.premultipliedLast.rawValue
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: bitmapInfo) else {
        fatalError("Failed to create CGContext")
    }
    if opaque {
        ctx.setFillColor(red: 9.0/255.0, green: 9.0/255.0, blue: 12.0/255.0, alpha: 1.0)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
    let minSide = CGFloat(min(width, height)) * (1.0 - paddingRatio * 2.0)
    let rect = CGRect(
        x: (CGFloat(width) - minSide) / 2.0,
        y: (CGFloat(height) - minSide) / 2.0,
        width: minSide,
        height: minSide
    )
    ctx.interpolationQuality = .high
    ctx.draw(img, in: rect)
    guard let outImg = ctx.makeImage(),
          let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: dstPath) as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Failed to write \(dstPath)")
    }
    CGImageDestinationAddImage(dest, outImg, nil)
    CGImageDestinationFinalize(dest)
}

let src = "assets/icon-512.png"
renderIcon(srcPath: src, dstPath: "assets/iOSAssets.xcassets/AppIcon.appiconset/icon-1024.png", width: 1024, height: 1024, paddingRatio: 0.0, opaque: true)
renderIcon(srcPath: src, dstPath: "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon.imagestack/Back.imagestacklayer/Content.imageset/icon.png", width: 400, height: 240, paddingRatio: 0.12, opaque: true)
renderIcon(srcPath: src, dstPath: "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon.imagestack/Front.imagestacklayer/Content.imageset/icon.png", width: 400, height: 240, paddingRatio: 0.12, opaque: false)
renderIcon(srcPath: src, dstPath: "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack/Back.imagestacklayer/Content.imageset/icon.png", width: 1280, height: 768, paddingRatio: 0.12, opaque: true)
renderIcon(srcPath: src, dstPath: "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/App Icon - App Store.imagestack/Front.imagestacklayer/Content.imageset/icon.png", width: 1280, height: 768, paddingRatio: 0.12, opaque: false)
print("Generated all opaque iOS & tvOS icons cleanly.")
SWIFT

cat > assets/iOSAssets.xcassets/Contents.json <<'EOF'
{ "info": { "author": "xcode", "version": 1 } }
EOF
cat > assets/iOSAssets.xcassets/AppIcon.appiconset/Contents.json <<'EOF'
{
  "images": [
    { "filename": "icon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024" }
  ],
  "info": { "author": "xcode", "version": 1 }
}
EOF

cat > assets/tvOSAssets.xcassets/Contents.json <<'EOF'
{ "info": { "author": "xcode", "version": 1 } }
EOF
cat > "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/Contents.json" <<'EOF'
{
  "assets": [
    { "filename": "App Icon.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "400x240" },
    { "filename": "App Icon - App Store.imagestack", "idiom": "tv", "role": "primary-app-icon", "size": "1280x768" }
  ],
  "info": { "author": "xcode", "version": 1 }
}
EOF
for STACK in "App Icon.imagestack" "App Icon - App Store.imagestack"; do
  cat > "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/$STACK/Contents.json" <<'EOF'
{
  "info": { "author": "xcode", "version": 1 },
  "layers": [
    { "filename": "Front.imagestacklayer" },
    { "filename": "Back.imagestacklayer" }
  ]
}
EOF
  for LAYER in "Front.imagestacklayer" "Back.imagestacklayer"; do
    cat > "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/$STACK/$LAYER/Contents.json" <<'EOF'
{ "info": { "author": "xcode", "version": 1 } }
EOF
    cat > "assets/tvOSAssets.xcassets/App Icon & Top Shelf Image.brandassets/$STACK/$LAYER/Content.imageset/Contents.json" <<'EOF'
{
  "images": [ { "filename": "icon.png", "idiom": "tv", "scale": "1x" } ],
  "info": { "author": "xcode", "version": 1 }
}
EOF
  done
done

echo "=== 2. Generating Kinoteko.xcodeproj with xcodegen ==="
xcodegen generate

echo "=== 3. Building Kinoteko-iOS.ipa (iphoneos, unsigned for Sideloadly/AltStore) ==="
rm -rf build/ios build/Payload_iOS dist/Kinoteko-iOS.ipa
xcodebuild -project Kinoteko.xcodeproj \
  -scheme Kinoteko \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/ios \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

mkdir -p build/Payload_iOS/Payload
cp -R build/ios/Build/Products/Release-iphoneos/Kinoteko.app build/Payload_iOS/Payload/
(cd build/Payload_iOS && zip -qr ../../dist/Kinoteko-iOS.ipa Payload)
echo "✅ Built: dist/Kinoteko-iOS.ipa ($(du -h dist/Kinoteko-iOS.ipa | awk '{print $1}'))"

echo "=== 4. Building Kinoteko-tvOS.ipa (appletvos, unsigned for Sideloadly) ==="
if xcodebuild -showsdks | grep -q appletvos; then
  rm -rf build/tvos build/Payload_tvOS dist/Kinoteko-tvOS.ipa
  xcodebuild -project Kinoteko.xcodeproj \
    -scheme KinotekoTV \
    -configuration Release \
    -sdk appletvos \
    -derivedDataPath build/tvos \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    build

  mkdir -p build/Payload_tvOS/Payload
  cp -R build/tvos/Build/Products/Release-appletvos/KinotekoTV.app build/Payload_tvOS/Payload/
  (cd build/Payload_tvOS && zip -qr ../../dist/Kinoteko-tvOS.ipa Payload)
  echo "✅ Built: dist/Kinoteko-tvOS.ipa ($(du -h dist/Kinoteko-tvOS.ipa | awk '{print $1}'))"
else
  echo "⚠️ tvOS SDK not installed on this runner — built iOS only."
fi

ls -lh dist/
