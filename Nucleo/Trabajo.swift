import Foundation

/// Imagen en blanco y negro en el sentido del cabezal: `ancho` a lo ancho del rollo, `alto` a lo largo.
nonisolated struct Mapa: Sendable {
    let ancho: Int, alto: Int
    var negro: [Bool]
    init(ancho: Int, alto: Int) {
        self.ancho = ancho; self.alto = alto
        negro = .init(repeating: false, count: ancho * alto)
    }
    /// Giro de 90°: lo que se diseña a lo largo del rollo pasa al sentido del cabezal.
    var girado: Mapa {
        var r = Mapa(ancho: alto, alto: ancho)
        for y in 0..<r.alto { for x in 0..<r.ancho { r.negro[y * r.ancho + x] = negro[(alto - 1 - x) * ancho + y] } }
        return r
    }
}

nonisolated enum Trabajo {
    static let consulta: [UInt8] = .init(repeating: 0, count: 200) + [0x1b, 0x40, 0x1b, 0x69, 0x53]

    /// Trabajo raster de la QL-570. `cortarCada` = 0 no corta; n corta cada n etiquetas y al final.
    static func bytes(_ f: Formato, _ m: Mapa, copias: Int = 1, cortarCada: Int = 0) -> [UInt8] {
        bytesLote(f, Array(repeating: m, count: copias), cortarCada: cortarCada)
    }

    /// Trabajo raster con múltiples mapas distintos (o copias) en un solo envío.
    static func bytesLote(_ f: Formato, _ mapas: [Mapa], cortarCada: Int = 0) -> [UInt8] {
        guard !mapas.isEmpty else { return [] }
        let corte = cortarCada > 0
        var d = [UInt8](repeating: 0, count: 200) + [0x1b, 0x69, 0x61, 0x01, 0x1b, 0x40]
        for (i, m) in mapas.enumerated() {
            precondition(m.ancho == f.ancho && (f.largo == 0 ? m.alto <= Formato.largoMaximo : m.alto == f.largo))
            let n = UInt32(m.alto)
            let esUltima = i == mapas.count - 1
            let cortarEsta = corte && (cortarCada <= 255 || esUltima)
            d += [0x1b, 0x69, 0x7a, 0xc6, f.codigoTipo, UInt8(f.anchoMM), UInt8(f.largoMM),
                  UInt8(n & 255), UInt8(n >> 8 & 255), UInt8(n >> 16 & 255), UInt8(n >> 24), i == 0 ? 0 : 1, 0]
            if corte && cortarCada <= 255 { d += [0x1b, 0x69, 0x41, UInt8(cortarCada)] }
            d += [0x1b, 0x69, 0x4b, cortarEsta ? 0x08 : 0x00, 0x1b, 0x69, 0x4d, cortarEsta ? 0x40 : 0x00]
            d += [0x1b, 0x69, 0x64, f.tipo == .continuo ? 35 : 0, 0, 0x4d, 0x00]
            d.reserveCapacity(d.count + m.alto * 93)
            for y in 0..<m.alto {
                var fila = [UInt8](repeating: 0, count: 90)
                for x in 0..<m.ancho where m.negro[y * m.ancho + x] {
                    let punto = f.margen + m.ancho - 1 - x // el cabezal imprime en espejo
                    fila[punto >> 3] |= 0x80 >> UInt8(punto & 7)
                }
                d += [0x67, 0x00, 90] + fila
            }
            d.append(i == mapas.count - 1 ? 0x1a : 0x0c)
        }
        return d
    }
}
