import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// El mismo tema de AJ Legal y Facturación RD (copiado de AJLegal/Sources/AJLegal/UI/Diseno.swift).

/// Temas de color (iguales a Facturación RD). Se eligen en Ajustes o en el menú del tema.
enum Estilo: String, CaseIterable, Identifiable {
    case azul, aurora, caribe, atardecer, flamenco, grafito, neon, tropical, oceano
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .azul: "Azul y blanco"
        case .aurora: "Aurora"
        case .caribe: "Caribe"
        case .atardecer: "Atardecer"
        case .flamenco: "Flamenco"
        case .grafito: "Grafito"
        case .neon: "Neón"
        case .tropical: "Tropical"
        case .oceano: "Océano"
        }
    }
    /// Color de botones y selección: (claro, oscuro).
    var acento: (UInt32, UInt32) {
        switch self {
        case .azul: (0x1552B5, 0x64A4FF)
        case .aurora: (0x6A4DF0, 0xB09CFF)
        case .caribe: (0x00A38C, 0x4FE3C8)
        case .atardecer: (0xEE5A24, 0xFFA06E)
        case .flamenco: (0xE0337A, 0xFF8DBE)
        case .grafito: (0x3A4356, 0xC8D0DE)
        case .neon: (0x7C4DFF, 0x00E5FF)
        case .tropical: (0x00A86B, 0x5CF2A6)
        case .oceano: (0x0069D9, 0x6EC8FF)
        }
    }
    /// Tres colores del fondo.
    var fondo: [UInt32] {
        switch self {
        case .azul: [0x1A52B8, 0x7EAAEE, 0x1470C8]
        case .aurora: [0x6A5CFF, 0x00C2FF, 0xFF6FD8]
        case .caribe: [0x00D1B2, 0x2F9BFF, 0x8BE38F]
        case .atardecer: [0xFF7A45, 0xFF3D7F, 0xFFC23D]
        case .flamenco: [0xFF4D9D, 0x9B5CFF, 0xFF9A5C]
        case .grafito: [0x6B778C, 0xC3CAD6, 0x3E4759]
        case .neon: [0x7C4DFF, 0x00E5FF, 0xFF2BD6]
        case .tropical: [0x00C853, 0xFFD600, 0xFF6D00]
        case .oceano: [0x0091EA, 0x00BFA5, 0x304FFE]
        }
    }
    /// Fondo base (claro, oscuro) y fuerza del color encima.
    var base: (UInt32, UInt32) { self == .azul ? (0xFFFFFF, 0x081326) : (0xF6F4FF, 0x0B0D1A) }
    var fuerza: (Double, Double) { self == .azul ? (0.34, 0.50) : self == .grafito ? (0.30, 0.45) : (0.42, 0.55) }
}

/// Modo claro u oscuro de la app.
enum Modo: String, CaseIterable, Identifiable {
    case sistema = "", claro = "light", oscuro = "dark"
    var id: String { rawValue }
    var nombre: String {
        switch self {
        case .sistema: "Sistema"
        case .claro: "Claro"
        case .oscuro: "Oscuro"
        }
    }
    var simbolo: String {
        switch self {
        case .sistema: "circle.lefthalf.filled"
        case .claro: "sun.max"
        case .oscuro: "moon"
        }
    }
    var esquema: ColorScheme? { self == .oscuro ? .dark : self == .claro ? .light : nil }
}

