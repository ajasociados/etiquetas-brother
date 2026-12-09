#!/bin/zsh
# Etiquetas para macOS (app nativa compartiendo Nucleo e iOS/App).
#   ./mac.sh        compila y empaqueta dist/Etiquetas.app
#   ./mac.sh run    compila, empaqueta y abre la app
set -euo pipefail
here=${0:A:h}
cd "$here/Mac"

swift build -c release
bin=$(swift build -c release --show-bin-path)/Etiquetas
app="$here/dist/Etiquetas.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Etiquetas"
cp Info.plist "$app/Contents/Info.plist"

icon_src="$here/iOS/App/Assets.xcassets/AppIcon.appiconset/icon-1024.png"
if [[ -f "$icon_src" ]]; then
  iconset=$(mktemp -d)/AppIcon.iconset
  mkdir -p "$iconset"
  for sz in 16 32 128 256 512; do
    sips -z $sz $sz "$icon_src" --out "$iconset/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z $sz2 $sz2 "$icon_src" --out "$iconset/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"
  rm -rf "${iconset:h}"
fi

codesign --force --sign - "$app"

echo "App macOS: $app"
if [[ "${1:-}" == "run" ]]; then
  killall Etiquetas 2>/dev/null || true
  open "$app"
fi
