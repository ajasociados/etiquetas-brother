package rd.ajasociados.etiquetas

// Lo mismo que Nucleo/*.swift: formatos de Brother, estado y trabajo raster de la QL-570.

enum class Tipo { CONTINUO, TROQUELADA, REDONDA }

/** Etiqueta nativa de Brother. Puntos a 300 ppp, de la tabla oficial ql57ad.json. `largo` 0 en rollo continuo. */
data class Formato(
    val id: String, val nombre: String, val tipo: Tipo, val anchoMM: Int, val largoMM: Int,
    val ancho: Int, val largo: Int, val margen: Int, val masUsada: Boolean = false,
) {
    val apaisada get() = largo > 0 && ancho > largo
    val codigoTipo get() = if (tipo == Tipo.CONTINUO) 0x0a else 0x0b
    fun coincide(e: Estado) = e.anchoMM == anchoMM && e.largoMM == largoMM && e.tipo == codigoTipo
}

val FORMATOS = listOf(
    Formato("c12", "12 mm", Tipo.CONTINUO, 12, 0, 106, 0, 29, true),
    Formato("c12_2", "12 mm (tira 2 · 14 mm)", Tipo.CONTINUO, 12, 0, 120, 0, 172, true),
    Formato("c12_ambas", "12 mm + 14 mm (ambas tiras)", Tipo.CONTINUO, 12, 0, 263, 0, 29, true),
    Formato("c29", "29 mm", Tipo.CONTINUO, 29, 0, 306, 0, 6, true),
    Formato("c62", "62 mm", Tipo.CONTINUO, 62, 0, 696, 0, 12, true),
    Formato("t29x90", "Dirección 29 × 90", Tipo.TROQUELADA, 29, 90, 306, 991, 6, true),
    Formato("t62x100", "Envío 62 × 100", Tipo.TROQUELADA, 62, 100, 696, 1109, 12, true),
    Formato("t62x29", "Dirección 62 × 29", Tipo.TROQUELADA, 62, 29, 696, 271, 12, true),
    Formato("t17x54", "Pequeña 17 × 54", Tipo.TROQUELADA, 17, 54, 165, 566, 0, true),
    Formato("t17x87", "Carpeta 17 × 87", Tipo.TROQUELADA, 17, 87, 165, 956, 0, true),
    Formato("c38", "38 mm", Tipo.CONTINUO, 38, 0, 413, 0, 12),
    Formato("c50", "50 mm", Tipo.CONTINUO, 50, 0, 554, 0, 12),
    Formato("c54", "54 mm", Tipo.CONTINUO, 54, 0, 590, 0, 0),
    Formato("t23x23", "23 × 23", Tipo.TROQUELADA, 23, 23, 236, 202, 42),
    Formato("t38x90", "38 × 90", Tipo.TROQUELADA, 38, 90, 413, 991, 12),
    Formato("t39x48", "39 × 48", Tipo.TROQUELADA, 39, 48, 425, 495, 6),
    Formato("t52x29", "52 × 29", Tipo.TROQUELADA, 52, 29, 578, 271, 0),
    Formato("r12", "Redonda 12", Tipo.REDONDA, 12, 12, 94, 94, 113),
    Formato("r24", "Redonda 24", Tipo.REDONDA, 24, 24, 236, 236, 42),
    Formato("r58", "Redonda 58", Tipo.REDONDA, 58, 58, 618, 618, 51),
)
const val LARGO_MINIMO = 150 // 12,7 mm
const val LARGO_MAXIMO = 11811 // 1 m
fun formato(id: String) = FORMATOS.firstOrNull { it.id == id } ?: FORMATOS[0]

/** Bloque de estado de 32 bytes. */
class Estado(private val b: ByteArray) {
    private fun u(i: Int) = b[i].toInt() and 0xff
    val anchoMM get() = u(10)
    val tipo get() = u(11)
    val largoMM get() = u(17)
    /** 0 respuesta a consulta, 1 impresión terminada, 2 error, 6 cambio de fase */
    val aviso get() = u(18)
    val formato get() = FORMATOS.firstOrNull { it.coincide(this) }
    val nombreRollo get() = formato?.nombre ?: "$anchoMM × $largoMM mm"
    val error: String?
        get() {
            val (x, y) = u(8) to u(9)
            return when {
                y and 0x10 != 0 -> "La tapa está abierta."
                x and 0x01 != 0 -> "No hay rollo puesto."
                x and 0x02 != 0 -> "Se terminó el rollo."
                x and 0x04 != 0 -> "El cortador está atascado."
                y and 0x01 != 0 -> "El rollo no corresponde: revísalo o cámbialo."
                y and 0x40 != 0 -> "La etiqueta no avanza: revisa el rollo."
                x != 0 || y != 0 -> "La impresora reporta un error (%02X %02X).".format(x, y)
                else -> null
            }
        }
}

