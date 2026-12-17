#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")"
mkdir -p "$HOME/.local/bin"
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

echo "=== 1. Installing XcodeGen (direct universal binary, no Homebrew needed) ==="
if ! command -v xcodegen >/dev/null 2>&1; then
  rm -rf /tmp/xcodegen_dl /tmp/xcodegen.zip
  curl -sL -o /tmp/xcodegen.zip "https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip"
  unzip -qo /tmp/xcodegen.zip -d /tmp/xcodegen_dl
  mkdir -p "$HOME/.local/share/xcodegen"
  cp -R /tmp/xcodegen_dl/xcodegen/share/xcodegen/* "$HOME/.local/share/xcodegen/" 2>/dev/null || true
  cp /tmp/xcodegen_dl/xcodegen/bin/xcodegen "$HOME/.local/bin/xcodegen"
  chmod +x "$HOME/.local/bin/xcodegen"
  xattr -cr "$HOME/.local/bin/xcodegen" 2>/dev/null || true
  rm -rf /tmp/xcodegen_dl /tmp/xcodegen.zip
fi
echo "xcodegen: $(xcodegen --version)"

echo "=== 2. Installing xcodes CLI (direct universal binary) ==="
if ! command -v xcodes >/dev/null 2>&1; then
  rm -rf /tmp/xcodes_dl /tmp/xcodes.zip
  curl -sL -o /tmp/xcodes.zip "https://github.com/XcodesOrg/xcodes/releases/download/2.2.1/xcodes.zip"
  unzip -qo /tmp/xcodes.zip -d /tmp/xcodes_dl
  cp /tmp/xcodes_dl/xcodes "$HOME/.local/bin/xcodes"
  chmod +x "$HOME/.local/bin/xcodes"
  xattr -cr "$HOME/.local/bin/xcodes" 2>/dev/null || true
  rm -rf /tmp/xcodes_dl /tmp/xcodes.zip
fi
echo "xcodes: $(xcodes version)"

# Persist PATH in ~/.zshrc
if ! grep -q '$HOME/.local/bin' "$HOME/.zshrc" 2>/dev/null; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
fi

echo "=== 3. Checking Xcode ==="
if [ ! -d "/Applications/Xcode.app" ]; then
  echo ""
  echo "============================================================"
  echo "✅ XcodeGen & xcodes installed cleanly (no Homebrew needed)!"
  echo ""
  echo "Now install Xcode 16.2 using your free Apple ID:"
  echo "  ~/.local/bin/xcodes install 16.2 --experimental-unxip"
  echo ""
  echo "Or download Xcode from the Mac App Store / developer.apple.com."
  echo "Once Xcode is installed in /Applications/Xcode.app, run:"
  echo "  cd ~/kinoteko-apple && ./prepare_mac_env.sh"
  echo "============================================================"
  exit 0
fi

echo "=== 4. Selecting Xcode & checking SDKs ==="
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept || true
xcodebuild -showsdks

if ! xcodebuild -showsdks | grep -q iphoneos; then
  echo "Downloading iOS platform SDK..."
  xcodebuild -downloadPlatform iOS
fi
if ! xcodebuild -showsdks | grep -q appletvos; then
  echo "Downloading tvOS platform SDK..."
  xcodebuild -downloadPlatform tvOS
fi

echo "=== 5. Building Kinoteko-iOS.ipa and Kinoteko-tvOS.ipa ==="
./build_ipa.sh
