import AppKit
import Nucleo
import Observation
import SwiftUI

/// Añadir desde cualquier app: ⌥Espacio, escribir y seguir con lo que se estaba haciendo.
@MainActor @Observable
final class Rapido {
    enum Paso { case fuera, dentro, volando }
    private(set) var paso = Paso.fuera
    /// Hasta dónde vuela al guardar, desde el centro del panel.
    private(set) var destino = CGSize.zero
    private(set) var escala = CGSize(width: 1, height: 1)
    var marco = CGRect.zero
    @ObservationIgnored weak var barra: BarraMenus?
    @ObservationIgnored private var panel: Flotante?

    func alternar() { panel == nil ? abrir() : cerrar() }

    /// La ventana ocupa la pantalla para que el panel pueda llegar volando hasta la barra de menús. Lo transparente no estorba.
    private func abrir() {
        guard let barra, let p = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main else { return }
        escala = CGSize(width: 1, height: 1); destino = .zero
        let v = Flotante(p.frame, RapidoVista(rapido: self, modelo: barra.modelo, arriba: p.frame.height * 0.2))
        v.alEscapar = { [weak self] in self?.cerrar() }
        v.escucharFuera { [weak self] in self?.cerrar() }
        panel = v
        v.orderFrontRegardless(); v.makeKey()
        trasPintar { [self] in withAnimation(.suave) { paso = .dentro } }
    }

    func cerrar() {
        guard let v = panel, paso != .volando else { return }
        panel = nil
        withAnimation(.easeIn(duration: 0.15)) { paso = .fuera }
        Task { try? await Task.sleep(for: .milliseconds(180)); v.quitar() }
    }

    /// Guardado: el panel se recoge en el icono de la barra de menús.
    func volar(_ aviso: String) {
        guard let v = panel, let barra else { return }
        let a = marco, p = v.screen ?? NSScreen.main
        if let p, let b = barra.icono(en: p) {
            // En la pantalla se cuenta desde abajo; en la ventana, desde arriba.
            destino = CGSize(width: b.midX - p.frame.minX - a.midX, height: p.frame.maxY - b.midY - a.midY)
            escala = CGSize(width: b.width / max(1, a.width), height: b.height / max(1, a.height))
        } else { destino = CGSize(width: 0, height: -a.maxY); escala = CGSize(width: 0.6, height: 0.6) }
        paso = .volando
        Task {
            try? await Task.sleep(for: .milliseconds(430))
            barra.recibir(aviso)
            try? await Task.sleep(for: .milliseconds(200))
            panel = nil; paso = .fuera
            v.quitar()
        }
    }
}

