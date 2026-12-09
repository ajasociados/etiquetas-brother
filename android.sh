#!/bin/zsh
# Etiquetas para Android.
#   ./android.sh            → pruebas, APK directo en dist/Etiquetas.apk y en el teléfono conectado
#   ./android.sh play       → pruebas, AAB para Google Play en dist/ (conserva solo los 3 .aab más recientes)
#   ./android.sh emulador   → versión de prueba en el emulador
set -e
cd "${0:A:h}/Android"
export JAVA_HOME=~/Library/Android/jdk/Contents/Home ANDROID_HOME=~/Library/Android/sdk
ADB=$ANDROID_HOME/platform-tools/adb
SALIDA=$HOME/Library/Developer/Etiquetas-Android/app/outputs
# Clave de firma propia, fuera del proyecto (se crea una vez). Sin ella no se puede actualizar la app instalada.
CLAVES="$HOME/Library/Application Support/Etiquetas-android"
if [[ ! -f keystore.properties ]]; then
  [[ -f "$CLAVES/etiquetas.jks" ]] && { echo "Falta keystore.properties pero existe la clave en $CLAVES: no se crea otra."; exit 1; }
  mkdir -p "$CLAVES"; chmod 700 "$CLAVES"
  CLAVE=$(openssl rand -hex 16)
  $JAVA_HOME/bin/keytool -genkeypair -keystore "$CLAVES/etiquetas.jks" -alias etiquetas -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$CLAVE" -keypass "$CLAVE" -dname "CN=Etiquetas, O=AJ & Asociados, C=DO" >/dev/null 2>&1
  (umask 077; printf 'storeFile=%s\nstorePassword=%s\nkeyAlias=etiquetas\nkeyPassword=%s\n' "$CLAVES/etiquetas.jks" "$CLAVE" "$CLAVE" > keystore.properties)
fi
./gradlew -q testDirectoDebugUnitTest
if [[ "${1:-}" == "emulador" ]]; then
  ./gradlew -q assembleDirectoDebug
  $ADB -e install -r "$SALIDA/apk/directo/debug/app-directo-debug.apk"
  $ADB -e shell am start -n rd.ajasociados.etiquetas/.MainActivity
elif [[ "${1:-}" == "play" ]]; then
  ./gradlew -q bundlePlayRelease
  mkdir -p ../dist
  VER=$(grep -E 'versionName\s*=' app/build.gradle.kts | sed -E 's/.*"([^"]+)".*/\1/' | head -1)
  CODE=$(grep -E 'versionCode\s*=' app/build.gradle.kts | sed -E 's/[^0-9]*([0-9]+).*/\1/' | head -1)
  DEST="../dist/Etiquetas_v${VER}_${CODE}_$(date +%y%m%d%H%M).aab"
  cp "$SALIDA/bundle/playRelease/app-play-release.aab" "$DEST"
  echo "AAB: ${DEST#../}"
  # Conservar únicamente los 3 .aab más recientes en dist/
  ls -t ../dist/*.aab 2>/dev/null | tail -n +4 | xargs -r rm -f
else
  ./gradlew -q assembleDirectoRelease
  mkdir -p ../dist && cp "$SALIDA/apk/directo/release/app-directo-release.apk" ../dist/Etiquetas.apk
  echo "APK: dist/Etiquetas.apk"
  TID=$($ADB devices -l | awk '/ device / && $1 !~ /^emulator-/ {for(i=1;i<=NF;i++) if($i ~ /^transport_id:/) {sub("transport_id:","",$i); print $i; exit}}')
  if [[ -n "$TID" ]]; then
    $ADB -t "$TID" install -r ../dist/Etiquetas.apk && $ADB -t "$TID" shell am start -n rd.ajasociados.etiquetas/.MainActivity >/dev/null && echo "Instalada y abierta en el teléfono."
  else
    echo "No hay teléfono conectado."
  fi
fi
