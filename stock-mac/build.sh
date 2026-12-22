# builds a universal Mac app:  build.sh <out folder> [test]
set -e; O="$(cd "$1" && pwd)"; cd "$(dirname "$0")"; APP="$O/Stock Register.app"; rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
D=(); ID=in.stateexpress.stockregister; [ "$2" = test ] && D=(-D SELFTEST) && ID=$ID.test
for A in arm64 x86_64; do swiftc -O -whole-module-optimization -swift-version 5 "${D[@]}" -target $A-apple-macos11.0 main.swift -o "$O/sr-$A" -framework Cocoa -framework WebKit -framework Security; done
lipo -create "$O/sr-arm64" "$O/sr-x86_64" -output "$APP/Contents/MacOS/Stock Register"; rm "$O"/sr-*; strip -x "$APP/Contents/MacOS/Stock Register"
P=index.html; [ "$2" = test ] && P=test/index.test.html; cp "$P" "$APP/Contents/Resources/index.html"; I="$O/icon.iconset"; mkdir -p "$I"
for s in 16 32 128 256 512; do sips -z $s $s icon.png --out "$I/icon_${s}x$s.png" >/dev/null; sips -z $((s*2)) $((s*2)) icon.png --out "$I/icon_${s}x$s@2x.png" >/dev/null; done
iconutil -c icns "$I" -o "$APP/Contents/Resources/icon.icns"; rm -r "$I"
cat > "$APP/Contents/Info.plist" <<P
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict><key>CFBundleName</key><string>Stock Register</string><key>CFBundleDisplayName</key><string>Stock Register</string><key>CFBundleIdentifier</key><string>$ID</string><key>CFBundleExecutable</key><string>Stock Register</string><key>CFBundleIconFile</key><string>icon</string><key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>1.0</string><key>CFBundleVersion</key><string>${GITHUB_RUN_NUMBER:-1}</string><key>LSMinimumSystemVersion</key><string>11.0</string><key>LSApplicationCategoryType</key><string>public.app-category.business</string><key>NSHighResolutionCapable</key><true/><key>NSHumanReadableCopyright</key><string>State Express Industries</string></dict></plist>
P
plutil -lint "$APP/Contents/Info.plist"; codesign --force --sign - "$APP"; codesign --verify --strict "$APP"
