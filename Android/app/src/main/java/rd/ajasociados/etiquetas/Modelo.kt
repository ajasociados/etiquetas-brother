package rd.ajasociados.etiquetas

import android.app.Application
import android.content.Context
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Build
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import org.json.JSONArray
import org.json.JSONObject
import java.net.Inet4Address
import kotlin.coroutines.resume

class Modelo(app: Application) : AndroidViewModel(app) {
    private val nsd = app.getSystemService(Context.NSD_SERVICE) as NsdManager
    private val prefs = app.getSharedPreferences("etiquetas", Context.MODE_PRIVATE)
    private val tipo = "_pdl-datastream._tcp"

    // --- Impresora ---
    var servicio by mutableStateOf<NsdServiceInfo?>(null); private set
    var ocupada by mutableStateOf(false); private set
    var mensaje by mutableStateOf("Buscando la impresora…"); private set
    var rollo by mutableStateOf<Formato?>(null); private set
    private var busqueda: NsdManager.DiscoveryListener? = null

    /** Los avisos de NSD llegan en otro hilo. */
    private fun enPantalla(f: () -> Unit) { viewModelScope.launch(Dispatchers.Main) { f() } }

    private fun esta(s: NsdServiceInfo): Boolean {
        val n = s.serviceName.replace("\\032", " ")
        return n.startsWith("Brother QL-570") && !n.contains("[Puente]")
    }

    fun buscar() {
        if (busqueda != null) return
        val l = object : NsdManager.DiscoveryListener {
            override fun onServiceFound(s: NsdServiceInfo) {
                if (esta(s)) enPantalla {
                    servicio = s
                    if (!ocupada) mensaje = "Lista"
                    intentarAutoDetectar()
                }
            }
            override fun onServiceLost(s: NsdServiceInfo) {
                if (esta(s)) enPantalla { servicio = null; if (!ocupada) mensaje = "No aparece la QL-570 en esta red Wi-Fi." }
            }
            override fun onStartDiscoveryFailed(t: String, e: Int) { enPantalla { busqueda = null; mensaje = "No se pudo buscar en la red ($e)." } }
            override fun onStopDiscoveryFailed(t: String, e: Int) {}
            override fun onDiscoveryStarted(t: String) {}
            override fun onDiscoveryStopped(t: String) {}
        }
        busqueda = l
        nsd.discoverServices(tipo, NsdManager.PROTOCOL_DNS_SD, l)
    }

    fun parar() {
        busqueda?.let { runCatching { nsd.stopServiceDiscovery(it) } }
        busqueda = null
    }

    override fun onCleared() = parar()

    /** Dirección y puerto del momento: la AirPort puede cambiarlos. */
    private suspend fun resolver(s: NsdServiceInfo): Pair<String, Int>? = withTimeoutOrNull(8_000) {
        suspendCancellableCoroutine { k ->
            @Suppress("DEPRECATION")
            nsd.resolveService(s, object : NsdManager.ResolveListener {
                override fun onResolveFailed(x: NsdServiceInfo, e: Int) { if (k.isActive) k.resume(null) }
                override fun onServiceResolved(x: NsdServiceInfo) {
                    val dirs = if (Build.VERSION.SDK_INT >= 34) x.hostAddresses else listOfNotNull(x.host)
                    val d = dirs.firstOrNull { it is Inet4Address && !it.isLinkLocalAddress } ?: dirs.firstOrNull()
                    if (k.isActive) k.resume(d?.hostAddress?.let { it to x.port })
                }
            })
        }
    }

    private fun usar(inicio: String, alTerminar: (Boolean) -> Unit = {}, f: (Enlace) -> String) {
        if (ocupada) return
        val s = servicio ?: run { mensaje = "No aparece la QL-570 en esta red Wi-Fi."; return }
        ocupada = true
        mensaje = inicio
        viewModelScope.launch {
            var bien = false
            mensaje = try {
                val (host, puerto) = resolver(s) ?: throw Fallo("No se pudo localizar la impresora.")
                withContext(Dispatchers.IO) { Enlace().use { it.abrir(host, puerto); f(it) } }.also { bien = true }
            } catch (e: Fallo) {
                e.message!!
            }
            ocupada = false
            alTerminar(bien)
        }
    }

    fun detectar() = usar("Consultando el rollo…") { l ->
        val e = l.consultar()
        enPantalla {
            rollo = e.formato
            e.formato?.let { f -> editando?.let { editando = aplicarRollo(it, f, externa, formatoElegido) } }
        }
        e.error?.let { throw Fallo(it) }
        "Rollo puesto: ${e.nombreRollo}"
    }

