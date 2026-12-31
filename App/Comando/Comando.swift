import Nucleo
import Observation
import SwiftUI

/// Lo que se abre desde la barra de abajo.
enum Comando: Equatable {
    case crear(String), buscar
    var ancho: Double { if case .crear = self { 560 } else { 620 } }
}

/// Lo último que se ha creado, para que el panel vuele hasta allí y se vea dónde ha quedado.
@MainActor @Observable
final class Nacimiento {
    var id: String?
    /// En la ventana. Lo dice la propia fila cuando aparece.
    @ObservationIgnored var marco: CGRect?
    /// Cambia al llegar el panel: es cuando brilla.
    private(set) var brillos = 0

    func olvidar() { id = nil; marco = nil }
    func brillar() { brillos += 1 }
    func senalar(_ x: String) { id = x; trasPintar { self.brillar() } }
}

extension EnvironmentValues {
    /// Las secciones siguen hechas aunque no se vean: esta es la que se ve.
    @Entry var aLaVista = false
}

extension View {
    /// La fila de algo que puede acabar de nacer.
    func nace(_ id: String, radio: Double = 14) -> some View { modifier(Nace(id: id, radio: radio)) }
}

private struct Nace: ViewModifier {
    let id: String
    let radio: Double
    @Environment(Nacimiento.self) private var nacimiento: Nacimiento?
    @Environment(\.aLaVista) private var aLaVista

    func body(content: Content) -> some View {
        content.overlay {
            if let n = nacimiento, n.id == id, aLaVista {
                RoundedRectangle(cornerRadius: radio).fill(.tint)
                    .keyframeAnimator(initialValue: 0.0, trigger: n.brillos) { v, o in v.opacity(o) } keyframes: { _ in
                        CubicKeyframe(0.2, duration: 0.09)
                        CubicKeyframe(0, duration: 1.1)
                    }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { n.marco = $0 }
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
}
