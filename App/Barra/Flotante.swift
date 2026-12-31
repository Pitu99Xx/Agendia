import AppKit
import SwiftUI

/// Una ventana transparente sobre lo que haya. Se puede escribir en ella sin traer Agendia delante.
final class Flotante: NSPanel {
    var alEscapar: () -> Void = {}
    private var escuchas: [Any] = []

    init<V: View>(_ marco: CGRect, _ vista: V) {
        super.init(contentRect: marco, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false; isReleasedWhenClosed = false
        level = .popUpMenu; hidesOnDeactivate = false; animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let v = Alojo(rootView: vista)
        v.sizingOptions = []
        contentView = v
        setFrame(marco, display: false)
    }

    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { alEscapar() }

    /// Un clic fuera avisa. Dentro de Agendia o en otra app, da igual. `salvo` es donde el clic ya tiene dueño.
    func escucharFuera(salvo: @escaping @MainActor (CGPoint) -> Bool = { _ in false }, _ accion: @escaping @MainActor () -> Void) {
        let botones: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        escuchas = [
            NSEvent.addGlobalMonitorForEvents(matching: botones) { _ in MainActor.assumeIsolated { if !salvo(NSEvent.mouseLocation) { accion() } } },
            NSEvent.addLocalMonitorForEvents(matching: botones) { [weak self] ev in
                MainActor.assumeIsolated { if ev.window !== self, !salvo(NSEvent.mouseLocation) { accion() } }
                return ev
            },
        ].compactMap { $0 }
    }

    func quitar() {
        escuchas.forEach(NSEvent.removeMonitor); escuchas = []
        orderOut(nil)
    }

    /// Los clics valen a la primera, aunque la app no esté delante.
    private final class Alojo<C: View>: NSHostingView<C> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true } }
}
