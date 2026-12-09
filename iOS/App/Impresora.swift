import Foundation
import Network
import Synchronization

nonisolated struct Fallo: LocalizedError, Sendable {
    let texto: String
    var errorDescription: String? { texto }
}

/// Una conexión con la impresora. Todo corre en la cola principal.
@MainActor
private final class Enlace {
    let c: NWConnection
    var recibido: [UInt8] = []
    var pendientes: [Estado] = []
    private var vencio = false

    init(_ destino: NWEndpoint) { c = NWConnection(to: destino, using: .tcp) }

    /// Ejecuta `f` y corta la conexión si tarda más de `s` segundos.
    private func conLimite<T: Sendable>(_ s: Double, _ f: (@escaping @Sendable (Result<T, Error>) -> Void) -> Void) async throws -> T {
        vencio = false
        let w = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.vencio = true; self?.c.forceCancel() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
        defer { w.cancel() }
        do {
            return try await withCheckedThrowingContinuation { k in
                let resumido = Mutex(false)
                f { res in
                    let debe = resumido.withLock { ya in
                        if ya { return false }
                        ya = true
                        return true
                    }
                    if debe { k.resume(with: res) }
                }
            }
        } catch {
            throw vencio ? Fallo(texto: "La impresora no contestó a tiempo. Puede estar apagada u ocupada.") : error
        }
    }

    func abrir() async throws {
        try await conLimite(12) { (fin: @escaping @Sendable (Result<Void, Error>) -> Void) in
            c.stateUpdateHandler = { [c] st in
                switch st {
                case .ready: c.stateUpdateHandler = nil; fin(.success(()))
                case .failed(let e): c.stateUpdateHandler = nil; fin(.failure(e))
                case .cancelled: c.stateUpdateHandler = nil; fin(.failure(Fallo(texto: "No se pudo conectar con la impresora.")))
                default: break
                }
            }
            c.start(queue: .main)
        }
    }

    func enviar(_ d: [UInt8], limite: Double) async throws {
        try await conLimite(limite) { (fin: @escaping @Sendable (Result<Void, Error>) -> Void) in
            c.send(content: Data(d), completion: .contentProcessed { e in fin(e.map { .failure($0) } ?? .success(())) })
        }
    }

    func estado(limite: Double) async throws -> Estado {
        while pendientes.isEmpty {
            let d: Data = try await conLimite(limite) { fin in
                c.receive(minimumIncompleteLength: 1, maximumLength: 4096) { d, _, _, e in
                    if let d, !d.isEmpty { fin(.success(d)) }
                    else { fin(.failure(e ?? Fallo(texto: "La impresora cerró la conexión."))) }
                }
            }
            recibido += d
            pendientes += Estado.extraer(&recibido)
        }
        return pendientes.removeFirst()
    }

    func consultar() async throws -> Estado {
        try await enviar(Trabajo.consulta, limite: 10)
        while true {
            let e = try await estado(limite: 10)
            if e.aviso == 0 || e.aviso == 2 { return e }
        }
    }
}

@MainActor
final class Impresora: ObservableObject {
    @Published var nombre: String?
    @Published var ocupada = false
    @Published var mensaje = "Buscando la impresora…"
    @Published var rollo: Formato?

    private var destino: NWEndpoint?
    private var buscador: NWBrowser?

    func buscar() {
        buscador?.cancel()
        let b = NWBrowser(for: .bonjour(type: "_pdl-datastream._tcp", domain: nil), using: .tcp)
        b.browseResultsChangedHandler = { [weak self] r, _ in
            let hallada = r.compactMap { x -> (String, NWEndpoint)? in
                if case .service(let n, _, _, _) = x.endpoint, n.hasPrefix("Brother QL-570"), !n.contains("[Puente]") { return (n, x.endpoint) }
                return nil
            }.sorted { $0.0 < $1.0 }.first
            Task { @MainActor in self?.hallar(hallada) }
        }
        b.stateUpdateHandler = { [weak self] st in
            switch st {
            case .waiting:
                Task { @MainActor in self?.mensaje = "Sin acceso a la red local. Actívalo en Ajustes › Red local." }
            case .failed(let e):
                Task { @MainActor in self?.mensaje = "Error buscando impresora: \(e.localizedDescription)" }
            default: break
            }
        }
        b.start(queue: .main)
        buscador = b
    }

