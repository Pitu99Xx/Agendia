import AppKit

/// Vibración sutil del trackpad. Solo se nota con los dedos apoyados, y respeta los Ajustes del Mac.
@MainActor
enum Toque {
    static func dia() { NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now) }
}

/// Avisa al pasar de un día a otro. Pide pasarse un poco de la mitad: así, con el dedo quieto en el borde, no tiembla.
struct Muescas {
    private var dia = 0.0
    mutating func empezar(en posicion: Double) { dia = posicion.rounded() }
    mutating func cruza(_ posicion: Double) -> Bool {
        guard abs(posicion - dia) > 0.6 else { return false }
        dia = posicion.rounded()
        return true
    }
}
