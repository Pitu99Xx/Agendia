import AppKit
import SwiftUI

/// Retroceso, Intro y Esc para el evento seleccionado. Se escuchan en la ventana, y no con atajos,
/// para que funcionen aunque el foco siga en la barra lateral.
struct Teclas: ViewModifier {
    let agenda: Agenda
    @State private var escucha: Any?

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard escucha == nil else { return }
                escucha = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [agenda] ev in
                    MainActor.assumeIsolated { Self.atender(ev, agenda) } ? nil : ev
                }
            }
            .onDisappear { escucha.map(NSEvent.removeMonitor); escucha = nil }
    }

    private static func atender(_ ev: NSEvent, _ agenda: Agenda) -> Bool {
        // Con la ficha abierta o escribiendo, las teclas son del texto.
        guard agenda.seleccion != nil, agenda.edicion == nil, agenda.pregunta == nil,
              ev.modifierFlags.isDisjoint(with: [.command, .option, .control]),
              ev.window?.isKeyWindow == true, ev.window?.attachedSheet == nil, !(ev.window?.firstResponder is NSText) else { return false }
        switch ev.keyCode {
        case 51, 117:
            // Mantenerla pulsada no debe borrar nada más.
            if !ev.isARepeat { agenda.eliminarSeleccion() }
        case 36, 76: agenda.abrirSeleccion()
        case 53: agenda.soltar()
        default: return false
        }
        return true
    }
}
