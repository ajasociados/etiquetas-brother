# EtiquetasBrother — plan de cambios

- **App:** Etiquetas (iPhone, SwiftUI nativa). **Versión actual:** ninguna. **Versión nueva:** 1.0
- **Objetivo:** imprimir en la Brother QL-570 conectada a la AirPort, directo desde el iPhone (TCP anunciado por Bonjour `_pdl-datastream._tcp`), sin la Mac.
- **Formatos:** los nativos de Brother para la QL-570 (tabla de P-touch Editor), con los más usados primero.
- **Android:** en espera, solo cuando Danilo lo indique. El formato de impresión está en `Nucleo/` para copiarlo a Kotlin.

| Paso | Archivos | Estado |
|---|---|---|
| 1. Formatos y generador del trabajo | Nucleo/ | hecho |
| 2. Prueba byte a byte contra 7 trabajos de la librería de Brother | pruebas/ | hecho |
| 3. Conexión, estado y envío | iOS/App/Impresora.swift | hecho |
| 4. Pantallas: editor, vista previa, guardadas | iOS/App/ | hecho |
| 5. Proyecto Xcode y script | iOS/, ios.sh | hecho |
| 6. Revisar en simulador | — | hecho |
| 7. Instalar en el iPhone y etiqueta real | — | BLOQUEADO: el perfil gratuito de Apple admite 3 apps y ya están Resguardo (vigentedoc), AJ Legal y Facturación RD 2 |

Fuera de la 1.0: QR, logos, fotos, imprimir desde otras apps, abrir diseños de P-touch.

- **Comprobado:** 7 trabajos idénticos byte a byte a los de Brother (`./pruebas/probar.sh`); 432 combinaciones de formato/texto sin recortes; 8 casos de envío contra impresora simulada; en el simulador encuentra la QL-570 real y detecta el rollo de 12 mm.
- **Sin probar:** iPhone físico, papel, corte, y los formatos que no son de 12 mm.
- **Para continuar:** liberar un puesto en el iPhone o usar cuenta de pago de Apple, y correr `./ios.sh device`. No desinstalar ninguna app sin permiso: se borran sus datos locales.

# Versión actual: 1.0 → nueva: 1.1 (2026-11-30)
| Paso | Archivos | Estado |
|---|---|---|
| 8. Tema común (9 colores, fondo vivo, vidrio, claro/oscuro) | iOS/App/Tema.swift, EtiquetasApp.swift | hecho |
| 9. Imprimir sin guardar: botón fijo abajo; guardar queda opcional | EtiquetasApp.swift | hecho |
| 10. Misma impresión dentro de AJ Legal iPhone 2.10 | copiar-a-ajlegal.sh | hecho |

- 1.1 (2) instalada en el iPhone el 2026-11-30 (Resguardo ya no estaba en el teléfono y dejó un puesto). El usuario confirma que la etiqueta salió perfectamente desde el iPhone. AJ Legal 2.10 ya imprime expedientes sin ella.

# Android — versión actual: ninguna → nueva: 1.0 (2026-11-30, pedida por Danilo)
Kotlin + Compose, paquete `rd.ajasociados.etiquetas`. Mismo formato de impresión, tema y funciones que el iPhone 1.1.
| Paso | Archivos | Estado |
|---|---|---|
| A1. Motor en Kotlin + prueba byte a byte con pruebas/referencia | Android/app/src/main/java/…/Nucleo.kt, src/test | hecho |
| A2. Búsqueda Bonjour (NsdManager) y envío | Impresora.kt | hecho |
| A3. Dibujo y pantallas | Dibujo.kt, MainActivity.kt, Tema.kt | hecho |
| A4. android.sh con clave de firma propia | android.sh | hecho |
| A5. Probar (emulador) e instalar en teléfono | — | hecho 2026-11-30: el usuario confirma que la etiqueta salió desde el Android (el emulador se cae en esta Mac) |

- **Comprobado:** `./android.sh` corre 3 pruebas (7 trabajos idénticos a Brother, estado, 8 casos de envío); 432 combinaciones de dibujo y recorrido de pantallas con Robolectric en copia temporal (no quedó en el proyecto); el código Kotlin consultó 3 veces la QL-570 real (12 mm, sin errores).
- **Sin probar:** rollos distintos de 12 mm.
- **Clave de firma:** `~/Library/Application Support/Etiquetas-android/etiquetas.jks` + `Android/keystore.properties`. Respaldarlas: sin ellas no se puede actualizar la app instalada.

# Android — versión actual: 1.0 → nueva: 1.1 (versionCode 2, 2026-11-30)
Objetivo: aceptar texto compartido (`ACTION_SEND`, `text/plain`) desde AJ Legal o cualquier otra app, abrir el editor sin guardar ni imprimir solo, autodetectar el rollo puesto si aún no se conoce y cerrar la app al pulsar «Volver».

| Paso | Archivos | Estado |
|---|---|---|
| A6. Subir versión a 1.1 (versionCode 2) y agregar `singleTop` + `intent-filter` `ACTION_SEND` (`text/plain`) | Android/app/build.gradle.kts, Android/app/src/main/AndroidManifest.xml | hecho |
| A7. Recibir `ACTION_SEND` en `onCreate` (solo si `savedInstanceState == null`) y `onNewIntent` (recorte y tope de 500 caracteres) | Android/app/src/main/java/…/MainActivity.kt, Modelo.kt | hecho |
| A8. Autodetectar rollo al aparecer la impresora si se abrió por Compartir (sin pisar texto ni formato elegido) y cerrar con «Volver» | Android/app/src/main/java/…/MainActivity.kt, Modelo.kt | hecho |
| A9. Pruebas unitarias y compilación con `./android.sh` (`dist/Etiquetas.apk`) | Android/app/src/test/java/…/Pruebas.kt, dist/Etiquetas.apk | hecho |
| A10. Probar en teléfono físico (cerrada, abierta, giro, ñ/acentos, desde otra app) | — | pendiente: no había teléfono conectado al compilar |

- **Comprobado:** `./android.sh` pasó todas las pruebas unitarias (las 3 anteriores + `compartirYAplicarRollo`: `null`/vacío/espacios, recorte, límite de 500 caracteres, `ñ` y acentos, y aplicación de rollo sin pisar texto ni formato manual) y generó `dist/Etiquetas.apk` firmado con la clave existente; verificado con `aapt2` (`versionCode=2`, `versionName=1.1`, `launchMode=singleTop`, `ACTION_SEND` `text/plain`).
- **Sin probar:** instalación y pruebas en teléfono físico (app cerrada, app abierta, giro del teléfono con texto puesto, `ñ`/acentos en pantalla, texto compartido desde otra app, autodetección con la QL-570 real y prueba en papel de 12 mm). No había teléfono conectado por ADB y no se imprimió nada.
