// ./pruebas/probar.sh: compara byte a byte con trabajos generados por la librería de Brother.
import Foundation
func exige(_ c: Bool, _ s: String) { if !c { print("FALLA: \(s)"); exit(1) } }
let casos = [("L12mm", "c12", 300), ("L29mm", "c29", 300), ("L62mm", "c62", 300), ("L29mmx90mm", "t29x90", 991),
             ("L62mmx29mm", "t62x29", 271), ("L17mmx54mm", "t17x54", 566), ("L24mmDia", "r24", 236)]
for (ref, id, alto) in casos {
    let f = Formato.con(id: id)
    var m = Mapa(ancho: f.ancho, alto: alto)
    let (w, h) = (f.ancho, alto)
    for y in 0..<h { for x in 0..<w where x < max(6, w / 8) || y < max(6, h / 10) || (x < w / 2 && h * 4 / 10 < y && y < h / 2) {
        m.negro[y * w + x] = true
    } }
    let brother = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: "pruebas/referencia/\(ref).bin")))
    var espero = Array(brother.dropFirst(205)) // consulta de estado previa
    if espero.suffix(4) == [0x1b, 0x69, 0x61, 0xff] { espero.removeLast(4) }
    exige(Trabajo.bytes(f, m) == espero, ref)
    print("igual a Brother: \(ref) (\(espero.count) bytes)")
}
for f in Formato.todos { exige(f.margen + f.ancho <= 720, f.id) }
exige(Set(Formato.todos.map(\.id)).count == Formato.todos.count, "ids repetidos")
// Giro: la F sigue siendo F (sin espejo)
var g = Mapa(ancho: 3, alto: 2); g.negro = [true, true, true, true, false, false]
exige(g.girado.negro == [true, true, false, true, false, true], "giro \(g.girado.negro)")
// Copias y corte
let m = Mapa(ancho: 106, alto: 150), t = Trabajo.bytes(Formato.con(id: "c12"), m, copias: 3, cortarCada: 1)
exige(t.last == 0x1a && t.filter { $0 == 0x0c }.count == 5, "copias") // 2 saltos de página + 3 anchos de 12 mm
// Estado partido, con restos delante
var b: [UInt8] = .init(repeating: 0, count: 16) + [0x80, 0x20, 0x42, 0x34, 0x32, 0x30, 0, 0, 0, 0, 12, 10, 0, 0, 0x1a, 0]
exige(Estado.extraer(&b).isEmpty, "medio bloque")
b += .init(repeating: 0, count: 16)
let e = Estado.extraer(&b)
exige(e.count == 1 && e[0].formato?.id == "c12" && e[0].error == nil && b.isEmpty, "estado")
print("todo bien")
