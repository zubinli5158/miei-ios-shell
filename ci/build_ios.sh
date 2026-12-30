#!/usr/bin/env bash
# 在 GitHub Actions macOS runner 上生成 Capacitor iOS 工程、套上米爷图标，编出未签名 ipa。
set -euo pipefail

echo "== 1. Capacitor iOS 工程 =="
npm install --no-audit --no-fund
npx cap add ios || true
npx cap sync ios

echo "== 2. 品牌图标（Muse 出图） =="
python3 -m pip install --user --quiet --break-system-packages pillow || python3 -m pip install --quiet --break-system-packages pillow
curl -fsSL "https://aka.doubaocdn.com/s/XEqVxu26SW" -o /tmp/src.webp
file /tmp/src.webp
python3 - <<'PY'
from PIL import Image
import glob, os, sys
src = Image.open("/tmp/src.webp").convert("RGB").resize((1024, 1024), Image.LANCZOS)
src.save("/tmp/icon1024.png")
appset = None
for root, dirs, files in os.walk("ios"):
    if root.endswith("AppIcon.appiconset"):
        appset = root
        break
if not appset:
    print("no AppIcon.appiconset found"); sys.exit(1)
print("appiconset:", appset)
for f in sorted(glob.glob(os.path.join(appset, "*.png"))):
    im = Image.open(f)
    w, h = im.size
    src.resize((w, h), Image.LANCZOS).save(f)
    print("  icon", os.path.basename(f), w, h)
src.resize((1024, 1024), Image.LANCZOS).save(os.path.join(appset, "AppIcon-1024.png"))
PY

echo "== 3. 版本与显示名 =="
PLIST=$(grep -rl "CFBundleDisplayName" ios --include=Info.plist | head -1 || true)
echo "plist: ${PLIST:-none}"
if [ -n "${PLIST:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString 1.1" "$PLIST" || true
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion 2" "$PLIST" || true
fi

echo "== 4. xcodebuild =="
cd ios/App
xcodebuild -workspace App.xcworkspace -scheme App -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath build -quiet \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  EXPANDED_CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM="" PROVISIONING_PROFILE_SPECIFIER="" \
  MARKETING_VERSION=1.1 CURRENT_PROJECT_VERSION=2
cd ../..

echo "== 5. 打 ipa =="
APP=$(ls -d ios/App/build/Build/Products/Release-iphoneos/*.app | head -1)
echo "app: $APP"
rm -rf Payload dist
mkdir -p Payload dist
cp -R "$APP" Payload/
zip -qry dist/miei-unsigned-1.1.ipa Payload
ls -lh dist/
unzip -l dist/miei-unsigned-1.1.ipa | head -5
