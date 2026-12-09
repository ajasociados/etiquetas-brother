import Foundation

/// Etiqueta nativa de Brother para la QL-570. Puntos a 300 ppp, de la tabla oficial ql57ad.json de P-touch Editor.
nonisolated struct Formato: Identifiable, Hashable, Sendable {
    enum Tipo { case continuo, troquelada, redonda }
    let id: String          // se guarda con cada etiqueta: no cambiar
    let nombre: String
    let tipo: Tipo
    let anchoMM: Int
    let largoMM: Int        // 0 en rollo continuo
    let ancho: Int          // puntos imprimibles a lo ancho del cabezal
    let largo: Int          // puntos imprimibles a lo largo; 0 en continuo
    let margen: Int         // puntos desde el borde derecho del cabezal (720)
    var masUsada = false

    static let todos: [Formato] = [
        .init(id: "c12", nombre: "12 mm", tipo: .continuo, anchoMM: 12, largoMM: 0, ancho: 106, largo: 0, margen: 29, masUsada: true),
        .init(id: "c12_2", nombre: "12 mm (tira 2 · 14 mm)", tipo: .continuo, anchoMM: 12, largoMM: 0, ancho: 120, largo: 0, margen: 172, masUsada: true),
        .init(id: "c12_ambas", nombre: "12 mm + 14 mm (ambas tiras)", tipo: .continuo, anchoMM: 12, largoMM: 0, ancho: 263, largo: 0, margen: 29, masUsada: true),
        .init(id: "c29", nombre: "29 mm", tipo: .continuo, anchoMM: 29, largoMM: 0, ancho: 306, largo: 0, margen: 6, masUsada: true),
        .init(id: "c62", nombre: "62 mm", tipo: .continuo, anchoMM: 62, largoMM: 0, ancho: 696, largo: 0, margen: 12, masUsada: true),
        .init(id: "t29x90", nombre: "Dirección 29 × 90", tipo: .troquelada, anchoMM: 29, largoMM: 90, ancho: 306, largo: 991, margen: 6, masUsada: true),
        .init(id: "t62x100", nombre: "Envío 62 × 100", tipo: .troquelada, anchoMM: 62, largoMM: 100, ancho: 696, largo: 1109, margen: 12, masUsada: true),
        .init(id: "t62x29", nombre: "Dirección 62 × 29", tipo: .troquelada, anchoMM: 62, largoMM: 29, ancho: 696, largo: 271, margen: 12, masUsada: true),
        .init(id: "t17x54", nombre: "Pequeña 17 × 54", tipo: .troquelada, anchoMM: 17, largoMM: 54, ancho: 165, largo: 566, margen: 0, masUsada: true),
        .init(id: "t17x87", nombre: "Carpeta 17 × 87", tipo: .troquelada, anchoMM: 17, largoMM: 87, ancho: 165, largo: 956, margen: 0, masUsada: true),
        .init(id: "c38", nombre: "38 mm", tipo: .continuo, anchoMM: 38, largoMM: 0, ancho: 413, largo: 0, margen: 12),
        .init(id: "c50", nombre: "50 mm", tipo: .continuo, anchoMM: 50, largoMM: 0, ancho: 554, largo: 0, margen: 12),
        .init(id: "c54", nombre: "54 mm", tipo: .continuo, anchoMM: 54, largoMM: 0, ancho: 590, largo: 0, margen: 0),
        .init(id: "t23x23", nombre: "23 × 23", tipo: .troquelada, anchoMM: 23, largoMM: 23, ancho: 236, largo: 202, margen: 42),
        .init(id: "t38x90", nombre: "38 × 90", tipo: .troquelada, anchoMM: 38, largoMM: 90, ancho: 413, largo: 991, margen: 12),
        .init(id: "t39x48", nombre: "39 × 48", tipo: .troquelada, anchoMM: 39, largoMM: 48, ancho: 425, largo: 495, margen: 6),
        .init(id: "t52x29", nombre: "52 × 29", tipo: .troquelada, anchoMM: 52, largoMM: 29, ancho: 578, largo: 271, margen: 0),
        .init(id: "r12", nombre: "Redonda 12", tipo: .redonda, anchoMM: 12, largoMM: 12, ancho: 94, largo: 94, margen: 113),
        .init(id: "r24", nombre: "Redonda 24", tipo: .redonda, anchoMM: 24, largoMM: 24, ancho: 236, largo: 236, margen: 42),
        .init(id: "r58", nombre: "Redonda 58", tipo: .redonda, anchoMM: 58, largoMM: 58, ancho: 618, largo: 618, margen: 51),
    ]
    static let largoMinimo = 150      // 12,7 mm
    static let largoMaximo = 11811    // 1 m

    static func con(id: String) -> Formato { todos.first { $0.id == id } ?? todos[0] }
    var apaisada: Bool { largo > 0 && ancho > largo }
    var codigoTipo: UInt8 { tipo == .continuo ? 0x0a : 0x0b }
    func coincide(_ e: Estado) -> Bool {
        e.anchoMM == anchoMM && e.largoMM == largoMM && e.tipo == codigoTipo
    }
}

/// Bloque de estado de 32 bytes de la impresora.
nonisolated struct Estado: Sendable {
    let bloque: [UInt8]
    init?(_ b: [UInt8]) {
        guard b.count == 32, b[0] == 0x80, b[1] == 0x20, b[2] == 0x42 else { return nil }
        bloque = b
    }
    var anchoMM: Int { Int(bloque[10]) }
    var tipo: UInt8 { bloque[11] }
    var largoMM: Int { Int(bloque[17]) }
    /// 0 respuesta a consulta, 1 impresión terminada, 2 error, 6 cambio de fase
    var aviso: UInt8 { bloque[18] }
    var formato: Formato? { Formato.todos.first { $0.coincide(self) } }
    var error: String? {
        let (a, b) = (bloque[8], bloque[9])
        if b & 0x10 != 0 { return "La tapa está abierta." }
        if a & 0x01 != 0 { return "No hay rollo puesto." }
        if a & 0x02 != 0 { return "Se terminó el rollo." }
        if a & 0x04 != 0 { return "El cortador está atascado." }
        if b & 0x01 != 0 { return "El rollo no corresponde: revísalo o cámbialo." }
        if b & 0x40 != 0 { return "La etiqueta no avanza: revisa el rollo." }
        if a != 0 || b != 0 { return String(format: "La impresora reporta un error (%02X %02X).", a, b) }
        return nil
    }

    /// Extrae los bloques completos de lo recibido; la AirPort los entrega en mitades y puede anteponer restos.
    static func extraer(_ datos: inout [UInt8]) -> [Estado] {
        var salida: [Estado] = []
        while let i = datos.indices.first(where: { datos[$0...].starts(with: [0x80, 0x20, 0x42]) }) {
            datos.removeFirst(i)
            guard datos.count >= 32 else { return salida }
            if let e = Estado(Array(datos.prefix(32))) { salida.append(e) }
            datos.removeFirst(32)
        }
        datos = Array(datos.suffix(2))
        return salida
    }
}