    func parar() { buscador?.cancel(); buscador = nil }

    private func hallar(_ h: (String, NWEndpoint)?) {
        guard buscador != nil else { return }
        nombre = h?.0
        destino = h?.1
        guard !ocupada else { return }
        mensaje = h == nil ? "No aparece la QL-570 en esta red Wi-Fi." : "Lista"
    }

    @discardableResult
    func detectar() async -> Formato? {
        await usar("Consultando el rollo…") { l in
            let e = try await l.consultar()
            self.rollo = e.formato
            if let x = e.error { throw Fallo(texto: x) }
            return e.formato.map { "Rollo puesto: \($0.nombre)" } ?? "Rollo no reconocido: \(e.anchoMM) × \(e.largoMM) mm"
        }
        return rollo
    }

    /// Devuelve true solo si la impresora confirmó todas las etiquetas.
    func imprimir(_ f: Formato, _ m: Mapa, copias: Int, cortarCada: Int) async -> Bool {
        await imprimirLote(f, Array(repeating: m, count: copias), cortarCada: cortarCada)
    }

    /// Imprime una lista de mapas (p. ej. copias o lote por líneas) en un solo trabajo.
    func imprimirLote(_ f: Formato, _ mapas: [Mapa], cortarCada: Int) async -> Bool {
        guard !mapas.isEmpty else { return false }
        guard mapas.allSatisfy({ $0.ancho == f.ancho && (f.largo == 0 ? $0.alto <= Formato.largoMaximo : $0.alto == f.largo) }) else {
            mensaje = "No se pudo generar la imagen de la etiqueta."
            return false
        }
        let total = mapas.count
        let datos = await Task.detached(priority: .userInitiated) {
            Trabajo.bytesLote(f, mapas, cortarCada: cortarCada)
        }.value
        return await usar("Imprimiendo…") { l in
            let e = try await l.consultar()
            self.rollo = e.formato
            if let x = e.error { throw Fallo(texto: x) }
            guard f.coincide(e) else {
                throw Fallo(texto: "La etiqueta es de \(f.nombre) y el rollo puesto es \(e.formato?.nombre ?? "\(e.anchoMM) × \(e.largoMM) mm").")
            }
            // Desde aquí puede haber salido papel: un fallo no debe sonar a «no se imprimió».
            do {
                try await l.enviar(datos, limite: 60 + Double(total) * 3)
                var listas = 0
                while listas < total {
                    let e = try await l.estado(limite: 60)
                    if let x = e.error { throw Fallo(texto: x) }
                    if e.aviso == 1 { listas += 1; self.mensaje = "Impresas \(listas) de \(total)" }
                }
            } catch {
                throw Fallo(texto: "\(error.localizedDescription) Revisa cuántas etiquetas salieron antes de repetir.")
            }
            return total == 1 ? "Etiqueta impresa" : "\(total) etiquetas impresas"
        }
    }

    @discardableResult
    private func usar(_ inicio: String, _ f: (Enlace) async throws -> String) async -> Bool {
        guard !ocupada else { return false }
        guard let destino else { mensaje = "No aparece la QL-570 en esta red Wi-Fi."; return false }
        ocupada = true
        mensaje = inicio
        let l = Enlace(destino)
        defer { l.c.cancel(); ocupada = false }
        do {
            try await l.abrir()
            mensaje = try await f(l)
            return true
        } catch {
            mensaje = error.localizedDescription
            return false
        }
    }
}
