import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

@main
struct EtiquetasApp: App {
    @StateObject private var impresora = Impresora()
    @StateObject private var guardadas = Guardadas()
    private var ap = Apariencia.shared
    var body: some Scene {
        WindowGroup {
            Inicio().environmentObject(impresora).environmentObject(guardadas)
                .tint(ap.acento)
                .preferredColorScheme(ap.modo.esquema)
                #if os(macOS)
                .frame(minWidth: 980, minHeight: 640)
                .containerBackground(for: .window) { FondoVivo() }
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                #endif
        }
        #if os(macOS)
        .handlesExternalEvents(matching: ["*"])
        #endif
    }
}

enum Herramienta: String, CaseIterable, Identifiable {
    case texto, marco, imagen, simbolo, qr
    var id: String { rawValue }
    var titulo: String {
        switch self {
        case .texto: "Texto"
        case .marco: "Marco"
        case .imagen: "Imagen"
        case .simbolo: "Símbolo"
        case .qr: "QR"
        }
    }
    var icono: String {
        switch self {
        case .texto: "textformat"
        case .marco: "rectangle"
        case .imagen: "photo"
        case .simbolo: "face.smiling"
        case .qr: "qrcode"
        }
    }
}

struct Inicio: View {
    @EnvironmentObject var impresora: Impresora
    @EnvironmentObject var guardadas: Guardadas
    @Environment(\.scenePhase) private var fase

    @State private var etiqueta = Etiqueta.nueva(Formato.todos[0])
    @State private var herramienta = Herramienta.texto
    @State private var copias = 1
    @State private var corte = 1            // 0 no, 1 cada etiqueta, 2 al final
    @State private var porLineas = false
    @State private var dibujo: Dibujo.Resultado?
    @State private var guardada = false
    @State private var busqueda = ""
    @State private var mostrarGuardadas = false
    @State private var mostrarMasUsados = false
    @State private var mostrarOtros = false
    @State private var mostrarEstilo = false
    @State private var mostrarMarco = false
    @State private var mostrarImagen = false
    @State private var mostrarSimbolo = false
    @State private var mostrarQR = false
    @State private var formatoManual = false
    @State private var desdeURL = false
    @State private var fotoItem: PhotosPickerItem?
    @State private var fotoItemTira2: PhotosPickerItem?
    @State private var eligiendoArchivo = false
    @State private var eligiendoArchivoTira2 = false
    @FocusState private var escribiendo: Bool