struct RapidoVista: View {
    let rapido: Rapido
    let modelo: Modelo
    let arriba: Double
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        let volando = rapido.paso == .volando
        ZStack(alignment: .top) {
            if rapido.paso != .fuera {
                Panel(rapido: rapido, modelo: modelo)
                    .opacity(volando ? 0 : 1)
                    .animation(volando ? .easeIn(duration: 0.12) : nil, value: volando)
                    .frame(width: 680)
                    .background(Color.tarjeta.opacity(0.55), in: .rect(cornerRadius: 30))
                    .glassEffect(.regular, in: .rect(cornerRadius: 30))
                    .shadow(color: .black.opacity(0.26), radius: 30, y: 18)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { if rapido.paso == .dentro { rapido.marco = $0 } }
                    .scaleEffect(volando && !quieto ? rapido.escala : CGSize(width: 1, height: 1))
                    .offset(volando && !quieto ? rapido.destino : .zero)
                    .animation(.suave, value: volando)
                    .opacity(volando ? 0 : 1)
                    .animation(.easeIn(duration: 0.19).delay(volando ? 0.23 : 0), value: volando)
                    .transition(.asymmetric(insertion: .scale(scale: quieto ? 1 : 0.9).combined(with: .offset(y: quieto ? 0 : -14)).combined(with: .opacity), removal: .scale(scale: 0.96).combined(with: .opacity)))
            }
        }
        .padding(.top, arriba)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
    }

    private struct Panel: View {
        let rapido: Rapido
        let modelo: Modelo
        @State private var texto = ""
        @State private var tipo = Elemento.Tipo.recordatorio
        @State private var otra = false
        @State private var temblor = 0
        @State private var fallo: String?
        @State private var guardando = false
        @FocusState private var dentro: Bool

        var body: some View {
            let cs = tipo == .evento ? modelo.agenda.editables : modelo.recordatorios.listas.filter(\.editable)
            let f = Frase(texto, colecciones: cs)
            let p = Propuesta(f, tipo: tipo, en: f.coleccion ?? (tipo == .evento ? modelo.agenda.calendarioPropuesto : modelo.recordatorios.habitual), otra: otra, paraHoy: true)
            VStack(alignment: .leading, spacing: 14) {
                CampoFrase(texto: $texto, frase: f, pista: "Llamar a Andrea mañana a las 9 @Trabajo !!", letra: 24, dentro: $dentro) { guardar(f, p) }
                    .modifier(Temblor(veces: temblor))
                    .aparece(0, espera: 0.07)
                HStack(alignment: .bottom, spacing: 10) {
                    fichas(f, p).frame(maxWidth: .infinity, minHeight: 34, alignment: .leading)
                    Button { guardar(f, p) } label: {
                        Image(systemName: "return").font(.system(size: 14, weight: .bold)).foregroundStyle(Color.ahoraTexto)
                            .frame(width: 36, height: 36).background(Color.ahora, in: .circle).contentShape(.circle)
                    }
                    .buttonStyle(.plain).opacity(f.titulo.isEmpty ? 0.4 : 1).accessibilityLabel("Guardar")
                }
                if let fallo { Text(fallo).font(.system(size: 13)).foregroundStyle(.red).transition(.fila) }
            }
            .padding(.init(top: 24, leading: 26, bottom: 16, trailing: 18))
            .animation(.vivo, value: f)
            .animation(.vivo, value: tipo)
            .animation(.vivo, value: otra)
            .animation(.suave, value: fallo)
            .onAppear { trasPintar { dentro = true } }
            .onChange(of: texto) { fallo = nil }
            .onExitCommand { rapido.cerrar() }
        }

        private func fichas(_ f: Frase, _ p: Propuesta) -> some View {
            Flujo(hueco: 8) {
                Button { tipo = tipo == .recordatorio ? .evento : .recordatorio; otra = false; dentro = true } label: {
                    FichaEntendida(icono: tipo == .recordatorio ? "checkmark.square" : "calendar", texto: tipo == .recordatorio ? "Recordatorio" : "Evento")
                }
                .buttonStyle(.plain).help("Cambiar a evento o recordatorio")
                if !texto.isEmpty {
                    let cuando = [f.dia.map { Cuando.texto($0, conHora: false, ahora: .now) }, f.empieza.map { _ in f.horas(tipo) }].compactMap { $0 }.joined(separator: ", ")
                    if !cuando.isEmpty { FichaEntendida(icono: tipo == .evento ? "clock" : "bell", texto: cuando) }
                    if let s = p.supuesto {
                        Button { otra.toggle(); dentro = true } label: { FichaGris(texto: s, cambia: p.cambia) }.buttonStyle(.plain).disabled(!p.cambia).transition(.ficha)
                    }
                    if f.ritmo != .nunca { FichaEntendida(icono: "repeat", texto: f.ritmo.nombre) }
                    if let c = f.coleccion { FichaEntendida(icono: "list.bullet", texto: c.nombreVisible) } else if let c = p.coleccion { FichaGris(texto: c.nombreVisible).transition(.ficha) }
                    if tipo == .recordatorio {
                        if f.prioridad != .ninguna { FichaEntendida(icono: "flag", texto: f.prioridad.nombre) }
                        ForEach(f.etiquetas, id: \.self) { FichaEntendida(icono: "tag", texto: $0) }
                    }
                }
            }
        }

        private func guardar(_ f: Frase, _ p: Propuesta) {
            guard !guardando else { return }
            guard !f.titulo.isEmpty else { temblor += 1; trasPintar { dentro = true }; return }
            guard let e = p.e else { fallo = (tipo == .evento ? ErrorAgenda.sinCalendario : .sinLista).localizedDescription; temblor += 1; return }
            guardando = true
            Task {
                do { rapido.volar("Añadido: \(try await modelo.apuntar(e, etiquetas: tipo == .recordatorio ? f.etiquetas : []))") } catch { fallo = error.localizedDescription; temblor += 1; guardando = false }
            }
        }
    }
}