    fun imprimir(e: Etiqueta, copias: Int, corteSel: Int) {
        if (ocupada) return
        val s = servicio ?: run { mensaje = "No aparece la QL-570 en esta red Wi-Fi."; return }
        val fmt = e.formatoEfectivo()
        val cortarCada = when (corteSel) { 0 -> 0; 1 -> 1; else -> copias }
        ocupada = true
        mensaje = "Imprimiendo…"
        viewModelScope.launch {
            var bien = false
            mensaje = try {
                val res = withContext(Dispatchers.Default) { Dibujo.generar(e, incluirMapa = true) }
                val m = res.mapa ?: throw Fallo("No se pudo generar la etiqueta.")
                val (host, puerto) = resolver(s) ?: throw Fallo("No se pudo localizar la impresora.")
                withContext(Dispatchers.IO) {
                    Enlace().use {
                        it.abrir(host, puerto)
                        it.imprimir(fmt, m, copias, cortarCada,
                            rollo = { x -> enPantalla { rollo = x.formato } },
                            avance = { n -> enPantalla { if (ocupada) mensaje = "Impresas $n de $copias" } })
                    }
                }.also { bien = true }
                if (copias == 1) "Etiqueta impresa" else "$copias etiquetas impresas"
            } catch (err: Fallo) {
                err.message ?: "Error al imprimir"
            }
            ocupada = false
            if (bien) contar(e.id, copias)
        }
    }

    fun imprimirLote(e: Etiqueta, lineas: List<String>, copias: Int, corteSel: Int) {
        if (ocupada || lineas.isEmpty()) return
        val s = servicio ?: run { mensaje = "No aparece la QL-570 en esta red Wi-Fi."; return }
        val fmt = e.formatoEfectivo()
        ocupada = true
        mensaje = "Preparando lote…"
        viewModelScope.launch {
            var bien = false
            var total = 0
            mensaje = try {
                val mapas = withContext(Dispatchers.Default) {
                    buildList {
                        for (linea in lineas) {
                            val res = Dibujo.generar(e.copy(texto = linea), incluirMapa = true)
                            val m = res.mapa
                            if (!res.cabe || m == null) throw Fallo("La línea «${linea.take(20)}» no cabe en ${fmt.nombre}.")
                            repeat(copias) { add(m) }
                        }
                    }
                }
                total = mapas.size
                val cortarCada = when (corteSel) { 0 -> 0; 1 -> 1; else -> total }
                val (host, puerto) = resolver(s) ?: throw Fallo("No se pudo localizar la impresora.")
                withContext(Dispatchers.IO) {
                    Enlace().use {
                        it.abrir(host, puerto)
                        it.imprimirLote(fmt, mapas, cortarCada,
                            rollo = { x -> enPantalla { rollo = x.formato } },
                            avance = { n -> enPantalla { if (ocupada) mensaje = "Impresas $n de $total" } })
                    }
                }.also { bien = true }
                if (total == 1) "Etiqueta impresa" else "$total etiquetas impresas"
            } catch (err: Fallo) {
                err.message ?: "Error al imprimir"
            }
            ocupada = false
            if (bien) contar(e.id, total)
        }
    }

    // --- Edición (vive aquí para no perder el texto al girar el teléfono) ---
    var editando by mutableStateOf<Etiqueta?>(Etiqueta.nueva(FORMATOS[0]))
    var copias by mutableIntStateOf(1)
    var corte by mutableIntStateOf(1) // 0 no, 1 cada etiqueta, 2 al final
    var porLineas by mutableStateOf(false)
    var externa by mutableStateOf(false); private set
    private var formatoElegido = false
    private var autoDetectado = false

    fun abrir(e: Etiqueta, desdeFuera: Boolean = false) {
        copias = 1
        corte = 1
        porLineas = false
        editando = e
        externa = desdeFuera
        formatoElegido = false
        autoDetectado = false
        if (desdeFuera) intentarAutoDetectar()
    }

    fun duplicar(e: Etiqueta) = abrir(e.copy(id = java.util.UUID.randomUUID().toString(), usos = 0, modificada = System.currentTimeMillis()))

    fun cerrar() {
        editando = null
        externa = false
        formatoElegido = false
        autoDetectado = false
    }

    fun elegirFormato(id: String) {
        formatoElegido = true
        editando?.let { editando = it.copy(formato = id, vertical = formato(id).apaisada) }
    }

    private fun intentarAutoDetectar() {
        if (externa && editando != null && rollo == null && servicio != null && !ocupada && !autoDetectado) {
            autoDetectado = true
            detectar()
        }
    }

    // --- Guardadas ---
    var guardadas by mutableStateOf(leer()); private set
    val masUsadas get() = guardadas.sortedWith(compareByDescending<Etiqueta> { it.usos }.thenByDescending { it.modificada })

