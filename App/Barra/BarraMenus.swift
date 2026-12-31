import AppKit
import Carbon.HIToolbox
import Nucleo
import Observation
import SwiftUI

/// Agendia en la barra de menús: lo que está pasando, el resumen de hoy y añadir desde cualquier app.
@MainActor @Observable
final class BarraMenus {
    let modelo: Modelo
    /// Junto al icono. Un aviso ocupa su sitio un momento.
    private(set) var texto: String?
    /// Cada vez que llega algo nuevo, el icono late.
    private(set) var latido = 0
    private(set) var ahora = Date.now
    private(set) var abierta = false
    let rapido = Rapido()
    @ObservationIgnored private var cosa: NSStatusItem?
    @ObservationIgnored private var panel: Flotante?
    @ObservationIgnored private var atajo: AtajoGlobal?
    @ObservationIgnored private var reloj: Timer?
    @ObservationIgnored private var diciendo = false

    static let ancho = 300.0, margen = 44.0

    init(modelo: Modelo) { self.modelo = modelo }

    /// Está mientras haya sesión.
    func empezar() {
        rapido.barra = self
        atajo = AtajoGlobal(tecla: kVK_Space, modificadores: optionKey) { [weak self] in self?.anadir() }
        if atajo?.fallo != noErr { NSLog("Agendia: ⌥Espacio no está disponible (%d)", atajo?.fallo ?? 0) }
        let t = Timer(fire: Date(timeIntervalSinceReferenceDate: (Date.now.timeIntervalSinceReferenceDate / 60).rounded(.up) * 60), interval: 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.pasarMinuto() }
        }
        t.tolerance = 0.5
        RunLoop.main.add(t, forMode: .common)
        reloj = t
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.modelo.pasarMedianoche() } }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.pasarMinuto() } }
        seguir()
    }

    private func pasarMinuto() { ahora = .now; modelo.pasarMedianoche(); poner(); if modelo.permisos.completos, modelo.fuente === modelo.mac, modelo.cuenta.sesion != nil { modelo.meteo.refrescar() } }

    /// Cambia cuando cambia el día o la sesión, no solo cada minuto.
    private func seguir() {
        withObservationTracking { _ = modelo.hoy; _ = modelo.cuenta.sesion } onChange: { [weak self] in
            Task { @MainActor in self?.seguir() }
        }
        if modelo.cuenta.sesion == nil { cerrar(); if let c = cosa { NSStatusBar.system.removeStatusItem(c); cosa = nil } } else if cosa == nil { crearIcono() }
        ahora = .now
        poner()
    }

    // MARK: El icono

    private func crearIcono() {
        let c = NSStatusBar.system.statusItem(withLength: 28)
        guard let b = c.button else { return }
        let v = Mudo(rootView: IconoVista(barra: self))
        v.sizingOptions = []
        v.frame = b.bounds; v.autoresizingMask = [.width, .height]
        b.addSubview(v)
        b.target = self; b.action = #selector(pulsar)
        b.sendAction(on: [.leftMouseDown, .rightMouseDown])
        cosa = c
    }

    /// El clic es del botón del sistema, no de lo dibujado encima.
    private final class Mudo<C: View>: NSHostingView<C> { override func hitTest(_ p: NSPoint) -> NSView? { nil } }

    @objc private func pulsar() { panel == nil ? abrir() : cerrar() }

    private func poner() { if !diciendo { escribir(modelo.permisos.completos || modelo.fuente !== modelo.mac ? modelo.hoy.rotulo(ahora) : nil) } }

    private func escribir(_ t: String?) {
        guard let c = cosa else { texto = t; return }
        let letra = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let ancho = t.map { ceil(($0 as NSString).size(withAttributes: [.font: letra]).width) + 7 } ?? 0
        c.length = 18 + ancho + 12
        c.button?.setAccessibilityLabel(["Agendia", t].compactMap { $0 }.joined(separator: ": "))
        c.button?.toolTip = t == nil ? "Agendia" : nil
        withAnimation(.suave) { texto = t }
    }

    /// Dónde está el icono, en la pantalla `p`. Si allí no se ve la barra de menús, no hay sitio al que ir.
    func icono(en p: NSScreen) -> CGRect? {
        guard let w = cosa?.button?.window, let suya = w.screen ?? NSScreen.screens.first, p.visibleFrame.maxY < p.frame.maxY - 4 else { return nil }
        let r = w.frame.offsetBy(dx: p.frame.maxX - suya.frame.maxX, dy: p.frame.maxY - suya.frame.maxY)
        return p.frame.insetBy(dx: -2, dy: -2).contains(r) ? r : nil
    }

    // MARK: El resumen

    private func abrir() {
        guard let w = cosa?.button?.window, let p = w.screen ?? NSScreen.main else { return }
        ahora = .now
        let m = Self.margen, tamano = CGSize(width: Self.ancho + 2 * m, height: 480)
        // Pegado a la derecha del icono, sin salirse de la pantalla.
        let derecha = min(max(w.frame.maxX, p.frame.minX + Self.ancho + 8), p.frame.maxX - 8)
        let x = derecha + m - tamano.width, y = w.frame.minY - 6
        let v = Flotante(CGRect(x: x, y: y - tamano.height, width: tamano.width, height: tamano.height),
                         ResumenVista(barra: self, nace: UnitPoint(x: (w.frame.midX - (derecha - Self.ancho)) / Self.ancho, y: -0.02)))
        v.alEscapar = { [weak self] in self?.cerrar() }
        v.escucharFuera(salvo: { [weak self] p in self?.cosa?.button?.window?.frame.contains(p) ?? false }) { [weak self] in self?.cerrar() }
        panel = v
        cosa?.button?.highlight(true)
        v.orderFrontRegardless(); v.makeKey()
        trasPintar { [self] in withAnimation(.suave) { abierta = true } }
    }

    func cerrar() {
        guard let v = panel else { return }
        panel = nil
        cosa?.button?.highlight(false)
        withAnimation(.easeIn(duration: 0.14)) { abierta = false }
        Task { try? await Task.sleep(for: .milliseconds(170)); v.quitar() }
    }

    func abrirAgendia(_ e: Elemento? = nil) {
        cerrar()
        modelo.traerVentana()
        if let e { modelo.ensenar(e) }
    }

    // MARK: Añadir

    private func anadir() {
        // Sin sesión o sin permisos no hay dónde guardarlo: se abre la app, que lo explica.
        guard modelo.cuenta.sesion != nil, modelo.permisos.completos || modelo.fuente !== modelo.mac else { return modelo.traerVentana() }
        cerrar()
        rapido.alternar()
    }

    /// Lo nuevo ha llegado al icono: late y lo dice.
    func recibir(_ aviso: String) {
        latido += 1
        diciendo = true
        escribir(aviso)
        Task {
            try? await Task.sleep(for: .milliseconds(1900))
            diciendo = false
            poner()
        }
    }
}

