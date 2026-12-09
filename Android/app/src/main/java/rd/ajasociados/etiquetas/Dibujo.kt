package rd.ajasociados.etiquetas

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.DashPathEffect
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Typeface
import android.media.ExifInterface
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.util.Base64
import com.google.zxing.BarcodeFormat
import com.google.zxing.EncodeHintType
import com.google.zxing.qrcode.QRCodeWriter
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.util.UUID
import kotlin.math.ceil
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

enum class Marco(val nombre: String) {
    NINGUNO("Sin marco"),
    SIMPLE("Simple"),
    REDONDEADO("Redondeado"),
    DOBLE("Doble"),
    PUNTEADO("Punteado"),
}

enum class PosicionGrafico { ABAJO, ARRIBA, IZQUIERDA, DERECHA }

data class Etiqueta(
    val id: String = UUID.randomUUID().toString(),
    val texto: String = "",
    val formato: String = "c12",
    val tamano: Int = 0, // puntos de impresión; 0 = el mayor que quepa
    val negrita: Boolean = true,
    val alineacion: Int = 1, // 0 izquierda, 1 centro, 2 derecha
    val vertical: Boolean = false, // texto a lo ancho del rollo
    val marco: Marco = Marco.NINGUNO,
    val simbolo: String = "",
    val imagenBase64: String? = null,
    val incluirQR: Boolean = false,
    val textoQR: String = "",
    val posicionGrafico: PosicionGrafico = PosicionGrafico.ABAJO,
    val escalaGrafico: Float = 1.0f,
    val textoTira2: String = "",
    val imagenBase64Tira2: String? = null,
    val incluirQRTira2: Boolean = false,
    val textoQRTira2: String = "",
    val posicionTira2: PosicionGrafico = PosicionGrafico.ABAJO,
    val escalaTira2: Float = 1.0f,
    val usos: Int = 0,
    val modificada: Long = System.currentTimeMillis(),
) {
    fun formatoEfectivo(): Formato {
        val base = formato(formato)
        if ((base.id == "c12" || base.id == "c12_ambas") && vertical) return formato("c12")
        val hay2 = textoTira2.isNotBlank() || imagenBase64Tira2 != null || (incluirQRTira2 && textoQRTira2.isNotBlank())
        if (base.id == "c12" && !vertical && hay2) return formato("c12_ambas")
        return base
    }

    val esRollo12 get() = (formato == "c12" || formato == "c12_ambas") && !vertical

    val tieneContenido: Boolean
        get() {
            val hayTexto = texto.isNotBlank()
            val hayQR = incluirQR && (hayTexto || textoQR.isNotBlank())
            val hayT2 = esRollo12 && (textoTira2.isNotBlank() || imagenBase64Tira2 != null || (incluirQRTira2 && textoQRTira2.isNotBlank()))
            return hayTexto || imagenBase64 != null || hayQR || simbolo.isNotEmpty() || hayT2
        }

    companion object {
        val SIMBOLOS = listOf(
            "★" to "Estrella", "♥" to "Corazón", "✓" to "Listo", "!" to "Aviso",
            "☎" to "Teléfono", "✉" to "Correo", "⌂" to "Casa", "⚑" to "Bandera",
            "⚖" to "Legal", "✎" to "Editar", "✂" to "Cortar", "☀" to "Sol",
        )

        fun nueva(f: Formato) = Etiqueta(formato = f.id, vertical = f.apaisada)

        fun normalizarImagen(bytes: ByteArray): String? {
            val raw = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
            val orientacion = runCatching {
                ExifInterface(ByteArrayInputStream(bytes)).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
            }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
            val rotado = when (orientacion) {
                ExifInterface.ORIENTATION_ROTATE_90 -> rotar(raw, 90f)
                ExifInterface.ORIENTATION_ROTATE_180 -> rotar(raw, 180f)
                ExifInterface.ORIENTATION_ROTATE_270 -> rotar(raw, 270f)
                else -> raw
            }
            val esc = min(1f, 720f / max(rotado.width, rotado.height))
            val dstW = max(1, (rotado.width * esc).roundToInt())
            val dstH = max(1, (rotado.height * esc).roundToInt())
            val escalado = if (esc < 1f) Bitmap.createScaledBitmap(rotado, dstW, dstH, true) else rotado
            val out = ByteArrayOutputStream()
            escalado.compress(Bitmap.CompressFormat.PNG, 100, out)
            return Base64.encodeToString(out.toByteArray(), Base64.NO_WRAP)
        }

        private fun rotar(b: Bitmap, grados: Float): Bitmap =
            Bitmap.createBitmap(b, 0, 0, b.width, b.height, Matrix().apply { postRotate(grados) }, true)
    }
}