    fun guardada(e: Etiqueta) = guardadas.any { it.copy(usos = 0, modificada = 0) == e.copy(usos = 0, modificada = 0) }

    fun guardar(e: Etiqueta) {
        val n = e.copy(usos = guardadas.firstOrNull { it.id == e.id }?.usos ?: 0, modificada = System.currentTimeMillis())
        escribir(guardadas.filter { it.id != e.id } + n)
    }

    private fun contar(id: String, n: Int) = escribir(guardadas.map { if (it.id == id) it.copy(usos = it.usos + n) else it })
    fun borrar(id: String) = escribir(guardadas.filter { it.id != id })

    private fun escribir(l: List<Etiqueta>) {
        guardadas = l
        val a = JSONArray()
        l.forEach {
            val o = JSONObject().put("id", it.id).put("texto", it.texto).put("formato", it.formato).put("tamano", it.tamano)
                .put("negrita", it.negrita).put("alineacion", it.alineacion).put("vertical", it.vertical)
                .put("marco", it.marco.name).put("simbolo", it.simbolo)
                .put("incluirQR", it.incluirQR).put("textoQR", it.textoQR)
                .put("posicionGrafico", it.posicionGrafico.name).put("escalaGrafico", it.escalaGrafico.toDouble())
                .put("textoTira2", it.textoTira2).put("incluirQRTira2", it.incluirQRTira2).put("textoQRTira2", it.textoQRTira2)
                .put("posicionTira2", it.posicionTira2.name).put("escalaTira2", it.escalaTira2.toDouble())
                .put("usos", it.usos).put("modificada", it.modificada)
            if (it.imagenBase64 != null) o.put("imagenBase64", it.imagenBase64)
            if (it.imagenBase64Tira2 != null) o.put("imagenBase64Tira2", it.imagenBase64Tira2)
            a.put(o)
        }
        prefs.edit().putString("lista", a.toString()).apply()
    }

    private fun leer(): List<Etiqueta> = runCatching {
        val a = JSONArray(prefs.getString("lista", "[]"))
        (0 until a.length()).map { a.getJSONObject(it) }.map {
            Etiqueta(
                id = it.getString("id"),
                texto = it.getString("texto"),
                formato = it.getString("formato"),
                tamano = it.getInt("tamano"),
                negrita = it.getBoolean("negrita"),
                alineacion = it.getInt("alineacion"),
                vertical = it.getBoolean("vertical"),
                marco = runCatching { Marco.valueOf(it.optString("marco", "NINGUNO")) }.getOrDefault(Marco.NINGUNO),
                simbolo = it.optString("simbolo", ""),
                imagenBase64 = it.optString("imagenBase64", "").ifEmpty { null },
                incluirQR = it.optBoolean("incluirQR", false),
                textoQR = it.optString("textoQR", ""),
                posicionGrafico = runCatching { PosicionGrafico.valueOf(it.optString("posicionGrafico", "ABAJO")) }.getOrDefault(PosicionGrafico.ABAJO),
                escalaGrafico = it.optDouble("escalaGrafico", 1.0).toFloat(),
                textoTira2 = it.optString("textoTira2", ""),
                imagenBase64Tira2 = it.optString("imagenBase64Tira2", "").ifEmpty { null },
                incluirQRTira2 = it.optBoolean("incluirQRTira2", false),
                textoQRTira2 = it.optString("textoQRTira2", ""),
                posicionTira2 = runCatching { PosicionGrafico.valueOf(it.optString("posicionTira2", "ABAJO")) }.getOrDefault(PosicionGrafico.ABAJO),
                escalaTira2 = it.optDouble("escalaTira2", 1.0).toFloat(),
                usos = it.getInt("usos"),
                modificada = it.getLong("modificada"),
            )
        }
    }.getOrDefault(emptyList())

    // --- Tema ---
    init {
        temaEstilo = EstiloAJ.desdeCodigo(prefs.getString("estilo", "") ?: "")
        temaModo = prefs.getString("modo", "sistema") ?: "sistema"
    }

    fun tema(estilo: EstiloAJ = temaEstilo, modo: String = temaModo) {
        temaEstilo = estilo
        temaModo = modo
        prefs.edit().putString("estilo", estilo.codigo).putString("modo", modo).apply()
    }
}

internal fun textoCompartido(bruto: CharSequence?): String? =
    bruto?.toString()?.trim()?.take(500)?.takeIf { it.isNotEmpty() }

internal fun aplicarRollo(e: Etiqueta, f: Formato, externa: Boolean, formatoElegido: Boolean): Etiqueta =
    if (externa && !formatoElegido) e.copy(formato = f.id, vertical = f.apaisada) else e