private struct IconoVista: View {
    let barra: BarraMenus

    var body: some View {
        HStack(spacing: 7) {
            LogoBarra().frame(width: 18, height: 18)
                .keyframeAnimator(initialValue: 1.0, trigger: barra.latido) { v, e in v.scaleEffect(e) } keyframes: { _ in
                    CubicKeyframe(1.35, duration: 0.13)
                    SpringKeyframe(1, duration: 0.42, spring: Spring(response: 0.44, dampingRatio: 0.7))
                }
            if let t = barra.texto { Rueda(t).font(.system(size: 13, weight: .medium)).monospacedDigit().lineLimit(1).fixedSize().transition(.opacity) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(.leading, 6)
        .accessibilityHidden(true)
    }
}

/// El logo del color de la barra de menús, con el punto azul.
private struct LogoBarra: View {
    var body: some View {
        Canvas { c, t in
            c.scaleBy(x: t.width / 540, y: t.height / 540)
            c.translateBy(x: -272, y: -242)
            func barra(_ x: Double, _ y: Double, _ ancho: Double, _ alto: Double) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: ancho, height: alto), cornerRadius: min(ancho, alto) / 2) }
            c.fill(barra(310, 242, 40, 540), with: .color(.primary.opacity(0.5)))
            c.fill(barra(452, 272, 250, 92), with: .color(.primary.opacity(0.5)))
            c.fill(barra(452, 452, 330, 120), with: .color(.primary))
            c.fill(barra(452, 660, 190, 92), with: .color(.primary.opacity(0.5)))
            c.fill(barra(264, 446, 132, 132), with: .color(.accentColor))
        }
    }
}

