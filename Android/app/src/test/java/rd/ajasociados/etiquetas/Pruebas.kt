package rd.ajasociados.etiquetas

import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.net.ServerSocket
import kotlin.concurrent.thread

class Pruebas {
    @Test fun igualABrother() {
        for ((ref, id, alto) in listOf(Triple("L12mm", "c12", 300), Triple("L29mm", "c29", 300), Triple("L62mm", "c62", 300), Triple("L29mmx90mm", "t29x90", 991),
            Triple("L62mmx29mm", "t62x29", 271), Triple("L17mmx54mm", "t17x54", 566), Triple("L24mmDia", "r24", 236))) {
            val f = formato(id)
            assertEquals(id, f.id)
            val (w, h) = f.ancho to alto
            val m = Mapa(w, h)
            for (y in 0 until h) for (x in 0 until w)
                m.negro[y * w + x] = x < maxOf(6, w / 8) || y < maxOf(6, h / 10) || (x < w / 2 && h * 4 / 10 < y && y < h / 2)
            var b = File("../../pruebas/referencia/$ref.bin").readBytes().drop(205)
            if (b.takeLast(4) == listOf<Byte>(0x1b, 0x69, 0x61, -1)) b = b.dropLast(4)
            assertArrayEquals(ref, b.toByteArray(), Trabajo.bytes(f, m))
        }
    }

    @Test fun formatosGiroYEstado() {
        assertEquals(20, FORMATOS.map { it.id }.toSet().size)
        FORMATOS.forEach { assertTrue(it.id, it.margen + it.ancho <= 720) }
        val g = Mapa(3, 2, booleanArrayOf(true, true, true, true, false, false)).girado()
        assertEquals(listOf(true, true, false, true, false, true), g.negro.toList())
        val l = LectorEstado()
        assertTrue(l.agregar(ByteArray(16) + estado(0).copyOf(16)).isEmpty())
        val e = l.agregar(ByteArray(16)).single()
        assertEquals("c12", e.formato?.id)
        assertNull(e.error)
    }

    private fun estado(aviso: Int, e1: Int = 0, e2: Int = 0) = ByteArray(32).also {
        intArrayOf(0x80, 0x20, 0x42, 0x34, 0x32, 0x30).forEachIndexed { i, v -> it[i] = v.toByte() }
        it[8] = e1.toByte(); it[9] = e2.toByte(); it[10] = 12; it[11] = 10; it[14] = 0x1a; it[18] = aviso.toByte()
    }

    /** Impresora simulada: manda el estado en mitades y con restos delante, como la AirPort. */
    private fun con(modo: String, prueba: (Int) -> Unit) {
        val ss = ServerSocket(0)
        thread(isDaemon = true) {
            runCatching {
                ss.accept().use { c ->
                    val buf = java.io.ByteArrayOutputStream()
                    val o = c.getOutputStream()
                    fun dos(b: ByteArray) { o.write(b.copyOf(16)); o.flush(); Thread.sleep(100); o.write(b.copyOfRange(16, 32)); o.flush() }
                    val b = ByteArray(65536)
                    var consultado = false
                    while (true) {
                        val n = c.getInputStream().read(b)
                        if (n < 0) break
                        buf.write(b, 0, n)
                        if (modo == "mudo") continue
                        val t = buf.toByteArray()
                        if (!consultado && t.size >= 205) { consultado = true; o.write(ByteArray(16)); dos(estado(0, 0, if (modo == "tapa") 0x10 else 0)) }
                        if (t.size > 206 && t.last() == 0x1a.toByte()) {
                            val z = (0..t.size - 3).count { t[it] == 0x1b.toByte() && t[it + 1] == 0x69.toByte() && t[it + 2] == 0x7a.toByte() }
                            repeat(z) {
                                dos(estado(6)); dos(estado(1)); dos(estado(6))
                                if (modo == "fin") { dos(estado(2, 2)); return@use }
                                if (modo == "corta") return@use
                            }
                        }
                    }
                }
            }
        }
        prueba(ss.localPort)
        ss.close()
    }

    private fun imprimir(modo: String, id: String, copias: Int): String? {
        var r: String? = null
        con(modo) { p ->
            val f = formato(id)
            var avance = 0
            r = try {
                Enlace(1500).use { it.abrir("127.0.0.1", p); it.imprimir(f, Mapa(f.ancho, 200), copias, 1, avance = { n -> avance = n }) }
                assertEquals(copias, avance)
                null
            } catch (e: Fallo) { e.message }
        }
        return r
    }

    @Test fun envio() {
        assertNull(imprimir("ok", "c12", 1))
        assertNull(imprimir("ok", "c12", 3))
        assertEquals("La etiqueta es de 62 mm y el rollo puesto es 12 mm.", imprimir("ok", "c62", 1))
        assertEquals("La tapa está abierta.", imprimir("tapa", "c12", 1))
        assertEquals("Se terminó el rollo. Revisa cuántas etiquetas salieron antes de repetir.", imprimir("fin", "c12", 2))
        assertTrue(imprimir("corta", "c12", 2)!!.contains("antes de repetir"))
        assertTrue(imprimir("mudo", "c12", 1)!!.contains("no contestó"))
        val f = formato("c12")
        assertThrows(Fallo::class.java) { Enlace(800).use { it.abrir("127.0.0.1", 1); it.imprimir(f, Mapa(106, 200), 1, 1) } }
    }

    @Test fun compartirYAplicarRollo() {
        assertNull(textoCompartido(null))
        assertNull(textoCompartido(""))
        assertNull(textoCompartido("   \n\t  "))
        assertEquals("Año Ñandú · José Pérez", textoCompartido("  Año Ñandú · José Pérez \n "))
        val largo = "a".repeat(600)
        assertEquals(500, textoCompartido("  $largo  ")!!.length)

        val base = Etiqueta.nueva(formato("c12")).copy(texto = "Expediente Ñ-01")
        val apaisado = formato("t62x29") // apaisada == true
        assertTrue(apaisado.apaisada)

        val auto = aplicarRollo(base, apaisado, externa = true, formatoElegido = false)
        assertEquals("t62x29", auto.formato)
        assertTrue(auto.vertical)
        assertEquals("Expediente Ñ-01", auto.texto)

        // Si el usuario ya eligió un formato, no se pisa.
        val manual = aplicarRollo(base, apaisado, externa = true, formatoElegido = true)
        assertEquals(base, manual)

        // Si no se abrió desde fuera, no se pisa.
        val interna = aplicarRollo(base, apaisado, externa = false, formatoElegido = false)
        assertEquals(base, interna)
    }
}
