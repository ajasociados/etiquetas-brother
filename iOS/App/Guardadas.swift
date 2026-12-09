import SwiftUI

@MainActor
final class Guardadas: ObservableObject {
    @Published private(set) var lista: [Etiqueta]
    private let clave = "etiquetas"

    init() {
        lista = UserDefaults.standard.data(forKey: clave).flatMap { try? JSONDecoder().decode([Etiqueta].self, from: $0) } ?? []
    }
    var masUsadas: [Etiqueta] { lista.sorted { ($0.usos, $0.modificada) > ($1.usos, $1.modificada) } }

    func guardar(_ e: Etiqueta) {
        var e = e
        e.modificada = Date()
        if let i = lista.firstIndex(where: { $0.id == e.id }) { e.usos = lista[i].usos; lista[i] = e } else { lista.append(e) }
        escribir()
    }
    func contar(_ e: Etiqueta, _ n: Int) {
        guard let i = lista.firstIndex(where: { $0.id == e.id }) else { return }
        lista[i].usos += n
        escribir()
    }
    func borrar(_ e: Etiqueta) { lista.removeAll { $0.id == e.id }; escribir() }
    private func escribir() {
        if let d = try? JSONEncoder().encode(lista) { UserDefaults.standard.set(d, forKey: clave) }
    }
}
