import AppKit
import Nucleo
import Observation
import SwiftUI
import UserNotifications

/// Los recordatorios marcados para sonar. Con Agendia abierta suenan hasta que se paran, aunque haya un modo de concentración.
/// Con Agendia cerrada los avisa el sistema, con el mismo sonido, durante medio minuto.
@MainActor @Observable
final class Alarmas {
    private(set) var sonando: [Elemento] = []
    /// No se han dado permisos para avisar con la app cerrada.
    private(set) var sinPermiso = false
    @ObservationIgnored var completar: (Elemento) -> Void = { _ in }
    @ObservationIgnored private var programadas: [String: (e: Elemento, cuando: Date)] = [:]
    @ObservationIgnored private var pospuestas: [String: Date] = [:]
    @ObservationIgnored private var reloj: DispatchSourceTimer?
    @ObservationIgnored private var sonido: NSSound?
    @ObservationIgnored private var ventana: NSPanel?
    @ObservationIgnored private var tope: Task<Void, Never>?
    /// Lo que tocaba antes de abrir la app ya lo ha avisado el sistema.
    @ObservationIgnored private var desde = Date.now
    private static let nombre = "Alarma.wav", prefijo = "alarma-"

    func programar(_ todos: [Elemento]) {
        let ahora = Date.now
        pospuestas = pospuestas.filter { $0.value > ahora }
        var nuevas: [String: (e: Elemento, cuando: Date)] = [:]
        for e in todos {
            let cuando = pospuestas[e.id] ?? e.inicio!.addingTimeInterval(Double(e.avisos.first ?? 0) * -60)
            if cuando > desde { nuevas[e.id] = (e, cuando) }
        }
        // Lo que se completa, se borra o se cambia de hora mientras suena deja de sonar.
        let vivos = sonando.filter { s in todos.contains { $0.id == s.id && $0.inicio == s.inicio } }
        if vivos.count != sonando.count { sonando = vivos; atender() }
        let iguales = nuevas.count == programadas.count && nuevas.allSatisfy { k, v in programadas[k].map { $0.cuando == v.cuando && $0.e.titulo == v.e.titulo } ?? false }
        guard !iguales else { return }
        programadas = nuevas
        esperar()
        pedirAlSistema()
    }

    func pedirPermiso() {
        Task {
            sinPermiso = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) != true
            pedirAlSistema()
        }
    }

    // MARK: Con la app abierta

    private func esperar() {
        reloj?.cancel(); reloj = nil
        guard let proxima = programadas.values.map(\.cuando).min() else { return }
        // Estricto: si no, el Mac puede retrasarlo para ahorrar batería.
        let t = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
        t.schedule(wallDeadline: .now() + max(0.05, proxima.timeIntervalSinceNow), leeway: .milliseconds(100))
        t.setEventHandler { [weak self] in MainActor.assumeIsolated { self?.tocar() } }
        t.resume()
        reloj = t
    }

    private func tocar() {
        let ahora = Date.now, tocan = programadas.values.filter { $0.cuando <= ahora }
        desde = ahora
        for x in tocan {
            programadas[x.e.id] = nil; pospuestas[x.e.id] = nil
            if !sonando.contains(where: { $0.id == x.e.id }) { sonando.append(x.e) }
        }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: tocan.map { Self.prefijo + $0.e.id })
        atender(); esperar()
    }

    func parar(_ e: Elemento) { sonando.removeAll { $0.id == e.id }; atender() }
    func hecho(_ e: Elemento) { parar(e); completar(e) }
    func posponer(_ e: Elemento, minutos n: Int) {
        parar(e)
        pospuestas[e.id] = .now + Double(n) * 60
        programadas[e.id] = (e, pospuestas[e.id]!)
        esperar(); pedirAlSistema()
    }

    private func atender() {
        guard !sonando.isEmpty else {
            sonido?.stop(); sonido = nil; tope?.cancel()
            let v = ventana
            ventana = nil
            // La tarjeta se va animada antes de quitar la ventana.
            Task { try? await Task.sleep(for: .milliseconds(450)); v?.orderOut(nil) }
            return
        }
        if ventana == nil { ventana = AlarmaVista.ventana(self) }
        ventana?.orderFrontRegardless()
        guard sonido == nil else { return }
        sonido = Bundle.main.url(forResource: "Alarma", withExtension: "wav").flatMap { NSSound(contentsOf: $0, byReference: true) }
        sonido?.loops = true
        sonido?.play()
        // Si no hay nadie, a los cinco minutos se calla. La tarjeta se queda.
        tope = Task {
            try? await Task.sleep(for: .seconds(300))
            if !Task.isCancelled { sonido?.stop() }
        }
    }

    // MARK: Con la app cerrada

    /// Van tres segundos más tarde: si Agendia está abierta, suena ella y los retira a tiempo.
    private func pedirAlSistema() {
        let c = UNUserNotificationCenter.current(), proximas = programadas.values.sorted { $0.cuando < $1.cuando }.prefix(40)
        Task {
            let viejas = await c.pendingNotificationRequests().map(\.identifier).filter { $0.hasPrefix(Self.prefijo) }
            c.removePendingNotificationRequests(withIdentifiers: viejas)
            guard !proximas.isEmpty else { return }
            let estado = await c.notificationSettings().authorizationStatus
            sinPermiso = estado == .denied
            guard estado == .authorized else { return }
            for x in proximas {
                let n = UNMutableNotificationContent()
                n.title = x.e.titulo
                n.body = x.e.inicio.map { Cuando.texto($0, conHora: true, ahora: x.cuando) } ?? ""
                n.sound = UNNotificationSound(named: UNNotificationSoundName(Self.nombre))
                let partes = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: x.cuando + 3)
                try? await c.add(UNNotificationRequest(identifier: Self.prefijo + x.e.id, content: n, trigger: UNCalendarNotificationTrigger(dateMatching: partes, repeats: false)))
            }
        }
    }
}

