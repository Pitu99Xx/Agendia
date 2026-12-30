import AppKit
import SwiftUI

/// El desplazamiento lateral con el trackpad. El dedo mueve los días; al soltar, un muelle los lleva
/// al más cercano sin perder la velocidad, y se puede volver a coger en marcha.
@MainActor @Observable
final class Desliz: NSObject {
    /// Puntos hacia la derecha.
    private(set) var x = 0.0
    @ObservationIgnored var columna = 100.0
    /// En qué se mueve: días en semana, un día en Día, y pasos enteros en mes y año.
    @ObservationIgnored var modo = Agenda.Modo.semana
    @ObservationIgnored var quieto = false
    /// Dónde está el calendario en la ventana, con el origen arriba.
    @ObservationIgnored var zona = CGRect.zero
    @ObservationIgnored weak var agenda: Agenda?

    @ObservationIgnored private var eje = Eje.nada
    @ObservationIgnored private var recorrido = CGSize.zero
    @ObservationIgnored private var velocidad = 0.0
    @ObservationIgnored private var ultimo = 0.0
    @ObservationIgnored private var pasado = false
    @ObservationIgnored private var enlace: CADisplayLink?
    @ObservationIgnored private var muelle = (meta: 0.0, a: 0.0, b: 0.0, inicio: 0.0)

    @ObservationIgnored private var muescas = Muescas()

    private enum Eje { case nada, lateral, vertical }
    /// Días de sobra que hay cargados: antes de agotarlos se recoloca el origen.
    private var holgura: Double { modo == .dia ? 2 : 6 }
    private static let omega = 13.0

    /// Devuelve si se queda con el evento.
    func atender(_ ev: NSEvent) -> Bool {
        guard let alto = ev.window?.contentView?.bounds.height,
              zona.contains(CGPoint(x: ev.locationInWindow.x, y: alto - ev.locationInWindow.y)) else { return false }
        let dx = ev.scrollingDeltaX, dy = ev.scrollingDeltaY
        if ev.phase.contains(.began) || ev.phase.contains(.mayBegin) {
            eje = .nada; recorrido = .zero; velocidad = 0; pasado = false; ultimo = ev.timestamp
            return false
        }
        // La inercia la pone el muelle: la del sistema solo se deja pasar al desplazamiento vertical.
        if !ev.momentumPhase.isEmpty { return eje == .lateral || modo == .mes || modo == .ano }
        if ev.phase.isEmpty { return rueda(dx, dy, ev.timestamp) }

        if ev.phase.contains(.changed) {
            recorrido.width += dx; recorrido.height += dy
            if eje == .nada, max(abs(recorrido.width), abs(recorrido.height)) > 3 {
                eje = abs(recorrido.width) > abs(recorrido.height) ? .lateral : .vertical
                if eje == .lateral, modo == .dia || modo == .semana { agenda?.empezarADesplazar(); parar(); muescas.empezar(en: posicion); mover(recorrido.width - dx) }
            }
            if modo == .mes || modo == .ano { pasoEntero(); return true }
            guard eje == .lateral else { return false }
            let dt = max(ev.timestamp - ultimo, 0.004)
            ultimo = ev.timestamp
            velocidad = velocidad * 0.6 + dx / dt * 0.4
            mover(dx)
            return true
        }
        if ev.phase.contains(.ended) || ev.phase.contains(.cancelled), eje == .lateral, modo == .semana || modo == .dia {
            soltar(ev.timestamp - ultimo > 0.08 ? 0 : velocidad)
        }
        return false
    }

    /// Un ratón con rueda: cada muesca es un día.
    private func rueda(_ dx: Double, _ dy: Double, _ momento: Double) -> Bool {
        let mes = modo == .mes || modo == .ano
        guard abs(dx) > abs(dy) || mes else { return false }
        let d = abs(dx) > abs(dy) ? dx : dy
        guard d != 0, momento - ultimo > 0.12 else { return true }
        ultimo = momento
        if mes { agenda?.avanzar(d > 0 ? -1 : 1) } else { soltar(0, saltando: d > 0 ? 1 : -1) }
        return true
    }

