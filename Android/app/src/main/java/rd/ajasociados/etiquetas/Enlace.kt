package rd.ajasociados.etiquetas

import java.io.IOException
import java.net.InetSocketAddress
import java.net.Socket
import java.net.SocketTimeoutException
import java.util.Timer
import kotlin.concurrent.schedule

class Fallo(texto: String) : IOException(texto)

/** Conversación con la impresora por TCP. Bloquea: usar fuera del hilo principal. */
class Enlace(private val espera: Int = 10_000) : AutoCloseable {
    private val s = Socket()
    private val lector = LectorEstado()
    private val pendientes = ArrayDeque<Estado>()

    fun abrir(host: String, puerto: Int) = traducir { s.connect(InetSocketAddress(host, puerto), espera) }

    private fun <T> traducir(f: () -> T): T = try {
        f()
    } catch (e: Fallo) {
        throw e
    } catch (e: SocketTimeoutException) {
        throw Fallo("La impresora no contestó a tiempo. Puede estar apagada u ocupada.")
    } catch (e: IOException) {
        throw Fallo("Se perdió la conexión con la impresora.")
    }

    /** Un envío bloqueado no vence solo: se corta cerrando el socket. */
    private fun enviar(d: ByteArray, limite: Long) {
        val reloj = Timer(true)
        reloj.schedule(limite) { s.close() }
        try { traducir { s.getOutputStream().apply { write(d); flush() } } } finally { reloj.cancel() }
    }

    private fun estado(limite: Int): Estado = traducir {
        s.soTimeout = limite
        val b = ByteArray(4096)
        while (pendientes.isEmpty()) {
            val n = s.getInputStream().read(b)
            if (n < 0) throw Fallo("La impresora cerró la conexión.")
            pendientes += lector.agregar(b.copyOf(n))
        }
        pendientes.removeFirst()
    }

    fun consultar(): Estado {
        enviar(Trabajo.consulta, espera.toLong())
        while (true) estado(espera).let { if (it.aviso == 0 || it.aviso == 2) return it }
    }

    fun imprimir(f: Formato, m: Mapa, copias: Int, cortarCada: Int, rollo: (Estado) -> Unit = {}, avance: (Int) -> Unit = {}) =
        imprimirLote(f, List(copias) { m }, cortarCada, rollo, avance)

    fun imprimirLote(f: Formato, mapas: List<Mapa>, cortarCada: Int, rollo: (Estado) -> Unit = {}, avance: (Int) -> Unit = {}) {
        if (mapas.isEmpty()) return
        val total = mapas.size
        val e = consultar()
        rollo(e)
        e.error?.let { throw Fallo(it) }
        if (!f.coincide(e)) throw Fallo("La etiqueta es de ${f.nombre} y el rollo puesto es ${e.nombreRollo}.")
        // Desde aquí puede haber salido papel: un fallo no debe sonar a «no se imprimió».
        try {
            enviar(Trabajo.bytesLote(f, mapas, cortarCada), 60_000L + total * 3_000L)
            var listas = 0
            while (listas < total) {
                val x = estado(60_000)
                x.error?.let { throw Fallo(it) }
                if (x.aviso == 1) avance(++listas)
            }
        } catch (x: Fallo) {
            throw Fallo("${x.message} Revisa cuántas etiquetas salieron antes de repetir.")
        }
    }

    /** Lee lo que quede antes de cerrar: cerrar con datos sin leer corta en seco y la AirPort se queda ocupada. */
    override fun close() {
        try {
            if (s.isConnected && !s.isClosed) {
                s.soTimeout = 1200
                val b = ByteArray(1024)
                while (s.getInputStream().read(b) >= 0) { /* descartar */ }
            }
        } catch (_: IOException) {
        } finally { s.close() }
    }
}