/** Junta lo recibido y entrega bloques completos; la AirPort los manda en mitades y puede anteponer restos. */
class LectorEstado {
    private var datos = ByteArray(0)
    fun agregar(d: ByteArray): List<Estado> {
        datos += d
        val salida = mutableListOf<Estado>()
        while (true) {
            val i = (0..datos.size - 3).firstOrNull {
                datos[it] == 0x80.toByte() && datos[it + 1] == 0x20.toByte() && datos[it + 2] == 0x42.toByte()
            }
            if (i == null) {
                datos = datos.takeLast(2).toByteArray()
                return salida
            }
            datos = datos.copyOfRange(i, datos.size)
            if (datos.size < 32) return salida
            salida += Estado(datos.copyOf(32))
            datos = datos.copyOfRange(32, datos.size)
        }
    }
}

/** Imagen en blanco y negro en el sentido del cabezal. */
class Mapa(val ancho: Int, val alto: Int, val negro: BooleanArray = BooleanArray(ancho * alto)) {
    /** Giro de 90°: lo diseñado a lo largo del rollo pasa al sentido del cabezal. */
    fun girado(): Mapa {
        val r = Mapa(alto, ancho)
        for (y in 0 until r.alto) for (x in 0 until r.ancho) r.negro[y * r.ancho + x] = negro[(alto - 1 - x) * ancho + y]
        return r
    }
}

object Trabajo {
    val consulta = ByteArray(200) + byteArrayOf(0x1b, 0x40, 0x1b, 0x69, 0x53)

    /** `cortarCada` 0 no corta; n corta cada n etiquetas y al final. */
    fun bytes(f: Formato, m: Mapa, copias: Int = 1, cortarCada: Int = 0): ByteArray =
        bytesLote(f, List(copias) { m }, cortarCada)

    /** Trabajo raster con múltiples mapas distintos (o copias) en un solo envío. */
    fun bytesLote(f: Formato, mapas: List<Mapa>, cortarCada: Int = 0): ByteArray {
        if (mapas.isEmpty()) return ByteArray(0)
        val s = java.io.ByteArrayOutputStream()
        fun pon(vararg v: Int) = v.forEach { s.write(it) }
        val corte = cortarCada > 0
        s.write(ByteArray(200))
        pon(0x1b, 0x69, 0x61, 0x01, 0x1b, 0x40)
        for ((i, m) in mapas.withIndex()) {
            require(m.ancho == f.ancho && if (f.largo == 0) m.alto <= LARGO_MAXIMO else m.alto == f.largo)
            val n = m.alto
            val esUltima = i == mapas.lastIndex
            val cortarEsta = corte && (cortarCada <= 255 || esUltima)
            pon(0x1b, 0x69, 0x7a, 0xc6, f.codigoTipo, f.anchoMM, f.largoMM, n and 255, n shr 8 and 255, n shr 16 and 255, n shr 24, if (i == 0) 0 else 1, 0)
            if (corte && cortarCada <= 255) pon(0x1b, 0x69, 0x41, cortarCada)
            pon(0x1b, 0x69, 0x4b, if (cortarEsta) 0x08 else 0, 0x1b, 0x69, 0x4d, if (cortarEsta) 0x40 else 0)
            pon(0x1b, 0x69, 0x64, if (f.tipo == Tipo.CONTINUO) 35 else 0, 0, 0x4d, 0)
            for (y in 0 until m.alto) {
                val fila = ByteArray(90)
                for (x in 0 until m.ancho) if (m.negro[y * m.ancho + x]) {
                    val punto = f.margen + m.ancho - 1 - x // el cabezal imprime en espejo
                    val k = punto shr 3
                    fila[k] = (fila[k].toInt() or (0x80 shr (punto and 7))).toByte()
                }
                pon(0x67, 0x00, 90)
                s.write(fila)
            }
            pon(if (esUltima) 0x1a else 0x0c)
        }
        return s.toByteArray()
    }
}