@MainActor
@Observable
final class Apariencia {
    static let shared = Apariencia()
    var estilo = Estilo(rawValue: UserDefaults.standard.string(forKey: "estilo") ?? "") ?? .azul {
        didSet { UserDefaults.standard.set(estilo.rawValue, forKey: "estilo") }
    }
    var modo = Modo(rawValue: UserDefaults.standard.string(forKey: "tema") ?? "") ?? .sistema {
        didSet { UserDefaults.standard.set(modo.rawValue, forKey: "tema") }
    }
    var acento: Color {
        let (claro, oscuro) = estilo.acento
        #if canImport(UIKit)
        return Color(uiColor: UIColor { @Sendable t in
            let v = t.userInterfaceStyle == .dark ? oscuro : claro
            return UIColor(red: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { @Sendable app in
            let esOscuro = app.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let v = esOscuro ? oscuro : claro
            return NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        })
        #endif
    }
    var vivos: [Color] { estilo.fondo.map { Color(hex: $0) } }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Blanco o casi negro: el que mejor se lee sobre todos los colores dados (contraste WCAG).
func textoSobre(_ colores: [UInt32]) -> Color {
    func lum(_ h: UInt32) -> Double {
        func c(_ v: UInt32) -> Double {
            let x = Double(v) / 255
            return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * c((h >> 16) & 0xff) + 0.7152 * c((h >> 8) & 0xff) + 0.0722 * c(h & 0xff)
    }
    func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
    let oscuro: UInt32 = 0x14161F
    let blanco = colores.map { ratio(1, lum($0)) }.min() ?? 21
    let negro = colores.map { ratio(lum(oscuro), lum($0)) }.min() ?? 21
    return blanco >= negro ? .white : Color(hex: oscuro)
}

/// Fondo de colores del tema con orbes suaves que refractan a través del vidrio Liquid Glass.
struct FondoVivo: View {
    @Environment(\.colorScheme) private var esquema
    @State private var flotar = false
    private var ap = Apariencia.shared

    var body: some View {
        let e = ap.estilo
        let v = ap.vivos
        let oscuro = esquema == .dark
        let base = Color(hex: oscuro ? e.base.1 : e.base.0)
        let a = oscuro ? min(0.75, e.fuerza.1 + 0.15) : min(0.72, e.fuerza.0 + 0.25)
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                base
                MeshGradient(width: 3, height: 3, points: [ // grid: ok
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.5], [0.62, 0.45], [1, 0.5],
                    [0, 1], [0.5, 1], [1, 1],
                ], colors: [
                    v[0], v[1].opacity(0.85), v[2],
                    v[2].opacity(0.62), oscuro ? base : v[1].opacity(0.72), v[0].opacity(0.65),
                    v[1].opacity(0.75), v[2].opacity(0.58), v[1],
                ])
                .opacity(a)

                burbuja(v[0], tam: max(w, h) * 0.45)
                    .offset(x: flotar ? w * 0.22 : -w * 0.2, y: flotar ? -h * 0.2 : h * 0.15)
                burbuja(v[1], tam: max(w, h) * 0.36)
                    .offset(x: flotar ? -w * 0.22 : w * 0.24, y: flotar ? h * 0.22 : -h * 0.16)
                burbuja(v[2], tam: max(w, h) * 0.32)
                    .offset(x: flotar ? w * 0.1 : -w * 0.12, y: flotar ? h * 0.12 : -h * 0.24)
            }
            .onAppear {
                withAnimation(.easeInOut(duration: 10).repeatForever(autoreverses: true)) {
                    flotar = true
                }
            }
        }
        .ignoresSafeArea()
    }

    private func burbuja(_ color: Color, tam: CGFloat) -> some View {
        Circle()
            .fill(RadialGradient(colors: [color.opacity(0.75), color.opacity(0.22), .clear], center: .center, startRadius: 6, endRadius: tam * 0.55))
            .frame(width: tam, height: tam)
            .blur(radius: 28)
    }
}

/// Botón con fondo de vidrio y letras sólidas.
struct BotonSolido: ButtonStyle {
    var principal = false
    @Environment(\.isEnabled) private var activo
    @Environment(\.colorScheme) private var esquema
    @State private var encima = false

    func makeBody(configuration: Configuration) -> some View {
        let forma = Capsule()
        let e = Apariencia.shared.estilo
        configuration.label
            .font(.body.weight(principal ? .semibold : .medium))
            .foregroundStyle(principal ? textoSobre([esquema == .dark ? e.acento.1 : e.acento.0]) : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background {
                if principal {
                    forma.fill(Apariencia.shared.acento)
                } else {
                    Color.clear.glassEffect(.regular.interactive(), in: forma)
                }
            }
            .contentShape(forma)
            .opacity(activo ? (configuration.isPressed ? 0.72 : 1) : 0.45)
            .brightness(activo && encima ? 0.06 : 0)
            .scaleEffect(configuration.isPressed ? 0.96 : (activo && encima ? 1.035 : 1))
            .animation(.spring(response: 0.24, dampingFraction: 0.65), value: encima)
            .animation(.spring(response: 0.18, dampingFraction: 0.7), value: configuration.isPressed)
            .onHover { encima = $0 }
    }
}

/// Círculo con los colores de un tema.
struct Muestra: View {
    let estilo: Estilo
    var tam: CGFloat = 16

    var body: some View {
        Circle().fill(LinearGradient(colors: estilo.fondo.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: tam, height: tam)
            .overlay(Circle().strokeBorder(.white.opacity(0.7), lineWidth: 1))
    }
}

struct MenuTema: View {
    @Bindable private var ap = Apariencia.shared

    var body: some View {
        Menu {
            Picker("Modo", selection: $ap.modo) {
                ForEach(Modo.allCases) { Label($0.nombre, systemImage: $0.simbolo).tag($0) }
            }
            .pickerStyle(.inline)
            Picker("Colores", selection: $ap.estilo) {
                ForEach(Estilo.allCases) { e in
                    Label { Text(e.nombre) } icon: { Muestra(estilo: e) }.tag(e)
                }
            }
            .pickerStyle(.inline)
        } label: {
            Label("Tema", systemImage: ap.modo.simbolo)
        }
    }
}

extension View {
    func botonVidrio(principal: Bool = false) -> some View { buttonStyle(BotonSolido(principal: principal)) }
    /// Lista o formulario sobre el fondo de colores.
    func sobreFondoVivo() -> some View { scrollContentBackground(.hidden).background(FondoVivo()) }
}