/// La tarjeta que baja desde arriba y se queda hasta que se atiende. No quita el sitio a lo que se esté haciendo.
struct AlarmaVista: View {
    let alarmas: Alarmas
    static let tamano = CGSize(width: 420, height: 440)

    var body: some View {
        VStack(spacing: 10) {
            ForEach(alarmas.sonando.prefix(3)) { e in
                Tarjeta(e: e, alarmas: alarmas)
                    .transition(.offset(y: -36).combined(with: .scale(scale: 0.9, anchor: .top)).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .frame(width: Self.tamano.width, height: Self.tamano.height, alignment: .top)
        .animation(.suave, value: alarmas.sonando.map(\.id))
    }

    static func ventana(_ alarmas: Alarmas) -> NSPanel {
        let p = NSPanel(contentRect: NSRect(origin: .zero, size: tamano), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false; p.isReleasedWhenClosed = false
        p.level = .statusBar; p.hidesOnDeactivate = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        p.contentView = Alojo(rootView: Entrada(alarmas: alarmas))
        if let z = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame { p.setFrameOrigin(NSPoint(x: z.midX - tamano.width / 2, y: z.maxY - tamano.height)) }
        return p
    }

    /// Los clics valen a la primera, aunque la app no esté delante.
    private final class Alojo<C: View>: NSHostingView<C> { override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true } }

    /// La ventana nace vacía y la tarjeta entra después: así se ve llegar.
    private struct Entrada: View {
        let alarmas: Alarmas
        @State private var dentro = false
        var body: some View {
            ZStack { if dentro { AlarmaVista(alarmas: alarmas).transition(.offset(y: -60).combined(with: .opacity)) } }
                .frame(width: tamano.width, height: tamano.height)
                .onAppear { trasPintar { withAnimation(.amplio) { dentro = true } } }
        }
    }

    private struct Tarjeta: View {
        let e: Elemento
        let alarmas: Alarmas
        @Environment(\.accessibilityReduceMotion) private var quieto

        var body: some View {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 13) {
                    Image(systemName: "bell.fill").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .symbolEffect(.wiggle, options: .repeat(.continuous), isActive: !quieto)
                        .frame(width: 42, height: 42).background(Color(e.coleccion.tinte), in: .circle)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(e.titulo).font(.system(size: 17, weight: .bold)).lineLimit(2)
                        Text([e.inicio?.hora, e.coleccion.nombre].compactMap { $0 }.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    Menu {
                        ForEach([5, 10, 30, 60], id: \.self) { n in Button("En \(Texto.duracion(n))") { alarmas.posponer(e, minutos: n) } }
                    } label: { rotulo("Posponer") } primaryAction: { alarmas.posponer(e, minutos: 10) }
                        .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).help("Diez minutos. Mantén pulsado para elegir otro tiempo.")
                    Button { alarmas.hecho(e) } label: { rotulo("Hecho") }.buttonStyle(.plain)
                    Button { alarmas.parar(e) } label: {
                        Text("Parar").frame(maxWidth: .infinity).frame(height: 38).foregroundStyle(Color.ahoraTexto).background(Color.ahora, in: .capsule).contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                }
                .font(.system(size: 13.5, weight: .semibold))
            }
            .padding(16)
            .background(Color.tarjeta.opacity(0.55), in: .rect(cornerRadius: 28))
            .glassEffect(.regular, in: .rect(cornerRadius: 28))
            .shadow(color: .black.opacity(0.22), radius: 18, y: 10)
        }

        private func rotulo(_ t: String) -> some View {
            Text(t).frame(maxWidth: .infinity).frame(height: 38).background(Color.marca, in: .capsule).contentShape(.capsule)
        }
    }
}