object Dibujo {
    class Resultado(val imagen: Bitmap, val mapa: Mapa?, val altoPuntos: Int, val cabe: Boolean)

    private fun pintura(e: Etiqueta, pt: Float) = TextPaint(TextPaint.ANTI_ALIAS_FLAG).apply {
        textSize = pt
        color = Color.BLACK
        typeface = if (e.negrita) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
    }

    private fun componer(t: String, e: Etiqueta, p: TextPaint, ancho: Int) = StaticLayout.Builder
        .obtain(t, 0, t.length, p, maxOf(1, ancho))
        .setAlignment(when (e.alineacion) { 0 -> Layout.Alignment.ALIGN_NORMAL; 1 -> Layout.Alignment.ALIGN_CENTER; else -> Layout.Alignment.ALIGN_OPPOSITE })
        .setIncludePad(true)
        .setBreakStrategy(Layout.BREAK_STRATEGY_SIMPLE)
        .setHyphenationFrequency(Layout.HYPHENATION_FREQUENCY_NONE)
        .build()

    private fun anchoDe(l: StaticLayout) = ceil((0 until l.lineCount).maxOfOrNull { l.getLineWidth(it) } ?: 0f).toInt()

    /** Cabe sin partir palabras. */
    private fun entra(t: String, e: Etiqueta, pt: Float, w: Int, h: Int): Boolean {
        val p = pintura(e, pt)
        if (t.split(Regex("\\s+")).any { p.measureText(it) > w }) return false
        val l = componer(t, e, p, w)
        return l.height <= h && anchoDe(l) <= w
    }

    private fun generarQR(texto: String): Bitmap? {
        val limpio = texto.trim()
        if (limpio.isEmpty()) return null
        return runCatching {
            val hints = mapOf(EncodeHintType.MARGIN to 1, EncodeHintType.CHARACTER_SET to "UTF-8")
            val m = QRCodeWriter().encode(limpio, BarcodeFormat.QR_CODE, 256, 256, hints)
            val px = IntArray(m.width * m.height) { i -> if (m[i % m.width, i / m.width]) Color.BLACK else Color.WHITE }
            Bitmap.createBitmap(px, m.width, m.height, Bitmap.Config.ARGB_8888)
        }.getOrNull()
    }

