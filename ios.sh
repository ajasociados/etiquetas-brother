#!/bin/zsh
# Etiquetas: app de iPhone para la Brother QL-570.
#   ./ios.sh sim      compila y la abre en el simulador de iPhone
#   ./ios.sh device   compila y la instala en el iPhone conectado (hace falta tu Apple ID en Xcode › Ajustes › Cuentas)
set -euo pipefail
here=${0:A:h}
proj="$here/iOS/Etiquetas.xcodeproj"
dd="$HOME/Library/Developer/Etiquetas-iOS"
bundle="do.ajasociados.etiquetas.ios"

case "${1:-sim}" in
  sim)
    udid=$(xcrun simctl list devices available -j | python3 -c "
import json,sys
d=json.load(sys.stdin)['devices']
devs=[x for k,v in d.items() if 'iOS' in k for x in v if x['name'].startswith('iPhone')]
boot=[x for x in devs if x['state']=='Booted']
print((boot or devs)[0]['udid'] if devs else '')")
    [[ -n "$udid" ]] || { echo "No hay simuladores de iPhone. Descarga uno: xcodebuild -downloadPlatform iOS"; exit 1; }
    xcrun simctl boot "$udid" 2>/dev/null || true
    xcodebuild -project "$proj" -scheme Etiquetas -configuration Debug -destination "id=$udid" -derivedDataPath "$dd" build 2>&1 | grep -E "error:|BUILD" || true
    xcrun simctl install "$udid" "$dd/Build/Products/Debug-iphonesimulator/Etiquetas.app"
    xcrun simctl launch "$udid" "$bundle"
    ;;
  device)
    team=$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject 2>/dev/null | sed -n 's/.*OU *= *\([A-Z0-9]\{10\}\).*/\1/p' | head -1 || true)
    [[ -n "$team" ]] || team=$(defaults read com.apple.dt.Xcode IDEProvisioningTeamByIdentifier 2>/dev/null | sed -n 's/.*teamID = \([A-Z0-9]\{10\}\);.*/\1/p' | head -1 || true)
    [[ -n "$team" ]] || { echo "Entra con tu Apple ID en Xcode › Ajustes › Cuentas y vuelve a intentarlo."; exit 1; }
    # Compila primero (no hace falta el iPhone); luego espera a que el iPhone aparezca y la instala sola.
    xcodebuild -project "$proj" -scheme Etiquetas -configuration Release -destination "generic/platform=iOS" \
      -derivedDataPath "$dd" -allowProvisioningUpdates DEVELOPMENT_TEAM="$team" CODE_SIGN_STYLE=Automatic build > "$dd/ultima-compilacion.log" 2>&1 || true
    grep -E "error:|BUILD" "$dd/ultima-compilacion.log" || true
    app="$dd/Build/Products/Release-iphoneos/Etiquetas.app"
    # Si falla, no se instala la versión vieja que quedó de antes.
    grep -q "BUILD SUCCEEDED" "$dd/ultima-compilacion.log" && [[ -d "$app" ]] || { echo "No se pudo compilar."; exit 1; }
    # «unavailable» también contiene «available»: se mira la columna de estado completa.
    buscar() { xcrun devicectl list devices 2>/dev/null | grep "physical" | grep -vi "unavailable" | grep -E "available|connected" \
      | grep -oE "[0-9A-F]{8}-[0-9A-F]{16}|[0-9A-F]{8}-([0-9A-F]{4}-){3}[0-9A-F]{12}" | head -1 || true; }
    espera=${IOS_ESPERA:-300}; dev=$(buscar)
    [[ -n "$dev" ]] || echo "Esperando el iPhone (hasta $espera s): desbloquéalo y déjalo en la misma Wi-Fi, o conéctalo por cable."
    while [[ -z "$dev" && $espera -gt 0 ]]; do sleep 5; espera=$((espera - 5)); dev=$(buscar); done
    [[ -n "$dev" ]] || { echo "El iPhone no apareció. La app quedó compilada en $app; vuelve a correr ./ios.sh device."; exit 1; }
    xcrun devicectl device install app --device "$dev" "$app"
    xcrun devicectl device process launch --device "$dev" --terminate-existing "$bundle" 2>/dev/null || true
    echo "Instalada y abierta en el iPhone. Si el iPhone dice 'desarrollador no confiable': Ajustes › General › VPN y gestión de dispositivos › confía en tu Apple ID."
    ;;
esac
