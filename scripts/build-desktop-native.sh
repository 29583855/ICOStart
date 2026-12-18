#!/usr/bin/env bash
set -euo pipefail

root="$PWD"
out="$root/build/native"
dist="$out/dist"
mkdir -p "$dist" "$out/units" "$out/bin" "$out/check"
cpu=$(fpc -iTP)
target="$cpu-$(fpc -iTO | tr '[:upper:]' '[:lower:]')"
link_options=()
if [[ $(uname) == Darwin ]]; then
  case "$cpu" in
    aarch64) mac_arch=arm64 ;;
    x86_64) mac_arch=x86_64 ;;
    *) echo "Unsupported macOS CPU: $cpu" >&2; exit 1 ;;
  esac
  export MACOSX_DEPLOYMENT_TARGET=12.0
  clang++ -std=c++14 -fobjc-arc -mmacosx-version-min=12.0 -c platforms/lcl/macicons.mm -o "$out/units/macicons.o"
  laz="$RUNNER_TEMP/lazarus"
  widget=cocoa
  link_options+=(-WM12.0 -k-ld_classic "-k$out/units/macicons.o" -k-lc++)
else
  [[ $cpu == x86_64 ]]
  laz=$(find /usr/lib/lazarus -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
  widget=gtk2
fi
fpc -O2 -Xs ${link_options[@]+"${link_options[@]}"} -dLCL -d"LCL$widget" -Fu"$laz/lcl/units/$target/$widget" \
  -Fu"$laz/lcl/units/$target" -Fu"$laz/components/lazutils/lib/$target" \
  -Fu"$laz/packager/units/$target" -Fu"$laz/components/freetype/lib/$target" -Fu"$root/platforms/lcl" \
  -FU"$out/units" -FE"$out/bin" platforms/lcl/ICOStart.lpr
CGO_ENABLED=0 go build -trimpath -ldflags='-s -w' -o "$out/bin/icostart-backup" platforms/lcl/backup.go

if [[ $widget == cocoa ]]; then
  app="$out/ICOStart.app"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/AppIcon.iconset"
  cp "$out/bin/"* "$app/Contents/MacOS/"
  cp platforms/lcl/Info.plist "$app/Contents/Info.plist"
  cp -R resources/Themes "$app/Contents/Resources/"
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
  archive="$dist/ICOStart-macOS-$mac_arch.zip"
  ditto -c -k --keepParent "$app" "$archive"
  ditto -x -k "$archive" "$out/check"
  app="$out/check/ICOStart.app"
  codesign --verify --deep --strict "$app"
  exe="$app/Contents/MacOS/ICOStart"
  # 2026-12-06：从最终 ZIP 核对两个可执行文件的架构和最低系统版本。
  [[ $(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' "$app/Contents/Info.plist") == "$MACOSX_DEPLOYMENT_TARGET" ]]
  for binary in "$exe" "$(dirname "$exe")/icostart-backup"; do
    lipo "$binary" -verify_arch "$mac_arch"
    otool -l "$binary" | awk '
      $1 == "cmd" { command = $2 }
      (command == "LC_BUILD_VERSION" && $1 == "minos") ||
      (command == "LC_VERSION_MIN_MACOSX" && $1 == "version") {
        print "Minimum macOS:", $2
        found++
        split($2, v, ".")
        if (v[1]+0 > 12 || (v[1]+0 == 12 && (v[2]+0 > 0 || v[3]+0 > 0))) bad=1
      }
      END { if (found != 1 || bad) exit 1 }'
  done
  otool -L "$exe" | tee "$out/dependencies.log"
  if tail -n +2 "$out/dependencies.log" | grep -E '/opt/homebrew|/usr/local/|/Users/runner'; then exit 1; fi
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
  swift -e 'import Cocoa; for _ in 0..<30 { if NSRunningApplication.runningApplications(withBundleIdentifier: "io.github.icostart.launcher").contains(where: { $0.isFinishedLaunching && !$0.isHidden }) { exit(0) }; Thread.sleep(forTimeInterval: 1) }; exit(1)'
  pkill -x ICOStart
  ICOSTART_PREVIEW="$out/panel.png" ICOSTART_GUI_TEST=1 "$exe" | tee "$out/window.log"
  test -s "$out/panel.png"
fi
grep -F 'PASS: native form visible' "$out/window.log"
cd "$dist"
shasum -a 256 ICOStart-* > SHA256SUMS.txt
