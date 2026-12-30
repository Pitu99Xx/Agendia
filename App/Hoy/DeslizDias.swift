import AppKit

/// Deslizar con dos dedos sobre los días de Hoy: cada tramo pasa un día, con un toque del trackpad.
/// Los días no se mueven, se mueve la marca: va hacia donde van los dedos. En el calendario es al revés, porque allí se arrastran los días.
@MainActor
final class DeslizDias {
    private static let tramo = 46.0
    /// Dónde están los días en la ventana, con el origen arriba.
    var zona = CGRect.zero
    private var recorrido = CGSize.zero
    private var pasados = 0
    private var muescas = Muescas()
    private var lateral: Bool?

    /// Devuelve si se queda con el evento.
    func atender(_ ev: NSEvent, pasar: (Int) -> Void) -> Bool {
        if ev.phase.contains(.began) || ev.phase.contains(.mayBegin) { lateral = nil; recorrido = .zero; pasados = 0; return false }
        // Sin inercia: los días cambian solo mientras los dedos se mueven.
        if !ev.momentumPhase.isEmpty { return lateral == true }
        guard ev.phase.contains(.changed) else { return false }
        if lateral == nil {
            guard let alto = ev.window?.contentView?.bounds.height,
                  zona.contains(CGPoint(x: ev.locationInWindow.x, y: alto - ev.locationInWindow.y)) else { lateral = false; return false }
        }
        guard lateral != false else { return false }
        recorrido.width += ev.scrollingDeltaX; recorrido.height += ev.scrollingDeltaY
        if lateral == nil {
            guard max(abs(recorrido.width), abs(recorrido.height)) > 3 else { return false }
            lateral = abs(recorrido.width) > abs(recorrido.height)
            muescas.empezar(en: 0)
            if lateral == false { return false }
        }
        let posicion = recorrido.width / Self.tramo
        if muescas.cruza(posicion) {
            let n = Int(posicion.rounded()) - pasados
            pasados += n
            pasar(n)
            Toque.dia()
        }
        return true
    }
}
