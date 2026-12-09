#if canImport(UIKit)
import UIKit
typealias ImagenNativa = UIImage
typealias FuenteNativa = UIFont
typealias ColorNativo = UIColor
#elseif canImport(AppKit)
import AppKit
typealias ImagenNativa = NSImage
typealias FuenteNativa = NSFont
typealias ColorNativo = NSColor
#endif
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

nonisolated struct Etiqueta: Codable, Identifiable, Hashable, Sendable {
    nonisolated enum Alineacion: String, Codable, CaseIterable, Sendable { case izquierda, centro, derecha }
    nonisolated enum PosicionGrafico: String, Codable, CaseIterable, Sendable { case abajo, arriba, izquierda, derecha }
    nonisolated enum Marco: String, Codable, CaseIterable, Sendable {
        case ninguno, simple, redondeado, doble, punteado
        var nombre: String {
            switch self {
            case .ninguno: "Sin marco"
            case .simple: "Simple"
            case .redondeado: "Redondeado"
            case .doble: "Doble"
            case .punteado: "Punteado"
            }
        }
    }
    var id = UUID()
    var texto = ""
    var formato = "c12"
    var tamano = 0.0            // puntos de impresión; 0 = el mayor que quepa
    var negrita = true
    var alineacion = Alineacion.centro
    var vertical = false        // texto a lo ancho del rollo
    var marco = Marco.ninguno
    var simbolo = ""            // SF Symbol opcional
    var imagenDatos: Data? = nil
    var incluirQR = false
    var textoQR = ""
    var posicionGrafico = PosicionGrafico.abajo
    var escalaGrafico = 1.0     // 0.35 ... 1.0
    var textoTira2 = ""
    var imagenTira2: Data? = nil
    var incluirQRTira2 = false
    var textoQRTira2 = ""
    var posicionTira2 = PosicionGrafico.abajo
    var escalaTira2 = 1.0
    var usos = 0
    var modificada = Date()

    static let simbolosDisponibles = [
        "folder.fill", "doc.text.fill", "scale.3d", "building.2.fill",
        "briefcase.fill", "archivebox.fill", "tag.fill", "paperclip",
        "phone.fill", "envelope.fill", "person.fill", "house.fill",
        "star.fill", "heart.fill", "exclamationmark.triangle.fill", "checkmark.seal.fill",
        "lock.fill", "key.fill", "calendar", "clock.fill",
        "printer.fill", "face.smiling", "cart.fill", "car.fill"
    ]

    enum CodingKeys: String, CodingKey {
        case id, texto, formato, tamano, negrita, alineacion, vertical, marco, simbolo, imagenDatos, incluirQR, textoQR, posicionGrafico, escalaGrafico
        case textoTira2, imagenTira2, incluirQRTira2, textoQRTira2, posicionTira2, escalaTira2, usos, modificada
    }

    init(
        id: UUID = UUID(), texto: String = "", formato: String = "c12", tamano: Double = 0.0,
        negrita: Bool = true, alineacion: Alineacion = .centro, vertical: Bool = false,
        marco: Marco = .ninguno, simbolo: String = "",
        imagenDatos: Data? = nil, incluirQR: Bool = false, textoQR: String = "",
        posicionGrafico: PosicionGrafico = .abajo, escalaGrafico: Double = 1.0,
        textoTira2: String = "", imagenTira2: Data? = nil, incluirQRTira2: Bool = false,
        textoQRTira2: String = "", posicionTira2: PosicionGrafico = .abajo, escalaTira2: Double = 1.0,
        usos: Int = 0, modificada: Date = Date()
    ) {
        self.id = id; self.texto = texto; self.formato = formato; self.tamano = tamano
        self.negrita = negrita; self.alineacion = alineacion; self.vertical = vertical
        self.marco = marco; self.simbolo = simbolo
        self.imagenDatos = imagenDatos; self.incluirQR = incluirQR; self.textoQR = textoQR
        self.posicionGrafico = posicionGrafico; self.escalaGrafico = escalaGrafico
        self.textoTira2 = textoTira2; self.imagenTira2 = imagenTira2; self.incluirQRTira2 = incluirQRTira2
        self.textoQRTira2 = textoQRTira2; self.posicionTira2 = posicionTira2; self.escalaTira2 = escalaTira2
        self.usos = usos; self.modificada = modificada
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        texto = try c.decodeIfPresent(String.self, forKey: .texto) ?? ""
        formato = try c.decodeIfPresent(String.self, forKey: .formato) ?? "c12"
        tamano = try c.decodeIfPresent(Double.self, forKey: .tamano) ?? 0.0
        negrita = try c.decodeIfPresent(Bool.self, forKey: .negrita) ?? true
        alineacion = try c.decodeIfPresent(Alineacion.self, forKey: .alineacion) ?? .centro
        vertical = try c.decodeIfPresent(Bool.self, forKey: .vertical) ?? false
        marco = try c.decodeIfPresent(Marco.self, forKey: .marco) ?? .ninguno
        simbolo = try c.decodeIfPresent(String.self, forKey: .simbolo) ?? ""
        imagenDatos = try c.decodeIfPresent(Data.self, forKey: .imagenDatos)
        incluirQR = try c.decodeIfPresent(Bool.self, forKey: .incluirQR) ?? false
        textoQR = try c.decodeIfPresent(String.self, forKey: .textoQR) ?? ""
        posicionGrafico = try c.decodeIfPresent(PosicionGrafico.self, forKey: .posicionGrafico) ?? .abajo
        escalaGrafico = try c.decodeIfPresent(Double.self, forKey: .escalaGrafico) ?? 1.0
        textoTira2 = try c.decodeIfPresent(String.self, forKey: .textoTira2) ?? ""
        imagenTira2 = try c.decodeIfPresent(Data.self, forKey: .imagenTira2)
        incluirQRTira2 = try c.decodeIfPresent(Bool.self, forKey: .incluirQRTira2) ?? false
        textoQRTira2 = try c.decodeIfPresent(String.self, forKey: .textoQRTira2) ?? ""
        posicionTira2 = try c.decodeIfPresent(PosicionGrafico.self, forKey: .posicionTira2) ?? .abajo
        escalaTira2 = try c.decodeIfPresent(Double.self, forKey: .escalaTira2) ?? 1.0
        usos = try c.decodeIfPresent(Int.self, forKey: .usos) ?? 0
        modificada = try c.decodeIfPresent(Date.self, forKey: .modificada) ?? Date()
    }

    static func nueva(_ f: Formato) -> Etiqueta { Etiqueta(formato: f.id, vertical: f.apaisada) }

    /// Si el formato es 12 mm horizontal y hay contenido en la tira 2 (14 mm), usa el ancho combinado (263 pt).
    var formatoEfectivo: Formato {
        let base = Formato.con(id: formato)
        if (base.id == "c12" || base.id == "c12_ambas") && vertical {
            return Formato.con(id: "c12")
        }
        let hay2 = !textoTira2.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || imagenTira2 != nil
            || (incluirQRTira2 && !textoQRTira2.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if base.id == "c12" && !vertical && hay2 {
            return Formato.con(id: "c12_ambas")
        }
        return base
    }

    /// Reduce la imagen adjunta a máx. 720 px para no saturar UserDefaults.
    static func normalizarImagen(_ data: Data) -> Data? {
        guard let cg = Dibujo.decodificarCG(data) else { return nil }
        let maxLado: CGFloat = 720
        let (w, h) = (CGFloat(cg.width), CGFloat(cg.height))
        let esc = min(1, maxLado / max(w, h))
        let destino = CGSize(width: max(1, round(w * esc)), height: max(1, round(h * esc)))
        let img = Dibujo.renderizar(destino) { ctx in
            Dibujo.dibujarCG(cg, en: CGRect(origin: .zero, size: destino), ctx: ctx, nitido: false)
        }
        #if canImport(UIKit)
        return img.pngData()
        #elseif canImport(AppKit)
        guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
        #endif
    }
}

nonisolated enum Dibujo {
    struct Resultado {
        let imagen: ImagenNativa
        let mapa: Mapa?
        let altoPuntos: Int
        let cabe: Bool

        var swiftUIImage: Image {
            #if canImport(UIKit)
            Image(uiImage: imagen)
            #elseif canImport(AppKit)
            Image(nsImage: imagen)
            #endif
        }
    }

    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private static func atributos(_ e: Etiqueta, _ pt: CGFloat) -> [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.alignment = e.alineacion == .izquierda ? .left : e.alineacion == .centro ? .center : .right
        return [.font: FuenteNativa.systemFont(ofSize: pt, weight: e.negrita ? .bold : .regular), .paragraphStyle: p, .foregroundColor: ColorNativo.black]
    }

    private static func medir(_ t: String, _ a: [NSAttributedString.Key: Any], _ ancho: CGFloat) -> CGSize {
        let r = (t as NSString).boundingRect(with: CGSize(width: ancho, height: .greatestFiniteMagnitude),
                                             options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: a, context: nil)
        return CGSize(width: ceil(r.width), height: ceil(r.height))
    }

    /// Cabe sin partir palabras.
    private static func entra(_ t: String, _ e: Etiqueta, _ pt: CGFloat, _ caja: CGSize) -> Bool {
        let a = atributos(e, pt)
        let m = medir(t, a, caja.width)
        guard m.height <= caja.height, m.width <= caja.width else { return false }
        return t.split(whereSeparator: \.isWhitespace).allSatisfy { medir(String($0), a, .greatestFiniteMagnitude).width <= caja.width }
    }

    static func decodificarCG(_ data: Data) -> CGImage? {
        #if canImport(UIKit)
        guard let img = UIImage(data: data) else { return nil }
        if img.imageOrientation == .up, let cg = img.cgImage { return cg }
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let upright = UIGraphicsImageRenderer(size: img.size, format: fmt).image { _ in
            img.draw(in: CGRect(origin: .zero, size: img.size))
        }
        return upright.cgImage
        #elseif canImport(AppKit)
        guard let img = NSImage(data: data) else { return nil }
        var rect = CGRect(origin: .zero, size: img.size)
        return img.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        #endif
    }

    private static func generarQR(_ texto: String) -> CGImage? {
        let limpio = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty, let datos = limpio.data(using: .utf8) else { return nil }
        let filtro = CIFilter.qrCodeGenerator()
        filtro.setValue(datos, forKey: "inputMessage")
        filtro.setValue("M", forKey: "inputCorrectionLevel")
        guard let ci = filtro.outputImage else { return nil }
        return ciContext.createCGImage(ci, from: ci.extent)
    }

    private static func simboloCG(_ nombre: String) -> CGImage? {
        guard !nombre.isEmpty else { return nil }
        #if canImport(UIKit)
        let cfg = UIImage.SymbolConfiguration(pointSize: 160, weight: .regular)
        guard let img = UIImage(systemName: nombre, withConfiguration: cfg)?.withTintColor(.black, renderingMode: .alwaysOriginal) else { return nil }
        let sz = img.size
        let render = renderizar(sz) { _ in img.draw(in: CGRect(origin: .zero, size: sz)) }
        return render.cgImage
        #elseif canImport(AppKit)
        let cfg = NSImage.SymbolConfiguration(pointSize: 160, weight: .regular)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.black]))
        guard let base = NSImage(systemSymbolName: nombre, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else { return nil }
        let sz = CGSize(width: max(1, ceil(base.size.width)), height: max(1, ceil(base.size.height)))
        let render = renderizar(sz) { _ in
            base.draw(in: CGRect(origin: .zero, size: sz), from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
        return cgDe(render)
        #endif
    }

    private static func dibujarMarco(_ m: Etiqueta.Marco, en lienzo: CGSize, ctx: CGContext) {
        guard m != .ninguno else { return }
        let rect = CGRect(origin: .zero, size: lienzo).insetBy(dx: 4, dy: 4)
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(gray: 0, alpha: 1))
        switch m {
        case .ninguno: break
        case .simple:
            ctx.setLineWidth(3)
            ctx.stroke(rect)
        case .redondeado:
            ctx.setLineWidth(3)
            let p = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
            ctx.addPath(p); ctx.strokePath()
        case .doble:
            ctx.setLineWidth(2.5)
            ctx.stroke(rect)
            ctx.setLineWidth(1.5)
            ctx.stroke(rect.insetBy(dx: 5, dy: 5))
        case .punteado:
            ctx.setLineWidth(3)
            ctx.setLineDash(phase: 0, lengths: [8, 6])
            let p = CGPath(roundedRect: rect, cornerWidth: 10, cornerHeight: 10, transform: nil)
            ctx.addPath(p); ctx.strokePath()
        }
        ctx.restoreGState()
    }

    static func generar(_ e: Etiqueta, incluirMapa: Bool = true) -> Resultado {
        let f = e.formatoEfectivo
        if f.id == "c12_ambas" && !e.vertical {
            return generarAmbasTiras(e, f, incluirMapa: incluirMapa)
        }
        let borde: CGFloat = e.marco == .ninguno ? 6 : 14
        let sep: CGFloat = 8
        let (ancho, alto) = (CGFloat(f.ancho), CGFloat(f.largo))
        let libre = f.tipo == .continuo

        var lienzo: CGSize
        var caja: CGSize
        if f.tipo == .redonda {
            lienzo = CGSize(width: ancho, height: alto)
            caja = CGSize(width: ancho * 0.7, height: alto * 0.7)
        } else {
            let largo = libre ? CGFloat(Formato.largoMaximo) : alto
            lienzo = e.vertical ? CGSize(width: ancho, height: largo) : CGSize(width: largo, height: ancho)
            caja = CGSize(width: lienzo.width - borde * 2, height: lienzo.height - borde * 2)
        }

        var graficos: [(cg: CGImage, nitido: Bool)] = []
        if let cgSim = simboloCG(e.simbolo) {
            graficos.append((cgSim, false))
        }
        if let d = e.imagenDatos, let cg = decodificarCG(d) {
            graficos.append((cg, false))
        }
        if e.incluirQR {
            let contenidoQR = e.textoQR.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? e.texto : e.textoQR
            if let qr = generarQR(contenidoQR) {
                graficos.append((qr, true))
            }
        }

        let hayTexto = !e.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let escala = CGFloat(min(1.0, max(0.35, e.escalaGrafico)))
        let apiladoVertical = e.posicionGrafico == .arriba || e.posicionGrafico == .abajo

        var rectsGraficos: [CGRect] = []
        var cajaTexto = caja
        var origenTexto = CGPoint(x: (lienzo.width - caja.width) / 2, y: (lienzo.height - caja.height) / 2)
        var ladoUsado: CGFloat = 0

        if !graficos.isEmpty {
            let nG = CGFloat(graficos.count)
            if !hayTexto {
                let ladoMax = apiladoVertical
                    ? min(caja.width / nG - sep * (nG - 1) / nG, caja.height)
                    : min(caja.height, (caja.width - sep * (nG - 1)) / nG)
                let lado = max(24, ladoMax * escala)
                ladoUsado = lado
                if libre {
                    if e.vertical {
                        lienzo.height = min(CGFloat(Formato.largoMaximo), max(CGFloat(Formato.largoMinimo), lado + borde * 2))
                    } else {
                        let anchoTotal = lado * nG + sep * (nG - 1)
                        lienzo.width = min(CGFloat(Formato.largoMaximo), max(CGFloat(Formato.largoMinimo), anchoTotal + borde * 2))
                    }
                }
                let totalAncho = lado * nG + sep * (nG - 1)
                for idx in 0..<graficos.count {
                    let x = (lienzo.width - totalAncho) / 2 + CGFloat(idx) * (lado + sep)
                    rectsGraficos.append(CGRect(x: x, y: (lienzo.height - lado) / 2, width: lado, height: lado))
                }
            } else if apiladoVertical {
                let maxPorAncho = (caja.width - sep * (nG - 1)) / nG
                let maxPorAlto = caja.height * 0.52
                let lado = max(24, min(maxPorAncho, maxPorAlto) * escala)
                ladoUsado = lado
                cajaTexto = CGSize(width: caja.width, height: max(20, caja.height - lado - sep))
            } else {
                let maxPorAncho = (caja.width * 0.52 - sep * (nG - 1)) / nG
                let maxPorAlto = caja.height
                let lado = max(24, min(maxPorAncho, maxPorAlto) * escala)
                ladoUsado = lado
                let anchoGraficos = lado * nG + sep * (nG - 1)
                cajaTexto = CGSize(width: max(20, caja.width - anchoGraficos - sep), height: caja.height)
            }
        }

        var pt = CGFloat(e.tamano)
        if pt == 0 {
            if hayTexto {
                var (bajo, altoPt): (CGFloat, CGFloat) = (8, libre && e.vertical ? 160 : 900)
                while altoPt - bajo > 1 {
                    let m = (bajo + altoPt) / 2
                    if entra(e.texto, e, m, cajaTexto) { bajo = m } else { altoPt = m }
                }
                pt = floor(bajo)
            } else {
                pt = 24
            }
        }

        let cabe = !hayTexto || entra(e.texto, e, pt, cajaTexto)
        let a = atributos(e, pt)
        var m = hayTexto ? medir(e.texto, a, cajaTexto.width) : .zero

        if libre && hayTexto {
            let minimo = CGFloat(Formato.largoMinimo), maximo = CGFloat(Formato.largoMaximo)
            let nG = CGFloat(graficos.count)
            let anchoGraficos = graficos.isEmpty ? 0 : (ladoUsado * nG + sep * (nG - 1))
            if e.vertical {
                let extraAlto = graficos.isEmpty ? 0 : (apiladoVertical ? (ladoUsado + sep) : 0)
                lienzo.height = min(maximo, max(minimo, m.height + extraAlto + borde * 2))
                if !graficos.isEmpty && !apiladoVertical {
                    cajaTexto.width = max(20, lienzo.width - borde * 2 - anchoGraficos - sep)
                }
            } else if graficos.isEmpty {
                lienzo.width = min(maximo, max(minimo, m.width + borde * 2))
                cajaTexto.width = lienzo.width - borde * 2
                m.width = max(m.width, cajaTexto.width)
            } else if apiladoVertical {
                let anchoReq = max(anchoGraficos, m.width)
                lienzo.width = min(maximo, max(minimo, anchoReq + borde * 2))
                cajaTexto.width = lienzo.width - borde * 2
                m.width = max(m.width, cajaTexto.width)
            } else {
                lienzo.width = min(maximo, max(minimo, anchoGraficos + sep + m.width + borde * 2))
                cajaTexto.width = max(20, lienzo.width - borde * 2 - anchoGraficos - sep)
                m.width = max(m.width, cajaTexto.width)
            }
        }

        if hayTexto {
            if graficos.isEmpty {
                origenTexto = CGPoint(x: (lienzo.width - cajaTexto.width) / 2, y: (lienzo.height - m.height) / 2)
            } else {
                let nG = CGFloat(graficos.count)
                let anchoGraficos = ladoUsado * nG + sep * (nG - 1)
                let margenX = (lienzo.width - caja.width) / 2
                let margenY = (lienzo.height - caja.height) / 2
                let yTop = libre && !e.vertical ? borde : margenY
                let yBottom = lienzo.height - yTop

                switch e.posicionGrafico {
                case .arriba:
                    let totalH = ladoUsado + sep + m.height
                    let inicioY = yTop + max(0, (yBottom - yTop - totalH) / 2)
                    rectsGraficos = (0..<graficos.count).map { idx in
                        let x = (lienzo.width - anchoGraficos) / 2 + CGFloat(idx) * (ladoUsado + sep)
                        return CGRect(x: x, y: inicioY, width: ladoUsado, height: ladoUsado)
                    }
                    origenTexto = CGPoint(x: (lienzo.width - cajaTexto.width) / 2, y: inicioY + ladoUsado + sep)
                case .abajo:
                    let totalH = m.height + sep + ladoUsado
                    let inicioY = yTop + max(0, (yBottom - yTop - totalH) / 2)
                    origenTexto = CGPoint(x: (lienzo.width - cajaTexto.width) / 2, y: inicioY)
                    rectsGraficos = (0..<graficos.count).map { idx in
                        let x = (lienzo.width - anchoGraficos) / 2 + CGFloat(idx) * (ladoUsado + sep)
                        return CGRect(x: x, y: inicioY + m.height + sep, width: ladoUsado, height: ladoUsado)
                    }
                case .izquierda:
                    let yG = (lienzo.height - ladoUsado) / 2
                    let xInicio = libre && !e.vertical ? borde : margenX
                    rectsGraficos = (0..<graficos.count).map { idx in
                        CGRect(x: xInicio + CGFloat(idx) * (ladoUsado + sep), y: yG, width: ladoUsado, height: ladoUsado)
                    }
                    origenTexto = CGPoint(x: xInicio + anchoGraficos + sep, y: (lienzo.height - m.height) / 2)
                case .derecha:
                    let yG = (lienzo.height - ladoUsado) / 2
                    let xInicio = libre && !e.vertical ? borde : margenX
                    origenTexto = CGPoint(x: xInicio, y: (lienzo.height - m.height) / 2)
                    let xG = xInicio + cajaTexto.width + sep
                    rectsGraficos = (0..<graficos.count).map { idx in
                        CGRect(x: xG + CGFloat(idx) * (ladoUsado + sep), y: yG, width: ladoUsado, height: ladoUsado)
                    }
                }
            }
        }

        let imagen = renderizar(lienzo) { ctx in
            if f.tipo != .redonda { dibujarMarco(e.marco, en: lienzo, ctx: ctx) }
            for (idx, g) in graficos.enumerated() where idx < rectsGraficos.count {
                let destino = rectsGraficos[idx]
                let ajustado = g.nitido ? destino : ajustarAspecto(CGSize(width: g.cg.width, height: g.cg.height), en: destino)
                dibujarCG(g.cg, en: ajustado, ctx: ctx, nitido: g.nitido)
            }
            if hayTexto {
                let r = CGRect(x: origenTexto.x, y: origenTexto.y, width: cajaTexto.width, height: m.height + 2)
                (e.texto as NSString).draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: a, context: nil)
            }
        }
        let girar = f.tipo != .redonda && !e.vertical
        let altoPuntos = Int(round(girar ? lienzo.width : lienzo.height))
        let mapa: Mapa? = incluirMapa ? {
            let m = binario(imagen)
            return girar ? m.girado : m
        }() : nil
        return Resultado(imagen: imagen, mapa: mapa, altoPuntos: altoPuntos, cabe: cabe)
    }

    private static func generarAmbasTiras(_ e: Etiqueta, _ f: Formato, incluirMapa: Bool) -> Resultado {
        var e1 = e
        e1.formato = "c12"
        e1.textoTira2 = ""
        e1.imagenTira2 = nil
        e1.incluirQRTira2 = false
        e1.textoQRTira2 = ""
        let r1 = generar(e1, incluirMapa: false)

        var e2 = e
        e2.formato = "c12_2"
        e2.texto = e.textoTira2
        e2.simbolo = ""
        e2.imagenDatos = e.imagenTira2
        e2.incluirQR = e.incluirQRTira2
        e2.textoQR = e.textoQRTira2
        e2.posicionGrafico = e.posicionTira2
        e2.escalaGrafico = e.escalaTira2
        e2.textoTira2 = ""
        e2.imagenTira2 = nil
        e2.incluirQRTira2 = false
        e2.textoQRTira2 = ""
        let hayContenido2 = !e2.texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || e2.imagenDatos != nil
            || (e2.incluirQR && !e2.textoQR.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if !hayContenido2 { e2.marco = .ninguno }
        let r2 = generar(e2, incluirMapa: false)

        let anchoTotal = max(r1.imagen.size.width, r2.imagen.size.width)
        let altoTotal = CGFloat(f.ancho) // 263 = 106 (tira 1) + 37 (brecha) + 120 (tira 2)
        let lienzo = CGSize(width: anchoTotal, height: altoTotal)
        let imagen = renderizar(lienzo) { ctx in
            if let cg1 = cgDe(r1.imagen) {
                dibujarCG(cg1, en: CGRect(x: 0, y: 0, width: r1.imagen.size.width, height: r1.imagen.size.height), ctx: ctx, nitido: true)
            }
            if let cg2 = cgDe(r2.imagen) {
                dibujarCG(cg2, en: CGRect(x: 0, y: 143, width: r2.imagen.size.width, height: r2.imagen.size.height), ctx: ctx, nitido: true)
            }
        }
        let mapa = incluirMapa ? binario(imagen).girado : nil
        return Resultado(imagen: imagen, mapa: mapa, altoPuntos: Int(round(anchoTotal)), cabe: r1.cabe && r2.cabe)
    }

    private static func cgDe(_ i: ImagenNativa) -> CGImage? {
        #if canImport(UIKit)
        return i.cgImage
        #elseif canImport(AppKit)
        var rect = CGRect(origin: .zero, size: i.size)
        return i.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        #endif
    }

    private static func ajustarAspecto(_ orig: CGSize, en caja: CGRect) -> CGRect {
        guard orig.width > 0, orig.height > 0 else { return caja }
        let esc = min(caja.width / orig.width, caja.height / orig.height)
        let w = orig.width * esc, h = orig.height * esc
        return CGRect(x: caja.midX - w / 2, y: caja.midY - h / 2, width: w, height: h)
    }

    static func dibujarCG(_ cg: CGImage, en rect: CGRect, ctx: CGContext, nitido: Bool) {
        ctx.saveGState()
        ctx.interpolationQuality = nitido ? .none : .high
        ctx.translateBy(x: 0, y: rect.minY + rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(cg, in: rect)
        ctx.restoreGState()
    }

    static func renderizar(_ size: CGSize, draw: (CGContext) -> Void) -> ImagenNativa {
        #if canImport(UIKit)
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        fmt.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: fmt).image { c in
            UIColor.white.setFill()
            c.fill(CGRect(origin: .zero, size: size))
            draw(c.cgContext)
        }
        #elseif canImport(AppKit)
        let w = max(1, Int(size.width)), h = max(1, Int(size.height))
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ) else { return NSImage(size: size) }
        NSGraphicsContext.saveGraphicsState()
        if let base = NSGraphicsContext(bitmapImageRep: rep) {
            base.cgContext.translateBy(x: 0, y: size.height)
            base.cgContext.scaleBy(x: 1, y: -1)
            let flipped = NSGraphicsContext(cgContext: base.cgContext, flipped: true)
            NSGraphicsContext.current = flipped
            NSColor.white.setFill()
            NSBezierPath(rect: CGRect(origin: .zero, size: size)).fill()
            draw(flipped.cgContext)
        }
        NSGraphicsContext.restoreGraphicsState()
        let img = NSImage(size: size)
        img.addRepresentation(rep)
        return img
        #endif
    }

    private static func binario(_ i: ImagenNativa) -> Mapa {
        #if canImport(UIKit)
        let cgOpt = i.cgImage
        #elseif canImport(AppKit)
        var rect = CGRect(origin: .zero, size: i.size)
        let cgOpt = i.cgImage(forProposedRect: &rect, context: nil, hints: nil)
        #endif
        guard let cg = cgOpt else { return Mapa(ancho: 0, alto: 0) }
        let (w, h) = (cg.width, cg.height)
        var gris = [UInt8](repeating: 255, count: w * h)
        let ok = gris.withUnsafeMutableBytes { p -> Bool in
            guard let c = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            c.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return Mapa(ancho: 0, alto: 0) }
        var m = Mapa(ancho: w, alto: h)
        for k in 0..<w * h { m.negro[k] = gris[k] < 128 }
        return m
    }
}
