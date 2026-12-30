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
