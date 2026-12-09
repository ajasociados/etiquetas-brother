# Reglas y notas del proyecto EtiquetasBrother

## Flujo de trabajo
- **Proyecto original intocable:** trabajar en `/Users/danilojimenez/.gemini/antigravity/scratch/etiquetas-brother` sin modificar `/Users/danilojimenez/Documents/Claude Code/EtiquetasBrother`.
- **Mac e iOS son las aplicaciones principales:** toda actualización inicia por **Mac e iOS primero**. **Android queda en espera** y solo se compila o modifica cuando Danilo lo indique expresamente.
- **Planificación y revisión:** usar **Conductor / GSD**, **EGM (`plugin:egm`)** y revisión **CodeRabbit** por fase.
- **Antes de compilar:** enviar informe de lo realizado y pedir confirmación (indicando tiempo estimado faltante).
- **Firma iOS:** re-firmar en cada actualización para reiniciar el reloj de 7 días.
- **Android (cuando se indique):** conservar únicamente los **3 `.aab` más recientes** en `dist/` y mantener variantes `directo` / `play` pensando en futura publicación de pago.

## Estándar Apple Liquid Glass (iOS 26/27 y macOS Tahoe)
1. **APIs Nativas:** usar exclusivamente `.glassEffect()`, `GlassEffectContainer`, `.glassEffectID()` para morfismo fluido entre controles y materiales translúcidos adaptativos. Sin hacks ni opacidades planas simuladas.
2. **Jerarquía y Refracción:** aplicar el cristal líquido únicamente en la capa de navegación y controles flotantes (toolbars, sidebars, tab bars flotantes, botones de acción y modales). Mantener el contenido principal limpio.
3. **Acabado Visual:** esquinas continuas (`.continuous`), sombras suaves de elevación y contraste dinámico automático para que texto y SF Symbols sean 100% legibles en Modo Claro, Modo Oscuro y sobre fondos vibrantes.
4. **Física e Interacción:** transiciones, expansiones y cambios de estado con animaciones de resorte naturales (`.spring` o `.bouncy`) y respuestas táctiles/visuales fluidas.
5. **Multiplataforma (iOS + macOS):** navegación inferior flotante en iOS; sidebar translúcida y toolbar integrada en macOS compartiendo la misma lógica de vista.