    /// En mes y año, un gesto es un paso, en vertical o en horizontal.
    private func pasoEntero() {
        guard !pasado, eje != .nada else { return }
        let d = eje == .lateral ? recorrido.width : recorrido.height
        guard abs(d) > 40 else { return }
        pasado = true
        agenda?.avanzar(d > 0 ? -1 : 1)
    }

    private func mover(_ dx: Double) {
        x += dx
        if abs(x) > holgura * columna { recolocar() }
        agenda?.asomar(dias: -Int((x / columna).rounded()))
        if modo == .semana, muescas.cruza(posicion) { Toque.dia() }
    }

    /// El primer día a la vista, con decimales. No cambia al recolocar el origen.
    private var posicion: Double { Double(agenda?.camara.primero ?? 0) - x / columna }

    /// El origen pasa al día que está a la izquierda. En pantalla no se mueve nada.
    private func recolocar() {
        let k = Int((x / columna).rounded(.towardZero))
        guard k != 0 else { return }
        x -= Double(k) * columna
        agenda?.recolocar(dias: -k)
    }

    func parar() {
        enlace?.invalidate(); enlace = nil
        recolocar()
    }

    /// La vista va a cambiar: el origen pasa al día más cercano y lo que falte lo recorre `centrar`.
    func anular() {
        enlace?.invalidate(); enlace = nil
        eje = .nada; pasado = true
        let k = Int((x / columna).rounded())
        guard k != 0 else { return }
        x -= Double(k) * columna
        agenda?.recolocar(dias: -k)
    }
    func centrar() { if x != 0 { x = 0 } }

    private func soltar(_ v: Double, saltando salto: Int = 0) {
        let enCurso = enlace != nil ? muelle.meta / columna : x / columna
        enlace?.invalidate(); enlace = nil
        let cerca = (x / columna).rounded()
        var k = salto != 0 ? enCurso.rounded() + Double(salto) : ((x + v * 0.2) / columna).rounded()
        if modo == .dia {
            // Un toque rápido basta para pasar de día, pero nunca se pasan dos.
            if salto == 0, abs(v) > 350, k == cerca, (v > 0) == (x > cerca * columna) { k = cerca + (v > 0 ? 1 : -1) }
            k = min(max(k, cerca - 1), cerca + 1)
        }
        k = min(max(k, -9), 9)
        if modo == .dia { k = min(max(k, -3), 3) }
        let meta = k * columna
        guard !quieto, let pantalla = NSScreen.main else { x = meta; return terminar() }
        muelle = (meta, x - meta, v + Self.omega * (x - meta), CACurrentMediaTime())
        enlace = pantalla.displayLink(target: self, selector: #selector(avanzar(_:)))
        enlace?.add(to: .main, forMode: .common)
    }

    @objc private func avanzar(_ e: CADisplayLink) {
        let t = max(0, e.targetTimestamp - muelle.inicio), d = (muelle.a + muelle.b * t) * exp(-Self.omega * t)
        x = muelle.meta + d
        agenda?.asomar(dias: -Int((x / columna).rounded()))
        if t > 0.25, abs(d) < 0.3 { x = muelle.meta; terminar() }
    }

    private func terminar() {
        enlace?.invalidate(); enlace = nil
        agenda?.asomar(dias: -Int((x / columna).rounded()))
        recolocar()
    }
}

/// Sigue al dedo sin volver a pintar los eventos.
struct Deslizante: ViewModifier {
    let desliz: Desliz
    func body(content: Content) -> some View { content.modifier(Corrimiento(x: desliz.x, y: 0)) }
}

/// Corre la hoja entera: por semanas, por meses o con el dedo.
struct Hoja: ViewModifier {
    let agenda: Agenda
    let m: Medidas
    func body(content: Content) -> some View {
        content.modifier(Corrimiento(x: -agenda.corrido.width * m.columna, y: -agenda.corrido.height * m.fila)).modifier(Deslizante(desliz: agenda.desliz))
    }
}

/// Como `offset`, pero mueve lo ya pintado en vez de volver a colocar cada cosa.
struct Corrimiento: GeometryEffect {
    var x: Double
    var y: Double
    var animatableData: AnimatablePair<Double, Double> {
        get { .init(x, y) }
        set { x = newValue.first; y = newValue.second }
    }
    func effectValue(size: CGSize) -> ProjectionTransform { ProjectionTransform(CGAffineTransform(translationX: x, y: y)) }
}