    private var formato: Formato { etiqueta.formatoEfectivo }
    private var esRollo12: Bool { (etiqueta.formato == "c12" || etiqueta.formato == "c12_ambas") && !etiqueta.vertical }
    private var hayTexto: Bool { !etiqueta.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var hayQRValido: Bool {
        etiqueta.incluirQR && (hayTexto || !etiqueta.textoQR.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    private var hayTira2: Bool {
        let t2 = !etiqueta.textoTira2.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let qr2 = etiqueta.incluirQRTira2 && (t2 || !etiqueta.textoQRTira2.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        return esRollo12 && (t2 || etiqueta.imagenTira2 != nil || qr2)
    }
    private var vacia: Bool {
        !hayTexto && etiqueta.imagenDatos == nil && !hayQRValido && etiqueta.simbolo.isEmpty && !hayTira2
    }
    private var lineasLote: [String] {
        etiqueta.texto.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
    private var modoLoteActivo: Bool { porLineas && lineasLote.count > 1 }
    private var textoBotonImprimir: String {
        modoLoteActivo ? "Imprimir \(lineasLote.count * copias) etiquetas" : "Imprimir"
    }
    private var filtradas: [Etiqueta] {
        let q = busqueda.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return guardadas.masUsadas }
        return guardadas.masUsadas.filter { $0.texto.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        navegacion
            .onChange(of: etiqueta) { _, _ in guardada = false }
            .task(id: etiqueta) { await actualizarVistaPrevia() }
            .onChange(of: fase, initial: true) { _, f in
                if f == .active { impresora.buscar() }
                else if f == .background { impresora.parar() }
            }
            .onOpenURL { url in abrirURL(url) }
            .onChange(of: impresora.nombre) { _, n in manejarCambioImpresora(n) }
            .onChange(of: impresora.rollo) { _, r in
                guard let r, !formatoManual, vacia else { return }
                etiqueta.formato = r.id
                etiqueta.vertical = r.apaisada
            }
            .onChange(of: fotoItem) { _, item in cargarFoto(item, tira2: false) }
            .fileImporter(isPresented: $eligiendoArchivo, allowedContentTypes: [.image]) { importarArchivo($0, tira2: false) }
            .onChange(of: fotoItemTira2) { _, item in cargarFoto(item, tira2: true) }
            .fileImporter(isPresented: $eligiendoArchivoTira2, allowedContentTypes: [.image]) { importarArchivo($0, tira2: true) }
    }

    @ViewBuilder
    private var navegacion: some View {
        #if os(macOS)
        NavigationSplitView {
            Form {
                seccionImpresora
                seccionFormatoBasico
                seccionImpresion
                seccionGuardadas
                seccionTamanos
                Section {
                    Text("Versión \(versionApp)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .navigationSplitViewColumnWidth(min: 250, ideal: 275, max: 320)
            .safeAreaInset(edge: .bottom) { barraImprimirFlotante.padding(12) }
        } detail: {
            HStack(alignment: .top, spacing: 16) {
                Form {
                    seccionTexto
                    if esRollo12 {
                        seccionTextoTira2
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
                .safeAreaInset(edge: .top) {
                    BarraHerramientasFlotante(herramienta: $herramienta)
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                }

                VStack(spacing: 12) {
                    Form {
                        inspectorActivo
                        if esRollo12 && (herramienta == .imagen || herramienta == .qr) {
                            seccionGraficosTira2
                        }
                    }
                    .formStyle(.grouped)
                    .scrollContentBackground(.hidden)

                    lienzoFlotante
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                }
                .frame(width: 340)
            }
            .navigationTitle("Etiquetas · \(formato.nombre)")
            .toolbar { barraSuperior }
        }
        #else
        NavigationStack {
            Form {
                seccionImpresora
                seccionTexto
                if esRollo12 {
                    seccionTextoTira2
                }
                Section("Vista previa") {
                    contenidoVistaPrevia
                }
                Section("Opciones de etiqueta") {
                    DisclosureGroup("Estilo de texto", isExpanded: $mostrarEstilo) {
                        controlesEstiloTexto
                    }
                    DisclosureGroup("Marco", isExpanded: $mostrarMarco) {
                        controlesMarco
                    }
                    DisclosureGroup(esRollo12 ? "Imagen · Tira 1 (12 mm)" : "Imagen", isExpanded: $mostrarImagen) {
                        controlesImagen(
                            foto: $fotoItem,
                            archivo: $eligiendoArchivo,
                            imagen: $etiqueta.imagenDatos,
                            posicion: $etiqueta.posicionGrafico,
                            escala: $etiqueta.escalaGrafico
                        )
                        if esRollo12 {
                            Divider()
                            Text("Tira 2 (14 mm)").font(.caption).foregroundStyle(.secondary)
                            controlesImagen(
                                foto: $fotoItemTira2,
                                archivo: $eligiendoArchivoTira2,
                                imagen: $etiqueta.imagenTira2,
                                posicion: $etiqueta.posicionTira2,
                                escala: $etiqueta.escalaTira2
                            )
                        }
                    }
                    DisclosureGroup("Símbolo", isExpanded: $mostrarSimbolo) {
                        controlesSimbolo
                    }
                    DisclosureGroup(esRollo12 ? "Código QR · Tira 1 (12 mm)" : "Código QR", isExpanded: $mostrarQR) {
                        controlesQR(
                            incluirQR: $etiqueta.incluirQR,
                            textoQR: $etiqueta.textoQR,
                            posicion: $etiqueta.posicionGrafico,
                            escala: $etiqueta.escalaGrafico
                        )
                        if esRollo12 {
                            Divider()
                            Text("Tira 2 (14 mm)").font(.caption).foregroundStyle(.secondary)
                            controlesQR(
                                incluirQR: $etiqueta.incluirQRTira2,
                                textoQR: $etiqueta.textoQRTira2,
                                posicion: $etiqueta.posicionTira2,
                                escala: $etiqueta.escalaTira2
                            )
                        }
                    }
                }
                seccionFormatoBasico
                seccionImpresion
                seccionGuardadas
                seccionTamanos
                Section {
                    Text("Versión \(versionApp)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .sobreFondoVivo()
            .navigationTitle("Etiquetas · \(formato.nombre)")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) { barraInferiorIOS }
            .toolbar { barraSuperior }
        }
        #endif
    }

    @ToolbarContentBuilder
    private var barraSuperior: some ToolbarContent {
        ToolbarItemGroup(placement: .automatic) {
            MenuTema()
            Button("Nueva", systemImage: "plus") { nueva() }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(guardada ? "Guardada" : "Guardar", systemImage: guardada ? "star.fill" : "star") {
                guardadas.guardar(etiqueta)
                guardada = true
                mostrarGuardadas = true
            }
            .disabled(vacia || guardada)
        }
        #if os(iOS)
        ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("Listo") { escribiendo = false } }
        #endif
    }

    @ViewBuilder
    private var inspectorActivo: some View {
        switch herramienta {
        case .texto:
            seccionFormatoEstilo
        case .marco:
            seccionMarco
        case .imagen:
            seccionImagen(
                titulo: esRollo12 ? "Imagen · Tira 1 (12 mm)" : "Imagen",
                foto: $fotoItem,
                archivo: $eligiendoArchivo,
                imagen: $etiqueta.imagenDatos,
                posicion: $etiqueta.posicionGrafico,
                escala: $etiqueta.escalaGrafico
            )
        case .simbolo:
            seccionSimbolo
        case .qr:
            seccionQR(
                titulo: esRollo12 ? "Código QR · Tira 1 (12 mm)" : "Código QR",
                incluirQR: $etiqueta.incluirQR,
                textoQR: $etiqueta.textoQR,
                posicion: $etiqueta.posicionGrafico,
                escala: $etiqueta.escalaGrafico
            )
        }
    }

    private var versionApp: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    private var seccionImpresora: some View {
        Section("Impresora") {
            LabeledContent(impresora.nombre ?? "Brother QL-570") {
                Image(systemName: impresora.nombre == nil ? "wifi.slash" : "checkmark.circle.fill")
                    .foregroundStyle(impresora.nombre == nil ? Color.secondary : Color.green)
                    .accessibilityLabel(impresora.nombre == nil ? "No encontrada" : "Encontrada")
            }
            Text(impresora.mensaje)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("Detectar rollo", systemImage: "dot.radiowaves.left.and.right") {
                Task { await impresora.detectar() }
            }
            .disabled(impresora.nombre == nil || impresora.ocupada)
        }
    }

    @ViewBuilder
    private var contenidoVistaPrevia: some View {
        if let d = dibujo {
            VStack(spacing: 8) {
                d.swiftUIImage.resizable().scaledToFit()
                    .clipShape(forma)
                    .overlay(forma.stroke(.gray.opacity(0.45)))
                    .frame(maxWidth: .infinity, maxHeight: 130)
                    .accessibilityLabel("Vista previa: \(etiqueta.texto)")
                Text(medida(d)).font(.caption).foregroundStyle(.secondary)
                if !d.cabe { Text("El texto no cabe en esta etiqueta.").font(.caption).foregroundStyle(.red) }
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var lienzoFlotante: some View {
        if dibujo != nil {
            VStack(spacing: 6) {
                Text("VISTA PREVIA")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                contenidoVistaPrevia
            }
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private var seccionTexto: some View {
        Section(esRollo12 ? "Texto · 12 mm (tira 1)" : "Texto") {
            TextField("Escribe la etiqueta", text: $etiqueta.texto, axis: .vertical)
                .lineLimit(2...6)
                .focused($escribiendo)
        }
    }

    private var seccionTextoTira2: some View {
        Section("Texto · Tira 2 (14 mm)") {
            TextField("Escribe en la tira de 14 mm", text: $etiqueta.textoTira2, axis: .vertical)
                .lineLimit(2...6)
                .focused($escribiendo)
        }
    }

    private var seccionMarco: some View {
        Section("Marco") {
            controlesMarco
        }
    }

    @ViewBuilder
    private var controlesMarco: some View {
        if formato.tipo == .redonda {
            Text("Las etiquetas redondas no llevan marco.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(Etiqueta.Marco.allCases, id: \.self) { m in
                    let sel = etiqueta.marco == m
                    Button {
                        withAnimation(.bouncy(duration: 0.3)) { etiqueta.marco = m }
                    } label: {
                        Text(m.nombre)
                            .font(.subheadline.weight(sel ? .semibold : .medium))
                            .foregroundStyle(sel ? Color.white : Color.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                Capsule().fill(sel ? AnyShapeStyle(Apariencia.shared.acento) : AnyShapeStyle(Color.primary.opacity(0.08)))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var seccionSimbolo: some View {
        Section {
            controlesSimbolo
        } header: {
            HStack {
                Text("Símbolo")
                Spacer()
                if !etiqueta.simbolo.isEmpty {
                    Button("Quitar") { etiqueta.simbolo = "" }.font(.caption)
                }
            }
        }
    }

    @ViewBuilder
    private var controlesSimbolo: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 6), spacing: 8) {
            ForEach(Etiqueta.simbolosDisponibles, id: \.self) { s in
                let sel = etiqueta.simbolo == s
                Button {
                    withAnimation(.bouncy(duration: 0.3)) { etiqueta.simbolo = sel ? "" : s }
                } label: {
                    Image(systemName: s)
                        .font(.title3)
                        .foregroundStyle(sel ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(sel ? AnyShapeStyle(Apariencia.shared.acento) : AnyShapeStyle(Color.primary.opacity(0.08)))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 4)
        if !etiqueta.simbolo.isEmpty {
            controlesPosicionTamano(posicion: $etiqueta.posicionGrafico, escala: $etiqueta.escalaGrafico)
        }
    }

    private func seccionImagen(
        titulo: String,
        foto: Binding<PhotosPickerItem?>,
        archivo: Binding<Bool>,
        imagen: Binding<Data?>,
        posicion: Binding<Etiqueta.PosicionGrafico>,
        escala: Binding<Double>
    ) -> some View {
        Section(titulo) {
            controlesImagen(foto: foto, archivo: archivo, imagen: imagen, posicion: posicion, escala: escala)
        }
    }

    @ViewBuilder
    private func controlesImagen(
        foto: Binding<PhotosPickerItem?>,
        archivo: Binding<Bool>,
        imagen: Binding<Data?>,
        posicion: Binding<Etiqueta.PosicionGrafico>,
        escala: Binding<Double>
    ) -> some View {
        HStack(spacing: 10) {
            PhotosPicker(selection: foto, matching: .images) {
                Label(imagen.wrappedValue == nil ? "Elegir foto" : "Cambiar", systemImage: "photo")
            }
            .buttonStyle(.bordered)
            Button("Archivo", systemImage: "folder") { archivo.wrappedValue = true }
                .buttonStyle(.bordered)
            Spacer()
            if imagen.wrappedValue != nil {
                Button(role: .destructive) { imagen.wrappedValue = nil } label: {
                    Image(systemName: "trash")
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Quitar imagen")
            }
        }
        if imagen.wrappedValue != nil {
            controlesPosicionTamano(posicion: posicion, escala: escala)
        }
    }

    private func seccionQR(
        titulo: String,
        incluirQR: Binding<Bool>,
        textoQR: Binding<String>,
        posicion: Binding<Etiqueta.PosicionGrafico>,
        escala: Binding<Double>
    ) -> some View {
        Section(titulo) {
            controlesQR(incluirQR: incluirQR, textoQR: textoQR, posicion: posicion, escala: escala)
        }
    }

    @ViewBuilder
    private func controlesQR(
        incluirQR: Binding<Bool>,
        textoQR: Binding<String>,
        posicion: Binding<Etiqueta.PosicionGrafico>,
        escala: Binding<Double>
    ) -> some View {
        Toggle("Incluir código QR", isOn: incluirQR)
        if incluirQR.wrappedValue {
            TextField("Contenido QR (vacío = usa el texto)", text: textoQR)
                #if os(iOS)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                #endif
                .focused($escribiendo)
            controlesPosicionTamano(posicion: posicion, escala: escala)
        }
    }

    @ViewBuilder
    private var seccionGraficosTira2: some View {
        seccionImagen(
            titulo: "Imagen · Tira 2 (14 mm)",
            foto: $fotoItemTira2,
            archivo: $eligiendoArchivoTira2,
            imagen: $etiqueta.imagenTira2,
            posicion: $etiqueta.posicionTira2,
            escala: $etiqueta.escalaTira2
        )
        seccionQR(
            titulo: "Código QR · Tira 2 (14 mm)",
            incluirQR: $etiqueta.incluirQRTira2,
            textoQR: $etiqueta.textoQRTira2,
            posicion: $etiqueta.posicionTira2,
            escala: $etiqueta.escalaTira2
        )
    }

    @ViewBuilder
    private func controlesPosicionTamano(
        posicion: Binding<Etiqueta.PosicionGrafico>,
        escala: Binding<Double>
    ) -> some View {
        Picker("Posición", selection: posicion) {
            Image(systemName: "arrow.down.square").accessibilityLabel("Debajo").help("Debajo").tag(Etiqueta.PosicionGrafico.abajo)
            Image(systemName: "arrow.up.square").accessibilityLabel("Arriba").help("Arriba").tag(Etiqueta.PosicionGrafico.arriba)
            Image(systemName: "arrow.left.square").accessibilityLabel("Izquierda").help("Izquierda").tag(Etiqueta.PosicionGrafico.izquierda)
            Image(systemName: "arrow.right.square").accessibilityLabel("Derecha").help("Derecha").tag(Etiqueta.PosicionGrafico.derecha)
        }
        .pickerStyle(.segmented)
        HStack {
            Text("Tamaño")
            Slider(value: escala, in: 0.35...1.0, step: 0.05)
            Text("\(Int(escala.wrappedValue * 100))%")
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private var seccionFormatoBasico: some View {
        Section("Formato") {
            Picker("Etiqueta", selection: Binding(
                get: { etiqueta.formato },
                set: { id in
                    formatoManual = true
                    etiqueta.formato = id
                    etiqueta.vertical = Formato.con(id: id).apaisada
                }
            )) {
                ForEach(Formato.todos) { Text($0.nombre).tag($0.id) }
            }
            if formato.tipo != .redonda && etiqueta.formato != "c12_ambas" {
                Toggle("Texto a lo ancho del rollo", isOn: $etiqueta.vertical)
            }
        }
    }

    private var seccionFormatoEstilo: some View {
        Section("Estilo de texto") {
            controlesEstiloTexto
        }
    }

    @ViewBuilder
    private var controlesEstiloTexto: some View {
        Picker("Tamaño", selection: $etiqueta.tamano) {
            Text("Automático").tag(0.0)
            ForEach([24.0, 32, 40, 48, 64, 80, 100, 130, 170, 220, 300], id: \.self) { Text("\(Int($0))").tag($0) }
        }
        Toggle("Negrita", isOn: $etiqueta.negrita)
        Picker("Alineación", selection: $etiqueta.alineacion) {
            Image(systemName: "text.alignleft").accessibilityLabel("Izquierda").tag(Etiqueta.Alineacion.izquierda)
            Image(systemName: "text.aligncenter").accessibilityLabel("Centro").tag(Etiqueta.Alineacion.centro)
            Image(systemName: "text.alignright").accessibilityLabel("Derecha").tag(Etiqueta.Alineacion.derecha)
        }.pickerStyle(.segmented)
    }

    private var seccionImpresion: some View {
        Section("Impresión") {
            if lineasLote.count > 1 {
                Toggle("Imprimir cada línea por separado (\(lineasLote.count))", isOn: $porLineas)
            }
            Stepper("Copias: \(copias)", value: $copias, in: 1...99)
            Picker("Corte", selection: $corte) {
                Text("Cada etiqueta").tag(1)
                Text("Al final").tag(2)
                Text("Sin corte").tag(0)
            }
        }
    }

    private var seccionGuardadas: some View {
        Section {
            DisclosureGroup("Mis etiquetas más usadas (\(guardadas.lista.count))", isExpanded: $mostrarGuardadas) {
                if guardadas.lista.isEmpty {
                    Text("Pulsa ★ arriba para guardar una etiqueta aquí.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    if guardadas.lista.count > 3 {
                        TextField("Buscar etiqueta guardada", text: $busqueda)
                    }
                    let items = filtradas
                    ForEach(items) { e in
                        HStack(spacing: 8) {
                            Button { cargar(e) } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.texto.isEmpty ? (e.incluirQR ? "Código QR" : (e.simbolo.isEmpty ? "Imagen" : "Símbolo")) : e.texto)
                                        .lineLimit(2)
                                        .foregroundStyle(.primary)
                                    Text("\(Formato.con(id: e.formato).nombre) · \(e.usos) impresas")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                            if e.id == etiqueta.id {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.tint)
                                    .help("Editando esta etiqueta")
                            }
                            Button { cargar(e) } label: {
                                Image(systemName: "pencil")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Editar")
                            .accessibilityLabel("Editar")
                            Button { duplicar(e) } label: {
                                Image(systemName: "doc.on.doc")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .help("Duplicar")
                            .accessibilityLabel("Duplicar")
                            Button(role: .destructive) {
                                withAnimation(.bouncy(duration: 0.25)) {
                                    guardadas.borrar(e)
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.borderless)
                            .help("Eliminar")
                            .accessibilityLabel("Eliminar")
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button("Eliminar", systemImage: "trash", role: .destructive) {
                                guardadas.borrar(e)
                            }
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            Button("Duplicar", systemImage: "doc.on.doc") { duplicar(e) }.tint(.blue)
                        }
                        .contextMenu {
                            Button("Editar", systemImage: "pencil") { cargar(e) }
                            Button("Duplicar", systemImage: "doc.on.doc") { duplicar(e) }
                            Button("Eliminar", systemImage: "trash", role: .destructive) { guardadas.borrar(e) }
                        }
                    }
                    .onDelete { s in let l = items; s.map { l[$0] }.forEach(guardadas.borrar) }
                }
            }
        }
    }

    private var seccionTamanos: some View {
        Section("Tamaños de etiqueta") {
            desplegableFormatos("Formatos más usados", Formato.todos.filter(\.masUsada), expandido: $mostrarMasUsados)
            desplegableFormatos("Otros formatos de Brother", Formato.todos.filter { !$0.masUsada }, expandido: $mostrarOtros)
        }
    }

    private func desplegableFormatos(_ titulo: String, _ l: [Formato], expandido: Binding<Bool>) -> some View {
        DisclosureGroup(titulo, isExpanded: expandido) {
            ForEach(l) { f in
                Button {
                    formatoManual = true
                    etiqueta.formato = f.id
                    etiqueta.vertical = f.apaisada
                } label: {
                    HStack {
                        Text(f.nombre).foregroundStyle(.primary)
                        Spacer()
                        if f == impresora.rollo { Text("Puesto").font(.caption).foregroundStyle(.green) }
                        Text(f.tipo == .continuo ? "Continuo" : f.tipo == .redonda ? "Redonda" : "Precortada")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if f.id == etiqueta.formato {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                }
            }
        }
    }

    private var barraImprimirFlotante: some View {
        VStack(spacing: 6) {
            Text(impresora.mensaje).font(.footnote).foregroundStyle(.secondary)
            Button { imprimir() } label: {
                HStack {
                    if impresora.ocupada { ProgressView() } else { Image(systemName: "printer") }
                    Text(textoBotonImprimir)
                }
                .frame(maxWidth: .infinity)
            }
            .botonVidrio(principal: true)
            .disabled(vacia || impresora.ocupada || impresora.nombre == nil || dibujo?.cabe != true)
        }
        .padding(12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var barraInferiorIOS: some View {
        barraImprimirFlotante
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
    }

    private func actualizarVistaPrevia() async {
        let e = etiqueta
        if dibujo != nil {
            try? await Task.sleep(for: .milliseconds(55))
            guard !Task.isCancelled else { return }
        }
        #if os(iOS)
        let res = await Task.detached(priority: .userInitiated) {
            Dibujo.generar(e, incluirMapa: false)
        }.value
        #else
        let res = Dibujo.generar(e, incluirMapa: false)
        #endif
        guard !Task.isCancelled else { return }
        dibujo = res
    }

    private func manejarCambioImpresora(_ n: String?) {
        guard n != nil, desdeURL, impresora.rollo == nil, !impresora.ocupada else { return }
        Task {
            if let r = await impresora.detectar(), !formatoManual {
                etiqueta.formato = r.id
                etiqueta.vertical = r.apaisada
            }
            desdeURL = false
        }
    }

    private func cargarFoto(_ item: PhotosPickerItem?, tira2: Bool) {
        guard let item else { return }
        Task {
            if let raw = try? await item.loadTransferable(type: Data.self) {
                let norm = await Task.detached(priority: .userInitiated) { Etiqueta.normalizarImagen(raw) }.value
                if let norm {
                    if tira2 { etiqueta.imagenTira2 = norm } else { etiqueta.imagenDatos = norm }
                }
            }
            if tira2 { fotoItemTira2 = nil } else { fotoItem = nil }
        }
    }

    private func importarArchivo(_ res: Result<URL, Error>, tira2: Bool) {
        guard case .success(let url) = res else { return }
        Task {
            let norm = await Task.detached(priority: .userInitiated) {
                let acceso = url.startAccessingSecurityScopedResource()
                defer { if acceso { url.stopAccessingSecurityScopedResource() } }
                guard let raw = try? Data(contentsOf: url) else { return nil as Data? }
                return Etiqueta.normalizarImagen(raw)
            }.value
            if let norm {
                if tira2 { etiqueta.imagenTira2 = norm } else { etiqueta.imagenDatos = norm }
            }
        }
    }

    private func nueva() {
        desdeURL = false
        formatoManual = false
        porLineas = false
        copias = 1
        corte = 1
        withAnimation(.bouncy(duration: 0.3)) {
            etiqueta = .nueva(impresora.rollo ?? Formato.todos[0])
        }
    }

    private func cargar(_ e: Etiqueta) {
        desdeURL = false
        formatoManual = true
        porLineas = false
        withAnimation(.bouncy(duration: 0.3)) { etiqueta = e }
    }

    private func duplicar(_ e: Etiqueta) {
        var copia = e
        copia.id = UUID()
        copia.usos = 0
        copia.modificada = Date()
        desdeURL = false
        formatoManual = true
        porLineas = false
        withAnimation(.bouncy(duration: 0.3)) { etiqueta = copia }
    }

    private func abrirURL(_ url: URL) {
        guard url.scheme?.lowercased() == "etiquetas" else { return }
        let comp = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let rutaTexto = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let bruto = comp?.queryItems?.first(where: { $0.name == "texto" })?.value
            ?? (rutaTexto.isEmpty ? (url.host ?? "") : rutaTexto)
        let limpio = String(bruto.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500))
        guard !limpio.isEmpty else { return }
        var nueva = Etiqueta.nueva(impresora.rollo ?? Formato.todos[0])
        nueva.texto = limpio
        desdeURL = impresora.rollo == nil
        formatoManual = false
        porLineas = false
        etiqueta = nueva
    }

    private var forma: AnyShape { formato.tipo == .redonda ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 6, style: .continuous)) }

    private func medida(_ d: Dibujo.Resultado) -> String {
        if formato.id == "c12_ambas" {
            return String(format: "12 + 14 mm × %.0f mm", Double(d.altoPuntos) * 25.4 / 300 + 6)
        }
        if formato.tipo == .continuo {
            return String(format: "%d mm × %.0f mm", formato.anchoMM, Double(d.altoPuntos) * 25.4 / 300 + 6)
        }
        return "\(formato.anchoMM) mm × \(formato.largoMM) mm"
    }

    private func imprimir() {
        escribiendo = false
        let (e, n, fmt) = (etiqueta, copias, formato)
        let corteSel = corte
        let esLote = modoLoteActivo
        let lineas = esLote ? lineasLote : []
        Task {
            let resTrabajo: Result<[Mapa], Fallo> = await Task.detached(priority: .userInitiated) {
                if esLote {
                    var lista: [Mapa] = []
                    for linea in lineas {
                        var item = e
                        item.texto = linea
                        let res = Dibujo.generar(item, incluirMapa: true)
                        guard res.cabe, let m = res.mapa else {
                            return .failure(Fallo(texto: "La línea «\(linea.prefix(20))» no cabe en \(fmt.nombre)."))
                        }
                        lista += Array(repeating: m, count: n)
                    }
                    return .success(lista)
                } else {
                    let res = Dibujo.generar(e, incluirMapa: true)
                    guard res.cabe, let m = res.mapa else {
                        return .failure(Fallo(texto: "No se pudo generar la etiqueta para imprimir."))
                    }
                    return .success(Array(repeating: m, count: n))
                }
            }.value
            switch resTrabajo {
            case .failure(let err):
                impresora.mensaje = err.texto
            case .success(let mapas):
                let total = mapas.count
                let cortarCada = corteSel == 0 ? 0 : corteSel == 1 ? 1 : total
                if await impresora.imprimirLote(fmt, mapas, cortarCada: cortarCada) {
                    guardadas.contar(e, total)
                }
            }
        }
    }
}

/// Dock flotante Liquid Glass con morfismo fluido (`glassEffectID`), resorte y arrastre continuo.
struct BarraHerramientasFlotante: View {
    @Binding var herramienta: Herramienta
    @Namespace private var animacionDock
    @State private var anchoTotal: CGFloat = 0
    @State private var direccionEstiramiento: CGFloat = 0
    @State private var tareaEstiramiento: Task<Void, Never>?

    var body: some View {
        let items = Herramienta.allCases
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, h in
                let activa = herramienta == h
                Button {
                    cambiar(a: h, indiceDestino: index)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: h.icono)
                            .symbolVariant(activa ? .fill : .none)
                            .font(.system(size: 16, weight: activa ? .semibold : .regular))
                            .scaleEffect(activa ? 1.12 : 1.0)
                            .animation(.bouncy(duration: 0.32), value: activa)
                        Text(h.titulo)
                            .font(.system(size: 10, weight: activa ? .semibold : .regular))
                    }
                    .foregroundStyle(activa ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                    .frame(minWidth: 64, minHeight: 44)
                    .background {
                        if activa {
                            Capsule()
                                .fill(Apariencia.shared.acento.opacity(0.20))
                                .overlay(Capsule().strokeBorder(Apariencia.shared.acento.opacity(0.35), lineWidth: 0.75))
                                .scaleEffect(x: direccionEstiramiento != 0 ? 1.2 : 1.0, y: 1.0)
                                .matchedGeometryEffect(id: "indicadorActivo", in: animacionDock)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(h.titulo)
                .accessibilityAddTraits(activa ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { anchoTotal = geo.size.width }
                    .onChange(of: geo.size.width) { _, nueva in anchoTotal = nueva }
            }
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { valor in
                    guard anchoTotal > 0 else { return }
                    let paso = anchoTotal / CGFloat(items.count)
                    let indice = Int(valor.location.x / paso)
                    let clamped = max(0, min(items.count - 1, indice))
                    let nueva = items[clamped]
                    if herramienta != nueva {
                        tareaEstiramiento?.cancel()
                        let actualIdx = items.firstIndex(of: herramienta) ?? 0
                        direccionEstiramiento = clamped > actualIdx ? 1 : -1
                        withAnimation(.bouncy(duration: 0.32)) {
                            herramienta = nueva
                        }
                    }
                }
                .onEnded { _ in
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        direccionEstiramiento = 0
                    }
                }
        )
        .glassEffect(.regular, in: .capsule)
        #if os(iOS)
        .sensoryFeedback(.selection, trigger: herramienta)
        #endif
    }

    private func cambiar(a nueva: Herramienta, indiceDestino: Int) {
        guard herramienta != nueva else { return }
        let items = Herramienta.allCases
        let actualIdx = items.firstIndex(of: herramienta) ?? 0
        direccionEstiramiento = indiceDestino > actualIdx ? 1 : -1
        withAnimation(.bouncy(duration: 0.34)) {
            herramienta = nueva
        }
        tareaEstiramiento?.cancel()
        tareaEstiramiento = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.25, dampingFraction: 0.7)) {
                direccionEstiramiento = 0
            }
        }
    }
}

#Preview {
    Inicio()
        .environmentObject(Impresora())
        .environmentObject(Guardadas())
}
