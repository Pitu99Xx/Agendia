import Nucleo
import SwiftUI

/// Los muelles del prototipo, documentados en docs/movimiento.md.
extension Animation {
    static let vivo = Animation.spring(response: 0.32, dampingFraction: 0.78)
    static let suave = Animation.spring(response: 0.44, dampingFraction: 0.86)
    static let amplio = Animation.spring(response: 0.56, dampingFraction: 0.88)
    static let sereno = Animation.spring(response: 0.50, dampingFraction: 1)
}

extension Color {
    init(_ t: Tinte) { self.init(.sRGB, red: t.rojo, green: t.verde, blue: t.azul) }

    /// Superficie de la tarjeta en curso: negra en claro, blanca en oscuro.
    static let ahora = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.96, alpha: 1) : NSColor(white: 0.09, alpha: 1)
    })
    static let ahoraTexto = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.09, alpha: 1) : NSColor(white: 0.96, alpha: 1)
    })
    static let fondo = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.10, alpha: 1) : NSColor(white: 0.98, alpha: 1)
    })
    static let tarjeta = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.16, alpha: 1) : .white
    })
}

extension String {
    var primeraMayuscula: String { prefix(1).uppercased() + dropFirst() }
}

extension Date {
    var hora: String { formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute(.twoDigits)) }
}

extension Color {
    /// Superficie de las filas de una ficha, sobre cristal.
    static let filaFicha = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: 0.07) : NSColor(white: 1, alpha: 0.70)
    })
    static let filaFichaViva = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: 0.12) : NSColor(white: 1, alpha: 0.95)
    })
    /// Marca de selección de la barra lateral y de los controles.
    static let marca = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: 0.14) : NSColor(white: 0, alpha: 0.085)
    })
    /// Panel lateral con los detalles de lo elegido.
    static let panel = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 0.145, alpha: 1) : NSColor(red: 0.933, green: 0.941, blue: 0.953, alpha: 1)
    })
    static let pulgar = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(white: 1, alpha: 0.18) : .white
    })
}

extension Color {
    /// Oscurece lo que queda detrás de un panel.
    static let velo = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(red: 0.016, green: 0.027, blue: 0.04, alpha: 0.5) : NSColor(red: 0.157, green: 0.204, blue: 0.25, alpha: 0.26)
    })
    /// Relleno de lo que se ha entendido al escribir.
    static let ficha = Color(nsColor: NSColor(name: nil) {
        let a = NSColor.controlAccentColor
        return $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? a.withAlphaComponent(0.42) : a.withAlphaComponent(0.12)
    })
    /// Y su texto: en oscuro, el azul sobre azul no se lee.
    static let fichaTexto = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? .white : .controlAccentColor
    })
}
