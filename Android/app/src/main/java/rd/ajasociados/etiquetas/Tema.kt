package rd.ajasociados.etiquetas

// El mismo tema de AJ Legal (copiado de AJLegal/Android/…/Ui.kt).

import androidx.compose.foundation.*
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.*
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.*
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.*
import androidx.compose.ui.unit.*

/// Los mismos 9 estilos de color de iOS y macOS (Facturación RD 2 / iOS 27).
enum class EstiloAJ(
    val codigo: String,
    val nombre: String,
    val acentoClaroHex: Long,
    val acentoOscuroHex: Long,
    val fondoHex: List<Long>,
    val baseClaroHex: Long = 0xFFFFFFFF,
    val baseOscuroHex: Long = 0xFF081326,
    val fuerzaClaro: Float = 0.34f,
    val fuerzaOscuro: Float = 0.50f
) {
    AZUL("azul", "Azul y blanco", 0xFF1552B5, 0xFF64A4FF, listOf(0xFF1A52B8, 0xFF7EAAEE, 0xFF1470C8), 0xFFFFFFFF, 0xFF081326, 0.34f, 0.50f),
    AURORA("aurora", "Aurora", 0xFF6A4DF0, 0xFFB09CFF, listOf(0xFF6A5CFF, 0xFF00C2FF, 0xFFFF6FD8), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    CARIBE("caribe", "Caribe", 0xFF00A38C, 0xFF4FE3C8, listOf(0xFF00D1B2, 0xFF2F9BFF, 0xFF8BE38F), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    ATARDECER("atardecer", "Atardecer", 0xFFEE5A24, 0xFFFFA06E, listOf(0xFFFF7A45, 0xFFFF3D7F, 0xFFFFC23D), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    FLAMENCO("flamenco", "Flamenco", 0xFFE0337A, 0xFFFF8DBE, listOf(0xFFFF4D9D, 0xFF9B5CFF, 0xFFFF9A5C), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    GRAFITO("grafito", "Grafito", 0xFF3A4356, 0xFFC8D0DE, listOf(0xFF6B778C, 0xFFC3CAD6, 0xFF3E4759), 0xFFF6F4FF, 0xFF0B0D1A, 0.30f, 0.45f),
    NEON("neon", "Neón", 0xFF7C4DFF, 0xFF00E5FF, listOf(0xFF7C4DFF, 0xFF00E5FF, 0xFFFF2BD6), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    TROPICAL("tropical", "Tropical", 0xFF00A86B, 0xFF5CF2A6, listOf(0xFF00C853, 0xFFFFD600, 0xFFFF6D00), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f),
    OCEANO("oceano", "Océano", 0xFF0069D9, 0xFF6EC8FF, listOf(0xFF0091EA, 0xFF00BFA5, 0xFF304FFE), 0xFFF6F4FF, 0xFF0B0D1A, 0.42f, 0.55f);

    val acentoClaro get() = Color(acentoClaroHex)
    val acentoOscuro get() = Color(acentoOscuroHex)
    fun base(oscuro: Boolean) = Color(if (oscuro) baseOscuroHex else baseClaroHex)
    fun fuerza(oscuro: Boolean) = if (oscuro) fuerzaOscuro else fuerzaClaro
    val coloresFondo get() = fondoHex.map { Color(it) }

    companion object {
        fun desdeCodigo(c: String): EstiloAJ = entries.firstOrNull { it.codigo.equals(c, ignoreCase = true) } ?: AZUL
    }
}

var temaEstilo by mutableStateOf(EstiloAJ.AZUL)
var temaModo by mutableStateOf("sistema")

/// Determina si la interfaz está en modo oscuro respetando el ajuste de usuario.
@Composable
fun esOscuro(): Boolean {
    val sistema = androidx.compose.foundation.isSystemInDarkTheme()
    return when (temaModo) {
        "claro" -> false
        "oscuro" -> true
        else -> sistema
    }
}

/// Color acento vivo del tema actual (igual que Palette.accent en iOS).
val Azul: Color @Composable get() = if (esOscuro()) temaEstilo.acentoOscuro else temaEstilo.acentoClaro

/// Borde especular fino estilo Liquid Glass (brillo superior más intenso que se difumina hacia abajo).
fun bordeEspecular(oscuro: Boolean): Brush = Brush.verticalGradient(
    colors = if (oscuro) listOf(
        Color.White.copy(alpha = 0.34f),
        Color.White.copy(alpha = 0.14f),
        Color.White.copy(alpha = 0.06f)
    ) else listOf(
        Color.White.copy(alpha = 0.95f),
        Color.White.copy(alpha = 0.55f),
        Color.White.copy(alpha = 0.28f)
    )
)

@Composable
fun FondoVivo(modifier: Modifier = Modifier) {
    val oscuroSi = esOscuro()
    val estilo = temaEstilo
    val base = estilo.base(oscuroSi)
    val colores = estilo.coloresFondo
    val a = estilo.fuerza(oscuroSi)

    Box(
        modifier
            .fillMaxSize()
            .background(base)
            .drawWithCache {
                val w = size.width
                val h = size.height
                val gradFondo = Brush.linearGradient(
                    colors = listOf(
                        colores[0].copy(alpha = a * 0.42f),
                        colores[1].copy(alpha = a * 0.24f),
                        colores[2].copy(alpha = a * 0.30f),
                        base
                    ),
                    start = Offset(0f, 0f),
                    end = Offset(w, h)
                )
                val c1 = Offset(w * 0.14f, h * 0.10f)
                val r1 = w * 0.85f
                val b1 = Brush.radialGradient(listOf(colores[0].copy(alpha = a * 0.72f), Color.Transparent), center = c1, radius = r1)
                val c2 = Offset(w * 0.90f, h * 0.38f)
                val r2 = w * 0.78f
                val b2 = Brush.radialGradient(listOf(colores[1].copy(alpha = a * 0.58f), Color.Transparent), center = c2, radius = r2)
                val c3 = Offset(w * 0.22f, h * 0.86f)
                val r3 = w * 0.80f
                val b3 = Brush.radialGradient(listOf(colores[2].copy(alpha = a * 0.52f), Color.Transparent), center = c3, radius = r3)
                onDrawBehind {
                    drawRect(brush = gradFondo)
                    drawCircle(brush = b1, radius = r1, center = c1)
                    drawCircle(brush = b2, radius = r2, center = c2)
                    drawCircle(brush = b3, radius = r3, center = c3)
                }
            }
    )
}

private val TipografiaAJ = Typography(
    headlineLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Bold, fontSize = 30.sp, lineHeight = 36.sp, letterSpacing = (-0.6).sp),
    headlineMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Bold, fontSize = 24.sp, lineHeight = 30.sp, letterSpacing = (-0.4).sp),
    titleLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 20.sp, lineHeight = 26.sp, letterSpacing = (-0.25).sp),
    titleMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 16.sp, lineHeight = 22.sp, letterSpacing = (-0.1).sp),
    titleSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 13.sp, lineHeight = 18.sp, letterSpacing = 0.2.sp),
    bodyLarge = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 15.5.sp, lineHeight = 21.sp),
    bodyMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 14.sp, lineHeight = 19.sp),
    bodySmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Normal, fontSize = 12.5.sp, lineHeight = 17.sp),
    labelMedium = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.SemiBold, fontSize = 12.sp, lineHeight = 16.sp),
    labelSmall = TextStyle(fontFamily = FontFamily.SansSerif, fontWeight = FontWeight.Medium, fontSize = 11.sp, lineHeight = 14.sp)
)

