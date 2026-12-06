#!/usr/bin/env bash
set -euo pipefail

root="$PWD"
out="$root/build/native"
dist="$out/dist"
mkdir -p "$dist" "$out/units" "$out/bin" "$out/check"
cpu=$(fpc -iTP)
target="$cpu-$(fpc -iTO | tr '[:upper:]' '[:lower:]')"
if [[ $(uname) == Darwin ]]; then
  [[ $cpu == aarch64 ]]
  laz="$RUNNER_TEMP/lazarus"
  widget=cocoa
else
  [[ $cpu == x86_64 ]]
  laz=$(find /usr/lib/lazarus -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
  widget=gtk2
fi
fpc -O2 -Xs -dLCL -d"LCL$widget" -Fu"$laz/lcl/units/$target/$widget" \
  -Fu"$laz/lcl/units/$target" -Fu"$laz/components/lazutils/lib/$target" \
  -Fu"$laz/packager/units/$target" -Fu"$laz/components/freetype/lib/$target" -Fu"$root/platforms/lcl" \
  -FU"$out/units" -FE"$out/bin" platforms/lcl/ICOStart.lpr
CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o "$out/bin/icostart-backup" platforms/lcl/backup.go

if [[ $widget == cocoa ]]; then
  app="$out/ICOStart.app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/AppIcon.iconset"
  cp "$out/bin/"* "$app/Contents/MacOS/"
  cp platforms/lcl/Info.plist "$app/Contents/Info.plist"
  for n in 16 32 128 256 512; do
    for scale in 1 2; do
      suffix=''; if [[ $scale == 2 ]]; then suffix='@2x'; fi
      sips -z "$((n*scale))" "$((n*scale))" resources/ICOStart-icon-preview.png \
        --out "$app/Contents/Resources/AppIcon.iconset/icon_${n}x${n}${suffix}.png" >/dev/null
    done
  done
  iconutil -c icns "$app/Contents/Resources/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
  mv "$app/Contents/Resources/AppIcon.iconset" "$out/"
  codesign --force --sign - "$app/Contents/MacOS/icostart-backup"
  codesign --force --sign - "$app"
  ditto -c -k --keepParent "$app" "$dist/ICOStart-macOS-arm64.zip"
  ditto -x -k "$dist/ICOStart-macOS-arm64.zip" "$out/check"
  app="$out/check/ICOStart.app"
  codesign --verify --deep --strict "$app"
  exe="$app/Contents/MacOS/ICOStart"
  lipo -verify_arch arm64 "$exe"
  otool -L "$exe" | tee "$out/dependencies.log"
  if grep -E '/opt/homebrew|/usr/local/|/Users/runner' "$out/dependencies.log"; then exit 1; fi
  profile="$HOME/Library/Application Support/ICOStart/profiles/default/profile.json"
else
  pkg="$out/pkg"
  mkdir -p "$pkg/DEBIAN" "$pkg/usr/lib/icostart" "$pkg/usr/share/applications" "$pkg/usr/share/pixmaps"
  cp "$out/bin/"* "$pkg/usr/lib/icostart/"
  cp platforms/lcl/icostart.desktop "$pkg/usr/share/applications/"
  desktop-file-validate "$pkg/usr/share/applications/icostart.desktop"
  cp resources/ICOStart-icon-preview.png "$pkg/usr/share/pixmaps/icostart.png"
  cp platforms/lcl/debian-control "$pkg/DEBIAN/control"
  deb="$dist/ICOStart-ubuntu24.04-amd64.deb"
  dpkg-deb --root-owner-group --build "$pkg" "$deb"
  sudo apt-get install -y "$deb"
  exe=/usr/lib/icostart/ICOStart
  file "$exe" | grep 'ELF 64-bit.*x86-64'
  ldd "$exe" | tee "$out/dependencies.log"
  if grep -F 'not found' "$out/dependencies.log"; then exit 1; fi
  export XDG_CONFIG_HOME="$RUNNER_TEMP/icostart-config"
  profile="$XDG_CONFIG_HOME/ICOStart/profiles/default/profile.json"
fi
mkdir -p "$(dirname "$profile")"
cp fixtures/portable-profile.json "$profile"
helper="$(dirname "$exe")/icostart-backup"
python3 scripts/check-desktop-backup.py "$helper" "$out/check" "$root"
if [[ $widget == gtk2 ]]; then
  xvfb-run -a bash -euc '"$1" & pid=$!; timeout 25 xdotool search --sync --onlyvisible --name "^ICOStart$"; kill "$pid"; wait "$pid" || true' _ "$exe"
  ICOSTART_GUI_TEST=1 timeout 30 xvfb-run -a "$exe" | tee "$out/window.log"
else
  open -n "$app"
  /usr/bin/osascript -e 'repeat 30 times' -e 'tell application "System Events" to set visibleApp to exists (first application process whose bundle identifier is "io.github.icostart.launcher" and visible is true)' -e 'if visibleApp then return' -e 'delay 1' -e 'end repeat' -e 'error "ICOStart did not appear"'
  pkill -x ICOStart
  ICOSTART_GUI_TEST=1 "$exe" | tee "$out/window.log"
fi
grep -F 'PASS: native form visible' "$out/window.log"
cd "$dist"
shasum -a 256 ICOStart-* > SHA256SUMS.txt