/// Nace del icono: lo que está pasando, lo siguiente y la puerta a la app.
struct ResumenVista: View {
    let barra: BarraMenus
    let nace: UnitPoint

    var body: some View {
        ZStack(alignment: .top) {
            if barra.abierta {
                contenido.frame(width: BarraMenus.ancho)
                    .transition(.asymmetric(insertion: .scale(scale: 0.72, anchor: nace).combined(with: .opacity.animation(.easeOut(duration: 0.12))), removal: .scale(scale: 0.93, anchor: nace).combined(with: .opacity)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var contenido: some View {
        let dia = barra.modelo.hoy, actual = dia.ahora(barra.ahora), proximos = dia.proximos(barra.ahora)
        return VStack(spacing: 0) {
            if let actual { AhoraBarra(e: actual, momento: barra.ahora) }
            VStack(spacing: 0) {
                if proximos.isEmpty {
                    Text(actual == nil ? "Nada más por hoy." : "Después, nada más por hoy.").font(.system(size: 14)).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading).frame(height: 36).padding(.horizontal, 8).turno(0)
                }
                ForEach(Array(proximos.enumerated()), id: \.element.id) { i, e in Siguiente(e: e) { barra.abrirAgendia(e) }.turno(i) }
            }
            .padding(.top, actual == nil ? 0 : 10).padding(.bottom, 10)
            Button { barra.abrirAgendia() } label: {
                Text("Abrir Agendia").font(.system(size: 14, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 40).background(Color.filaFicha, in: .capsule).contentShape(.capsule)
            }
            .buttonStyle(.plain).turno(max(1, proximos.count))
        }
        .padding(12)
        .background(Color.tarjeta.opacity(0.55), in: .rect(cornerRadius: 28))
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .shadow(color: .black.opacity(0.2), radius: 18, y: 10)
    }

    private struct Siguiente: View {
        let e: Elemento
        let accion: () -> Void
        @State private var encima = false

        var body: some View {
            Button(action: accion) {
                HStack(spacing: 11) {
                    Text(e.inicio?.hora ?? "").font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary).frame(width: 40, alignment: .leading)
                    Capsule().fill(Color(e.coleccion.tinte)).frame(width: 3, height: 16)
                    Text(e.titulo).font(.system(size: 14, weight: .medium)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8).frame(height: 36)
                .background(Color.marca.opacity(encima ? 1 : 0), in: .rect(cornerRadius: 12)).contentShape(.rect)
            }
            .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        }
    }
}

private extension View {
    func turno(_ i: Int) -> some View { aparece(i, espera: 0.07, escalon: 0.026, desde: CGSize(width: 0, height: -8)) }
}

private struct AhoraBarra: View {
    let e: Elemento
    let momento: Date
    @State private var lleno = false

    var body: some View {
        let inicio = e.inicio ?? momento, fin = e.fin ?? momento, total = max(1, fin.timeIntervalSince(inicio))
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text("Ahora")
                Spacer()
                Rueda("Quedan \(Texto.duracion(Dia.minutos(momento, fin)))").monospacedDigit()
            }
            .font(.system(size: 12.5)).opacity(0.7)
            HStack(spacing: 8) {
                Text(e.titulo).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
                if let u = e.videollamada { BotonUnirse(u: u, color: .ahoraTexto) }
            }
            Capsule().fill(Color.ahoraTexto.opacity(0.22)).frame(height: 5)
                .overlay { Capsule().fill(Color.ahoraTexto).scaleEffect(x: lleno ? min(1, max(0, momento.timeIntervalSince(inicio) / total)) : 0, anchor: .leading) }
                .clipShape(.capsule).padding(.top, 9).accessibilityHidden(true)
        }
        .padding(.horizontal, 16).padding(.vertical, 14)
        .foregroundStyle(Color.ahoraTexto)
        .background(Color.ahora, in: .rect(cornerRadius: 18))
        .onAppear { trasPintar { withAnimation(.timingCurve(0.2, 0.7, 0.1, 1, duration: 0.8).delay(0.08)) { lleno = true } } }
        .animation(.sereno, value: momento)
    }
}