@Composable
fun TemaAJ(oscuroSi: Boolean, contenido: @Composable () -> Unit) {
    val estilo = temaEstilo
    val acento = if (oscuroSi) estilo.acentoOscuro else estilo.acentoClaro
    val esquema = if (oscuroSi) {
        darkColorScheme(
            primary = acento,
            onPrimary = Color(0xFF07193D),
            primaryContainer = acento.copy(alpha = 0.24f),
            onPrimaryContainer = Color(0xFFDCE8FA),
            secondary = Color(0xFF9EB4D6),
            secondaryContainer = acento.copy(alpha = 0.24f),
            onSecondaryContainer = acento,
            onSurface = Color(0xFFF3F6FC),
            onSurfaceVariant = Color(0xFFA9B8D0),
            background = Color.Transparent,
            surface = Color.Transparent,
            surfaceContainerLow = Color(0xB8101C32),
            surfaceContainer = Color(0xCC13213A),
            surfaceContainerHigh = Color(0xD91A2B48),
        )
    } else {
        lightColorScheme(
            primary = acento,
            onPrimary = Color.White,
            primaryContainer = acento.copy(alpha = 0.14f),
            onPrimaryContainer = Color(0xFF092458),
            secondary = Color(0xFF425475),
            secondaryContainer = acento.copy(alpha = 0.14f),
            onSecondaryContainer = acento,
            onSurface = Color(0xFF0F172A),
            onSurfaceVariant = Color(0xFF52627C),
            background = Color.Transparent,
            surface = Color.Transparent,
            surfaceContainerLow = Color(0xC2FFFFFF),
            surfaceContainer = Color(0xD9FFFFFF),
            surfaceContainerHigh = Color(0xE6F2F6FD),
        )
    }
    MaterialTheme(colorScheme = esquema, typography = TipografiaAJ, content = contenido)
}

/// Tarjeta de cristal líquido (Liquid Glass) con brillo especular superior y sombra difusa.
@Composable
fun Tarjeta(modifier: Modifier = Modifier, radio: Int = 24, contenido: @Composable ColumnScope.() -> Unit) {
    val oscuroSi = esOscuro()
    val forma = RoundedCornerShape(radio.dp)
    val rellenoVidrio = if (oscuroSi) {
        Brush.verticalGradient(
            colors = listOf(Color(0xCC192946), Color(0xBA101B30))
        )
    } else {
        Brush.verticalGradient(
            colors = listOf(Color(0xE8FFFFFF), Color(0xC7F8FBFF))
        )
    }
    Box(
        modifier = modifier
            .fillMaxWidth()
            .shadow(
                elevation = if (oscuroSi) 10.dp else 8.dp,
                shape = forma,
                ambientColor = if (oscuroSi) Color.Black.copy(alpha = 0.45f) else Azul.copy(alpha = 0.14f),
                spotColor = if (oscuroSi) Color.Black.copy(alpha = 0.45f) else Azul.copy(alpha = 0.12f)
            )
            .clip(forma)
            .background(rellenoVidrio)
            .border(BorderStroke(1.dp, bordeEspecular(oscuroSi)), forma)
    ) {
        Column(Modifier.padding(vertical = 4.dp), content = contenido)
    }
}