    private fun generarSimbolo(s: String): Bitmap? {
        if (s.isEmpty()) return null
        val sz = 160
        val bmp = Bitmap.createBitmap(sz, sz, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.WHITE)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.BLACK
            textSize = 124f
            textAlign = Paint.Align.CENTER
        }
        val fm = p.fontMetrics
        c.drawText(s, sz / 2f, sz / 2f - (fm.ascent + fm.descent) / 2f, p)
        return bmp
    }

    private fun decodificar(b64: String?): Bitmap? {
        if (b64.isNullOrEmpty()) return null
        return runCatching {
            val bytes = Base64.decode(b64, Base64.DEFAULT)
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        }.getOrNull()
    }

    fun generar(e: Etiqueta, incluirMapa: Boolean = true): Resultado {
        val f = e.formatoEfectivo()
        if (f.id == "c12_ambas" && !e.vertical) return generarAmbasTiras(e, f, incluirMapa)
        val borde = if (e.marco == Marco.NINGUNO) 6 else 14
        val sep = 8
        val libre = f.tipo == Tipo.CONTINUO

        var w: Int; var h: Int; var cw: Int; val ch: Int
        if (f.tipo == Tipo.REDONDA) {
            w = f.ancho; h = f.largo
            cw = (w * 0.7).toInt(); ch = (h * 0.7).toInt()
        } else {
            val largo = if (libre) LARGO_MAXIMO else f.largo
            w = if (e.vertical) f.ancho else largo
            h = if (e.vertical) largo else f.ancho
            cw = w - borde * 2; ch = h - borde * 2
        }

        val graficos = mutableListOf<Pair<Bitmap, Boolean>>()
        generarSimbolo(e.simbolo)?.let { graficos += it to false }
        decodificar(e.imagenBase64)?.let { graficos += it to false }
        if (e.incluirQR) {
            val contenido = e.textoQR.trim().ifEmpty { e.texto.trim() }
            generarQR(contenido)?.let { graficos += it to true }
        }

        val hayTexto = e.texto.isNotBlank()
        val escala = e.escalaGrafico.coerceIn(0.35f, 1.0f)
        val apiladoVertical = e.posicionGrafico == PosicionGrafico.ARRIBA || e.posicionGrafico == PosicionGrafico.ABAJO
        var ladoUsado = 0
        var cajaTextoW = cw
        var cajaTextoH = ch
        val rectsGraficos = mutableListOf<RectF>()

        if (graficos.isNotEmpty()) {
            val nG = graficos.size
            if (!hayTexto) {
                val ladoMax = if (apiladoVertical) min((cw - sep * (nG - 1)) / nG, ch) else min(ch, (cw - sep * (nG - 1)) / nG)
                ladoUsado = max(24, (ladoMax * escala).roundToInt())
                if (libre) {
                    if (e.vertical) h = (ladoUsado + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                    else w = (ladoUsado * nG + sep * (nG - 1) + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                }
                val totalAncho = ladoUsado * nG + sep * (nG - 1)
                for (i in graficos.indices) {
                    val x = (w - totalAncho) / 2f + i * (ladoUsado + sep)
                    val y = (h - ladoUsado) / 2f
                    rectsGraficos += RectF(x, y, x + ladoUsado, y + ladoUsado)
                }
            } else if (apiladoVertical) {
                val ladoMax = min((cw - sep * (nG - 1)) / nG, (ch * 0.52f).toInt())
                ladoUsado = max(24, (ladoMax * escala).roundToInt())
                cajaTextoH = max(20, ch - ladoUsado - sep)
            } else {
                val ladoMax = min(((cw * 0.52f).toInt() - sep * (nG - 1)) / nG, ch)
                ladoUsado = max(24, (ladoMax * escala).roundToInt())
                val anchoG = ladoUsado * nG + sep * (nG - 1)
                cajaTextoW = max(20, cw - anchoG - sep)
            }
        }

        var pt = e.tamano.toFloat()
        if (e.tamano == 0) {
            if (hayTexto) {
                var bajo = 8f
                var alto = if (libre && e.vertical) 160f else 900f
                while (alto - bajo > 1) { val m = (bajo + alto) / 2; if (entra(e.texto, e, m, cajaTextoW, cajaTextoH)) bajo = m else alto = m }
                pt = floor(bajo)
            } else {
                pt = 24f
            }
        }

        val cabe = !hayTexto || entra(e.texto, e, pt, cajaTextoW, cajaTextoH)
        val p = pintura(e, pt)
        var l = if (hayTexto) componer(e.texto, e, p, cajaTextoW) else null

        if (libre && hayTexto && l != null) {
            val nG = graficos.size
            val anchoG = if (nG == 0) 0 else ladoUsado * nG + sep * (nG - 1)
            if (e.vertical) {
                val extraH = if (nG > 0 && apiladoVertical) ladoUsado + sep else 0
                h = (l.height + extraH + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                if (nG > 0 && !apiladoVertical) {
                    cajaTextoW = max(20, w - borde * 2 - anchoG - sep)
                    l = componer(e.texto, e, p, cajaTextoW)
                }
            } else if (nG == 0) {
                w = (anchoDe(l) + 2 + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                cajaTextoW = w - borde * 2
                l = componer(e.texto, e, p, cajaTextoW)
            } else if (apiladoVertical) {
                w = (max(anchoG, anchoDe(l) + 2) + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                cajaTextoW = w - borde * 2
                l = componer(e.texto, e, p, cajaTextoW)
            } else {
                w = (anchoG + sep + anchoDe(l) + 2 + borde * 2).coerceIn(LARGO_MINIMO, LARGO_MAXIMO)
                cajaTextoW = max(20, w - borde * 2 - anchoG - sep)
                l = componer(e.texto, e, p, cajaTextoW)
            }
        }

        var textoX = 0f
        var textoY = 0f
        if (hayTexto && l != null) {
            if (graficos.isEmpty()) {
                textoX = (w - cajaTextoW) / 2f
                textoY = (h - l.height) / 2f
            } else {
                val nG = graficos.size
                val anchoG = ladoUsado * nG + sep * (nG - 1)
                val xMargin = (w - cw) / 2f
                val yTop = if (libre && !e.vertical) borde.toFloat() else (h - ch) / 2f
                val yBottom = h - yTop
                when (e.posicionGrafico) {
                    PosicionGrafico.ARRIBA -> {
                        val totalH = ladoUsado + sep + l.height
                        val inicioY = yTop + max(0f, (yBottom - yTop - totalH) / 2f)
                        for (i in graficos.indices) {
                            val x = (w - anchoG) / 2f + i * (ladoUsado + sep)
                            rectsGraficos += RectF(x, inicioY, x + ladoUsado, inicioY + ladoUsado)
                        }
                        textoX = (w - cajaTextoW) / 2f
                        textoY = inicioY + ladoUsado + sep
                    }
                    PosicionGrafico.ABAJO -> {
                        val totalH = l.height + sep + ladoUsado
                        val inicioY = yTop + max(0f, (yBottom - yTop - totalH) / 2f)
                        textoX = (w - cajaTextoW) / 2f
                        textoY = inicioY
                        for (i in graficos.indices) {
                            val x = (w - anchoG) / 2f + i * (ladoUsado + sep)
                            rectsGraficos += RectF(x, inicioY + l.height + sep, x + ladoUsado, inicioY + l.height + sep + ladoUsado)
                        }
                    }
                    PosicionGrafico.IZQUIERDA -> {
                        val yG = (h - ladoUsado) / 2f
                        val xIni = if (libre && !e.vertical) borde.toFloat() else xMargin
                        for (i in graficos.indices) {
                            val x = xIni + i * (ladoUsado + sep)
                            rectsGraficos += RectF(x, yG, x + ladoUsado, yG + ladoUsado)
                        }
                        textoX = xIni + anchoG + sep
                        textoY = (h - l.height) / 2f
                    }
                    PosicionGrafico.DERECHA -> {
                        val yG = (h - ladoUsado) / 2f
                        val xIni = if (libre && !e.vertical) borde.toFloat() else xMargin
                        textoX = xIni
                        textoY = (h - l.height) / 2f
                        val xG = xIni + cajaTextoW + sep
                        for (i in graficos.indices) {
                            val x = xG + i * (ladoUsado + sep)
                            rectsGraficos += RectF(x, yG, x + ladoUsado, yG + ladoUsado)
                        }
                    }
                }
            }
        }

        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        Canvas(bmp).apply {
            drawColor(Color.WHITE)
            if (f.tipo != Tipo.REDONDA) dibujarMarco(e.marco, w, h, this)
            graficos.forEachIndexed { idx, (gb, nitido) ->
                if (idx < rectsGraficos.size) {
                    val dst = if (nitido) rectsGraficos[idx] else ajustarAspecto(gb.width, gb.height, rectsGraficos[idx])
                    val pImg = Paint().apply { isFilterBitmap = !nitido; isAntiAlias = !nitido }
                    drawBitmap(gb, Rect(0, 0, gb.width, gb.height), dst, pImg)
                }
            }
            if (hayTexto && l != null) {
                save()
                translate(textoX, textoY)
                l.draw(this)
                restore()
            }
        }
        val girar = f.tipo != Tipo.REDONDA && !e.vertical
        val altoPuntos = if (girar) w else h
        val mapa = if (incluirMapa) {
            val px = IntArray(w * h)
            bmp.getPixels(px, 0, w, 0, 0, w, h)
            val m = Mapa(w, h, BooleanArray(w * h) { Color.green(px[it]) < 128 })
            if (girar) m.girado() else m
        } else null
        return Resultado(bmp, mapa, altoPuntos, cabe)
    }

    private fun generarAmbasTiras(e: Etiqueta, f: Formato, incluirMapa: Boolean): Resultado {
        val e1 = e.copy(formato = "c12", textoTira2 = "", imagenBase64Tira2 = null, incluirQRTira2 = false, textoQRTira2 = "")
        val r1 = generar(e1, incluirMapa = false)

        val hayC2 = e.textoTira2.isNotBlank() || e.imagenBase64Tira2 != null || (e.incluirQRTira2 && e.textoQRTira2.isNotBlank())
        val e2 = e.copy(
            formato = "c12_2", texto = e.textoTira2, simbolo = "",
            imagenBase64 = e.imagenBase64Tira2, incluirQR = e.incluirQRTira2, textoQR = e.textoQRTira2,
            posicionGrafico = e.posicionTira2, escalaGrafico = e.escalaTira2,
            marco = if (hayC2) e.marco else Marco.NINGUNO,
            textoTira2 = "", imagenBase64Tira2 = null, incluirQRTira2 = false, textoQRTira2 = "",
        )
        val r2 = generar(e2, incluirMapa = false)

        val w = max(r1.imagen.width, r2.imagen.width)
        val h = f.ancho
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        Canvas(bmp).apply {
            drawColor(Color.WHITE)
            drawBitmap(r1.imagen, 0f, 0f, null)
            drawBitmap(r2.imagen, 0f, 143f, null)
        }
        val mapa = if (incluirMapa) {
            val px = IntArray(w * h)
            bmp.getPixels(px, 0, w, 0, 0, w, h)
            Mapa(w, h, BooleanArray(w * h) { Color.green(px[it]) < 128 }).girado()
        } else null
        return Resultado(bmp, mapa, w, r1.cabe && r2.cabe)
    }

    private fun ajustarAspecto(ow: Int, oh: Int, caja: RectF): RectF {
        if (ow <= 0 || oh <= 0) return caja
        val esc = min(caja.width() / ow, caja.height() / oh)
        val w = ow * esc; val h = oh * esc
        return RectF(caja.centerX() - w / 2f, caja.centerY() - h / 2f, caja.centerX() + w / 2f, caja.centerY() + h / 2f)
    }

    private fun dibujarMarco(m: Marco, w: Int, h: Int, c: Canvas) {
        if (m == Marco.NINGUNO) return
        val r = RectF(4f, 4f, w - 4f, h - 4f)
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.BLACK; style = Paint.Style.STROKE }
        when (m) {
            Marco.NINGUNO -> Unit
            Marco.SIMPLE -> { p.strokeWidth = 3f; c.drawRect(r, p) }
            Marco.REDONDEADO -> { p.strokeWidth = 3f; c.drawRoundRect(r, 14f, 14f, p) }
            Marco.DOBLE -> {
                p.strokeWidth = 2.5f; c.drawRect(r, p)
                p.strokeWidth = 1.5f; c.drawRect(RectF(r.left + 5, r.top + 5, r.right - 5, r.bottom - 5), p)
            }
            Marco.PUNTEADO -> {
                p.strokeWidth = 3f; p.pathEffect = DashPathEffect(floatArrayOf(8f, 6f), 0f)
                c.drawRoundRect(r, 10f, 10f, p)
            }
        }
    }
}
