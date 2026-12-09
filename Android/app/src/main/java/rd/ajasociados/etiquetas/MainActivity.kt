package rd.ajasociados.etiquetas

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.FormatAlignLeft
import androidx.compose.material.icons.automirrored.filled.FormatAlignRight
import androidx.compose.material.icons.filled.*
import androidx.compose.material.icons.outlined.StarBorder
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.roundToInt

class MainActivity : ComponentActivity() {
    private val modelo: Modelo by viewModels()

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        modelo // lee el tema guardado antes de pintar
        if (b == null) recibir(intent)
        setContent {
            val oscuro = esOscuro()
            LaunchedEffect(oscuro) {
                val t = android.graphics.Color.TRANSPARENT
                val s = if (oscuro) SystemBarStyle.dark(t) else SystemBarStyle.light(t, t)
                enableEdgeToEdge(s, s)
            }
            TemaAJ(oscuro) {
                Box {
                    FondoVivo()
                    val e = modelo.editando ?: Etiqueta.nueva(modelo.rollo ?: FORMATOS[0])
                    Editor(modelo, e) {
                        if (modelo.externa) {
                            modelo.cerrar()
                            finish()
                        } else {
                            modelo.abrir(Etiqueta.nueva(modelo.rollo ?: FORMATOS[0]))
                        }
                    }
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        recibir(intent)
    }

    private fun recibir(i: Intent?) {
        if (i?.action != Intent.ACTION_SEND || i.type?.startsWith("text/plain") != true) return
        val bruto = i.getStringExtra(Intent.EXTRA_TEXT) ?: i.getCharSequenceExtra(Intent.EXTRA_TEXT)
        val texto = textoCompartido(bruto) ?: return
        modelo.abrir(Etiqueta.nueva(modelo.rollo ?: FORMATOS[0]).copy(texto = texto), desdeFuera = true)
    }

    override fun onStart() { super.onStart(); modelo.buscar() }
    override fun onStop() { modelo.parar(); super.onStop() }
}

private val gris @Composable get() = MaterialTheme.colorScheme.onSurfaceVariant

@Composable
private fun Titulo(t: String) =
    Text(t, Modifier.padding(start = 20.dp, top = 18.dp, bottom = 6.dp), style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.secondary)

@Composable
private fun MenuTema(m: Modelo) {
    var abierto by remember { mutableStateOf(false) }
    IconButton({ abierto = true }) { Icon(Icons.Default.Palette, "Tema") }
    DropdownMenu(abierto, { abierto = false }, containerColor = if (esOscuro()) Color(0xFF13213A) else Color.White) {
        listOf("sistema" to "Sistema", "claro" to "Claro", "oscuro" to "Oscuro").forEach { (c, n) ->
            DropdownMenuItem({ Text(n) }, { m.tema(modo = c); abierto = false }, trailingIcon = { if (temaModo == c) Icon(Icons.Default.Check, "Elegido") })
        }
        HorizontalDivider()
        EstiloAJ.entries.forEach { e ->
            DropdownMenuItem({ Text(e.nombre) }, { m.tema(estilo = e); abierto = false },
                leadingIcon = { Box(Modifier.size(18.dp).clip(CircleShape).background(Brush.linearGradient(e.coloresFondo))) },
                trailingIcon = { if (temaEstilo == e) Icon(Icons.Default.Check, "Elegido") })
        }
    }
}

@Composable
private fun <T> Opcion(titulo: String, valor: T, opciones: List<Pair<T, String>>, elegir: (T) -> Unit) {
    var abierto by remember { mutableStateOf(false) }
    Box {
        Row(Modifier.fillMaxWidth().clickable(role = Role.DropdownList) { abierto = true }.padding(16.dp, 14.dp)) {
            Text(titulo, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
            Text(opciones.first { it.first == valor }.second, color = MaterialTheme.colorScheme.primary)
        }
        DropdownMenu(abierto, { abierto = false }, containerColor = if (esOscuro()) Color(0xFF13213A) else Color.White) {
            opciones.forEach { (v, n) -> DropdownMenuItem({ Text(n) }, { elegir(v); abierto = false }) }
        }
    }
}

@Composable
private fun Interruptor(titulo: String, valor: Boolean, cambiar: (Boolean) -> Unit) =
    Row(Modifier.fillMaxWidth().padding(16.dp, 4.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(titulo, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
        Switch(valor, cambiar)
    }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Editor(m: Modelo, e: Etiqueta, volver: () -> Unit) {
    if (m.externa) BackHandler(onBack = volver)
    val ctx = LocalContext.current
    val scope = rememberCoroutineScope()
    val f = e.formatoEfectivo()
    fun cambiar(n: Etiqueta) { m.editando = n }

    val hecho by produceState<Pair<Etiqueta, Dibujo.Resultado>?>(null, e) {
        if (value != null) delay(55)
        value = withContext(Dispatchers.Default) { e to Dibujo.generar(e, incluirMapa = false) }
    }
    val d = hecho?.second
    val listo = hecho?.first == e && d?.cabe == true && e.tieneContenido
    val lineasLote = remember(e.texto) { e.texto.lines().map { it.trim() }.filter { it.isNotEmpty() } }
    val modoLoteActivo = m.porLineas && lineasLote.size > 1

    var mostrarEstilo by remember { mutableStateOf(false) }
    var mostrarMarco by remember { mutableStateOf(false) }
    var mostrarImagen by remember { mutableStateOf(false) }
    var mostrarSimbolo by remember { mutableStateOf(false) }
    var mostrarQR by remember { mutableStateOf(false) }
    var mostrarGuardadas by remember { mutableStateOf(false) }
    var mostrarMasUsados by remember { mutableStateOf(false) }
    var mostrarOtros by remember { mutableStateOf(false) }
    var busqueda by remember { mutableStateOf("") }
    var paraTira2 by remember { mutableStateOf(false) }

    val selectorImagen = rememberLauncherForActivityResult(ActivityResultContracts.GetContent()) { uri ->
        if (uri != null) {
            val esT2 = paraTira2
            scope.launch {
                val b64 = withContext(Dispatchers.IO) {
                    ctx.contentResolver.openInputStream(uri)?.use { it.readBytes() }?.let { Etiqueta.normalizarImagen(it) }
                }
                if (b64 != null) {
                    val actual = m.editando ?: e
                    cambiar(if (esT2) actual.copy(imagenBase64Tira2 = b64) else actual.copy(imagenBase64 = b64))
                }
            }
        }
    }

    val filtradas = remember(m.guardadas, busqueda) {
        val q = busqueda.trim()
        if (q.isEmpty()) m.masUsadas else m.masUsadas.filter { it.texto.contains(q, ignoreCase = true) }
    }

    Scaffold(
        containerColor = Color.Transparent,
        contentColor = MaterialTheme.colorScheme.onSurface,
        modifier = Modifier.imePadding(),
        topBar = {
            TopAppBar(
                title = { Text("Etiquetas · ${f.nombre}", style = MaterialTheme.typography.titleLarge) },
                colors = TopAppBarDefaults.topAppBarColors(containerColor = Color.Transparent, scrolledContainerColor = Color.Transparent),
                navigationIcon = {
                    if (m.externa) IconButton(volver) { Icon(Icons.AutoMirrored.Filled.ArrowBack, "Volver") }
                },
                actions = {
                    MenuTema(m)
                    IconButton({ m.abrir(Etiqueta.nueva(m.rollo ?: FORMATOS[0])) }) { Icon(Icons.Default.Add, "Nueva etiqueta") }
                    val g = m.guardada(e)
                    IconButton({
                        m.guardar(e)
                        mostrarGuardadas = true
                    }, enabled = e.tieneContenido && !g) {
                        Icon(if (g) Icons.Default.Star else Icons.Outlined.StarBorder, if (g) "Guardada" else "Guardar")
                    }
                })
        },
        bottomBar = {
            Column(Modifier.fillMaxWidth().navigationBarsPadding().padding(16.dp, 8.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                Text(m.mensaje, style = MaterialTheme.typography.bodySmall, color = gris)
                Spacer(Modifier.height(6.dp))
                Button({
                    if (modoLoteActivo) m.imprimirLote(e, lineasLote, m.copias, m.corte)
                    else m.imprimir(e, m.copias, m.corte)
                },
                    Modifier.fillMaxWidth().height(50.dp), enabled = listo && !m.ocupada && m.servicio != null) {
                    if (m.ocupada) CircularProgressIndicator(Modifier.size(20.dp), strokeWidth = 2.dp) else Icon(Icons.Default.Print, null)
                    Spacer(Modifier.width(8.dp))
                    Text(if (modoLoteActivo) "Imprimir ${lineasLote.size * m.copias} etiquetas" else "Imprimir")
                }
            }
        },
    ) { pad ->
        Column(Modifier.padding(pad).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp)) {
            Titulo("Impresora")
            Tarjeta {
                Row(Modifier.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
                    Column(Modifier.weight(1f)) {
                        Text("Brother QL-570", style = MaterialTheme.typography.bodyLarge)
                        Text(m.mensaje, style = MaterialTheme.typography.bodyMedium, color = gris)
                    }
                    val hay = m.servicio != null
                    Icon(if (hay) Icons.Default.CheckCircle else Icons.Default.WifiOff, if (hay) "Encontrada" else "No encontrada",
                        tint = if (hay) Color(0xFF2BC48A) else gris)
                }
                TextButton({ m.detectar() }, Modifier.padding(start = 4.dp), enabled = m.servicio != null && !m.ocupada) { Text("Detectar rollo") }
            }
            Spacer(Modifier.height(12.dp))
            OutlinedTextField(
                e.texto, { cambiar(e.copy(texto = it)) }, Modifier.fillMaxWidth(),
                label = { Text(if (e.esRollo12) "Texto · 12 mm (tira 1)" else "Texto") },
                minLines = 2, maxLines = 6, shape = RoundedCornerShape(18.dp),
            )
            if (e.esRollo12) {
                Spacer(Modifier.height(10.dp))
                OutlinedTextField(
                    e.textoTira2, { cambiar(e.copy(textoTira2 = it)) }, Modifier.fillMaxWidth(),
                    label = { Text("Texto · Tira 2 (14 mm)") },
                    minLines = 2, maxLines = 6, shape = RoundedCornerShape(18.dp),
                )
            }
            Spacer(Modifier.height(12.dp))
            Tarjeta {
                Column(Modifier.fillMaxWidth().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
                    d?.let {
                        val forma = if (f.tipo == Tipo.REDONDA) CircleShape else RoundedCornerShape(6.dp)
                        Image(it.imagen.asImageBitmap(), "Vista previa: ${e.texto}",
                            Modifier.heightIn(max = 140.dp).aspectRatio(it.imagen.width / it.imagen.height.toFloat()).clip(forma).border(1.dp, gris.copy(alpha = 0.5f), forma),
                            contentScale = ContentScale.Fit)
                        Spacer(Modifier.height(8.dp))
                        val textoMedida = when {
                            f.id == "c12_ambas" -> "12 + 14 mm × ${(it.altoPuntos * 25.4 / 300 + 6).roundToInt()} mm"
                            f.tipo == Tipo.CONTINUO -> "${f.anchoMM} mm × ${(it.altoPuntos * 25.4 / 300 + 6).roundToInt()} mm"
                            else -> "${f.anchoMM} mm × ${f.largoMM} mm"
                        }
                        Text(textoMedida, style = MaterialTheme.typography.bodySmall, color = gris)
                        if (!it.cabe) Text("El texto no cabe en esta etiqueta.", color = MaterialTheme.colorScheme.error)
                    }
                }
            }

            Titulo("Opciones de etiqueta")
            Tarjeta {
                CabeceraDesplegable("Estilo de texto", mostrarEstilo) { mostrarEstilo = !mostrarEstilo }
                if (mostrarEstilo) {
                    Opcion("Tamaño", e.tamano, listOf(0 to "Automático") + listOf(24, 32, 40, 48, 64, 80, 100, 130, 170, 220, 300).map { it to "$it" }) { cambiar(e.copy(tamano = it)) }
                    Interruptor("Negrita", e.negrita) { cambiar(e.copy(negrita = it)) }
                    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth().padding(16.dp, 4.dp)) {
                        listOf(Icons.AutoMirrored.Filled.FormatAlignLeft to "Izquierda", Icons.Default.FormatAlignCenter to "Centro", Icons.AutoMirrored.Filled.FormatAlignRight to "Derecha")
                            .forEachIndexed { i, (icono, nombre) ->
                                SegmentedButton(e.alineacion == i, { cambiar(e.copy(alineacion = i)) }, SegmentedButtonDefaults.itemShape(i, 3), icon = {}) { Icon(icono, nombre) }
                            }
                    }
                }
                HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                CabeceraDesplegable("Marco", mostrarMarco) { mostrarMarco = !mostrarMarco }
                if (mostrarMarco) {
                    if (f.tipo == Tipo.REDONDA) {
                        Text("Las etiquetas redondas no llevan marco.", Modifier.padding(16.dp, 8.dp), style = MaterialTheme.typography.bodySmall, color = gris)
                    } else {
                        Column(Modifier.padding(16.dp, 6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                            Marco.entries.chunked(2).forEach { fila ->
                                Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                    fila.forEach { mk ->
                                        val sel = e.marco == mk
                                        FilterChip(sel, { cambiar(e.copy(marco = mk)) }, { Text(mk.nombre) }, Modifier.weight(1f))
                                    }
                                    if (fila.size == 1) Spacer(Modifier.weight(1f))
                                }
                            }
                        }
                    }
                }
                HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                CabeceraDesplegable(if (e.esRollo12) "Imagen · Tira 1 (12 mm)" else "Imagen", mostrarImagen) { mostrarImagen = !mostrarImagen }
                if (mostrarImagen) {
                    ControlesImagen(e.imagenBase64, e.posicionGrafico, e.escalaGrafico,
                        elegir = { paraTira2 = false; selectorImagen.launch("image/*") },
                        quitar = { cambiar(e.copy(imagenBase64 = null)) },
                        pos = { cambiar(e.copy(posicionGrafico = it)) },
                        esc = { cambiar(e.copy(escalaGrafico = it)) })
                    if (e.esRollo12) {
                        Text("Tira 2 (14 mm)", Modifier.padding(start = 16.dp, top = 8.dp), style = MaterialTheme.typography.labelMedium, color = gris)
                        ControlesImagen(e.imagenBase64Tira2, e.posicionTira2, e.escalaTira2,
                            elegir = { paraTira2 = true; selectorImagen.launch("image/*") },
                            quitar = { cambiar(e.copy(imagenBase64Tira2 = null)) },
                            pos = { cambiar(e.copy(posicionTira2 = it)) },
                            esc = { cambiar(e.copy(escalaTira2 = it)) })
                    }
                }
                HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                CabeceraDesplegable("Símbolo", mostrarSimbolo) { mostrarSimbolo = !mostrarSimbolo }
                if (mostrarSimbolo) {
                    Column(Modifier.padding(16.dp, 6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Etiqueta.SIMBOLOS.chunked(6).forEach { fila ->
                            Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
                                fila.forEach { (sym, nombre) ->
                                    val sel = e.simbolo == sym
                                    FilterChip(sel, { cambiar(e.copy(simbolo = if (sel) "" else sym)) }, { Text(sym) }, Modifier.weight(1f))
                                }
                            }
                        }
                        if (e.simbolo.isNotEmpty()) {
                            ControlesPosicionTamano(e.posicionGrafico, e.escalaGrafico, { cambiar(e.copy(posicionGrafico = it)) }, { cambiar(e.copy(escalaGrafico = it)) })
                        }
                    }
                }
                HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                CabeceraDesplegable(if (e.esRollo12) "Código QR · Tira 1 (12 mm)" else "Código QR", mostrarQR) { mostrarQR = !mostrarQR }
                if (mostrarQR) {
                    ControlesQR(e.incluirQR, e.textoQR, e.posicionGrafico, e.escalaGrafico,
                        toggle = { cambiar(e.copy(incluirQR = it)) },
                        texto = { cambiar(e.copy(textoQR = it)) },
                        pos = { cambiar(e.copy(posicionGrafico = it)) },
                        esc = { cambiar(e.copy(escalaGrafico = it)) })
                    if (e.esRollo12) {
                        Text("Tira 2 (14 mm)", Modifier.padding(start = 16.dp, top = 8.dp), style = MaterialTheme.typography.labelMedium, color = gris)
                        ControlesQR(e.incluirQRTira2, e.textoQRTira2, e.posicionTira2, e.escalaTira2,
                            toggle = { cambiar(e.copy(incluirQRTira2 = it)) },
                            texto = { cambiar(e.copy(textoQRTira2 = it)) },
                            pos = { cambiar(e.copy(posicionTira2 = it)) },
                            esc = { cambiar(e.copy(escalaTira2 = it)) })
                    }
                }
            }

            Titulo("Formato")
            Tarjeta {
                Opcion("Etiqueta", e.formato, FORMATOS.map { it.id to it.nombre }) { m.elegirFormato(it) }
                if (f.tipo != Tipo.REDONDA && e.formato != "c12_ambas") Interruptor("Texto a lo ancho del rollo", e.vertical) { cambiar(e.copy(vertical = it)) }
            }
            Titulo("Impresión")
            Tarjeta {
                if (lineasLote.size > 1) {
                    Interruptor("Imprimir cada línea por separado (${lineasLote.size})", m.porLineas) { m.porLineas = it }
                }
                Row(Modifier.fillMaxWidth().padding(start = 16.dp, end = 8.dp), verticalAlignment = Alignment.CenterVertically) {
                    Text("Copias: ${m.copias}", Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
                    IconButton({ m.copias-- }, enabled = m.copias > 1) { Icon(Icons.Default.Remove, "Menos copias") }
                    IconButton({ m.copias++ }, enabled = m.copias < 99) { Icon(Icons.Default.Add, "Más copias") }
                }
                Opcion("Corte", m.corte, listOf(1 to "Cada etiqueta", 2 to "Al final", 0 to "Sin corte")) { m.corte = it }
            }
            Titulo("Mis etiquetas más usadas")
            Tarjeta {
                CabeceraDesplegable("Mis etiquetas más usadas (${m.guardadas.size})", mostrarGuardadas) { mostrarGuardadas = !mostrarGuardadas }
                if (mostrarGuardadas) {
                    if (m.guardadas.isEmpty()) {
                        Text("Pulsa ★ arriba para guardar una etiqueta aquí.", Modifier.padding(16.dp, 8.dp), style = MaterialTheme.typography.bodySmall, color = gris)
                    } else {
                        if (m.guardadas.size > 3) {
                            OutlinedTextField(
                                busqueda, { busqueda = it },
                                Modifier.fillMaxWidth().padding(horizontal = 16.dp, vertical = 6.dp),
                                placeholder = { Text("Buscar etiqueta guardada") },
                                leadingIcon = { Icon(Icons.Default.Search, null) },
                                singleLine = true,
                                shape = RoundedCornerShape(18.dp),
                            )
                        }
                        filtradas.forEachIndexed { i, g ->
                            Row(Modifier.fillMaxWidth().clickable { m.abrir(g) }.padding(16.dp, 10.dp), verticalAlignment = Alignment.CenterVertically) {
                                Column(Modifier.weight(1f)) {
                                    Text(g.texto.ifEmpty { if (g.incluirQR) "Código QR" else if (g.simbolo.isNotEmpty()) "Símbolo" else "Imagen" },
                                        style = MaterialTheme.typography.bodyLarge, maxLines = 2, overflow = TextOverflow.Ellipsis)
                                    Text("${formato(g.formato).nombre} · ${g.usos} impresas", style = MaterialTheme.typography.bodySmall, color = gris)
                                }
                                IconButton({ m.abrir(g) }) { Icon(Icons.Default.Edit, "Editar", tint = gris) }
                                IconButton({ m.duplicar(g) }) { Icon(Icons.Default.ContentCopy, "Duplicar", tint = gris) }
                                IconButton({ m.borrar(g.id) }) { Icon(Icons.Default.Delete, "Eliminar", tint = MaterialTheme.colorScheme.error) }
                            }
                            if (i < filtradas.lastIndex) HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                        }
                    }
                }
            }
            Titulo("Tamaños de etiqueta")
            Tarjeta {
                DesplegableFormatos("Formatos más usados", FORMATOS.filter { it.masUsada }, mostrarMasUsados, { mostrarMasUsados = !mostrarMasUsados }, e.formato, m.rollo) { m.elegirFormato(it.id) }
                HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
                DesplegableFormatos("Otros formatos de Brother", FORMATOS.filter { !it.masUsada }, mostrarOtros, { mostrarOtros = !mostrarOtros }, e.formato, m.rollo) { m.elegirFormato(it.id) }
            }
            Text("Versión ${BuildConfig.VERSION_NAME}", Modifier.padding(20.dp), style = MaterialTheme.typography.bodySmall, color = gris)
            Spacer(Modifier.height(16.dp))
        }
    }
}

@Composable
private fun CabeceraDesplegable(titulo: String, abierto: Boolean, alternar: () -> Unit) {
    Row(Modifier.fillMaxWidth().clickable(onClick = alternar).padding(16.dp, 14.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(titulo, Modifier.weight(1f), style = MaterialTheme.typography.titleSmall, color = MaterialTheme.colorScheme.primary)
        Icon(if (abierto) Icons.Default.ExpandLess else Icons.Default.ExpandMore, if (abierto) "Ocultar" else "Mostrar", tint = gris)
    }
}

@Composable
private fun ControlesImagen(
    b64: String?,
    posActual: PosicionGrafico,
    escActual: Float,
    elegir: () -> Unit,
    quitar: () -> Unit,
    pos: (PosicionGrafico) -> Unit,
    esc: (Float) -> Unit,
) {
    Column(Modifier.padding(horizontal = 16.dp, vertical = 6.dp)) {
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp), verticalAlignment = Alignment.CenterVertically) {
            OutlinedButton(elegir) {
                Icon(Icons.Default.Image, null)
                Spacer(Modifier.width(6.dp))
                Text(if (b64 == null) "Elegir imagen" else "Cambiar")
            }
            if (b64 != null) {
                IconButton(quitar) { Icon(Icons.Default.Delete, "Quitar imagen", tint = MaterialTheme.colorScheme.error) }
            }
        }
        if (b64 != null) ControlesPosicionTamano(posActual, escActual, pos, esc)
    }
}

@Composable
private fun ControlesQR(
    incluir: Boolean,
    contenido: String,
    posActual: PosicionGrafico,
    escActual: Float,
    toggle: (Boolean) -> Unit,
    texto: (String) -> Unit,
    pos: (PosicionGrafico) -> Unit,
    esc: (Float) -> Unit,
) {
    Interruptor("Incluir código QR", incluir, toggle)
    if (incluir) {
        Column(Modifier.padding(horizontal = 16.dp, vertical = 4.dp)) {
            OutlinedTextField(contenido, texto, Modifier.fillMaxWidth(), label = { Text("Contenido QR (vacío = usa el texto)") }, singleLine = true, shape = RoundedCornerShape(14.dp))
            ControlesPosicionTamano(posActual, escActual, pos, esc)
        }
    }
}

@Composable
private fun ControlesPosicionTamano(
    posActual: PosicionGrafico,
    escActual: Float,
    pos: (PosicionGrafico) -> Unit,
    esc: (Float) -> Unit,
) {
    Spacer(Modifier.height(6.dp))
    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
        listOf(
            PosicionGrafico.ABAJO to "Debajo",
            PosicionGrafico.ARRIBA to "Arriba",
            PosicionGrafico.IZQUIERDA to "Izq.",
            PosicionGrafico.DERECHA to "Der.",
        ).forEachIndexed { i, (p, nombre) ->
            SegmentedButton(posActual == p, { pos(p) }, SegmentedButtonDefaults.itemShape(i, 4), icon = {}) { Text(nombre, maxLines = 1) }
        }
    }
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text("Tamaño", style = MaterialTheme.typography.bodySmall, color = gris)
        Slider(escActual, esc, Modifier.weight(1f).padding(horizontal = 8.dp), valueRange = 0.35f..1.0f)
        Text("${(escActual * 100).roundToInt()}%", style = MaterialTheme.typography.bodySmall, color = gris)
    }
}

@Composable
private fun DesplegableFormatos(
    titulo: String,
    lista: List<Formato>,
    abierto: Boolean,
    alternar: () -> Unit,
    activoId: String,
    rollo: Formato?,
    elegir: (Formato) -> Unit,
) {
    CabeceraDesplegable(titulo, abierto, alternar)
    if (abierto) {
        lista.forEachIndexed { i, f ->
            Row(Modifier.fillMaxWidth().clickable { elegir(f) }.padding(16.dp, 12.dp), verticalAlignment = Alignment.CenterVertically) {
                Text(f.nombre, Modifier.weight(1f), style = MaterialTheme.typography.bodyLarge)
                if (f == rollo) Text("Puesto  ", color = Color(0xFF2BC48A), style = MaterialTheme.typography.bodyMedium)
                Text(when (f.tipo) { Tipo.CONTINUO -> "Rollo continuo"; Tipo.REDONDA -> "Redonda"; Tipo.TROQUELADA -> "Precortada" },
                    style = MaterialTheme.typography.bodyMedium, color = gris)
                if (f.id == activoId) {
                    Spacer(Modifier.width(8.dp))
                    Icon(Icons.Default.Check, "Seleccionado", tint = MaterialTheme.colorScheme.primary)
                }
            }
            if (i < lista.lastIndex) HorizontalDivider(Modifier.padding(start = 16.dp), color = MaterialTheme.colorScheme.outlineVariant.copy(alpha = 0.4f))
        }
    }
}
