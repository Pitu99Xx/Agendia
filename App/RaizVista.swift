import Nucleo
import SwiftUI

struct RaizVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.openWindow) private var abrir

    var body: some View {
        ZStack {
            Color.fondo.ignoresSafeArea()
            switch modelo.cuenta.estado {
            case .abriendo: Color.clear
            case .fuera: EntradaVista().transition(.scale(scale: 0.96).combined(with: .opacity))
            case .dentro: DentroVista().transition(.opacity)
            }
        }
        .animation(.amplio, value: modelo.cuenta.sesion?.usuario)
        .animation(.amplio, value: modelo.cuenta.estado == .abriendo)
        .onAppear { modelo.traerVentana = { NSApp.activate(); abrir(id: "principal") }; modelo.vivir() }
    }
}

struct DentroVista: View {
    @Environment(Modelo.self) private var modelo
    /// Las secciones se quedan hechas: cambiar de una a otra no crea nada en mitad de la animación.
    @State private var hechas: Set<Seccion> = [.hoy]

    var body: some View {
        NavigationSplitView {
            BarraLateral(modelo: modelo).navigationSplitViewColumnWidth(232)
        } detail: {
            ZStack {
                ForEach(Seccion.allCases.filter { hechas.contains($0) || $0 == modelo.seccion }) { s in
                    contenido(s)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .environment(\.llegada, modelo.llegadas[s] ?? 0)
                        .environment(\.aLaVista, modelo.seccion == s)
                        .modifier(Escena(activa: modelo.seccion == s, sentido: modelo.sentidoSeccion))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { modelo.zona = $0 }
            .overlay {
                BarraComando(modelo: modelo)
                AvisoVista(aviso: modelo.aviso, deshacer: modelo.pulsarAviso).padding(.bottom, 82).frame(maxHeight: .infinity, alignment: .bottom)
            }
            .background(Color.fondo.ignoresSafeArea())
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .overlay { ComandoCapa(modelo: modelo) }
        .overlay { PreguntaCarpeta(k: modelo.cuaderno) }
        .modifier(PreguntaAgenda(agenda: modelo.agenda))
        .modifier(PreguntaArchivos(k: modelo.cuaderno))
        .environment(modelo.nacimiento)
        .modifier(Teclas(modelo: modelo))
        .background { Atajos(modelo: modelo) }
        .onChange(of: modelo.seccion) { hechas.insert(modelo.seccion) }
        .task {
            await modelo.cargar()
            try? await Task.sleep(for: .milliseconds(500))
            hechas.insert(.calendario)
            try? await Task.sleep(for: .milliseconds(300))
            hechas.insert(.recordatorios)
            hechas.insert(.notas)
        }
        .onChange(of: modelo.cuenta.sesion?.usuario, initial: true) { modelo.usarCuenta() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            modelo.sincronizar()
            Task { await modelo.cargar() }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in modelo.cuaderno.guardarYa() }
    }

    @ViewBuilder private func contenido(_ s: Seccion) -> some View {
        if s == .pruebas {
            PruebasVista(mac: modelo.mac)
        } else if !modelo.permisos.completos {
            PermisosVista()
        } else if s == .calendario {
            CalendarioVista(agenda: modelo.agenda, periodos: modelo.periodos)
        } else if s == .recordatorios {
            RecordatoriosVista(modelo: modelo)
        } else if s == .notas {
            NotasVista(modelo: modelo)
        } else {
            HoyVista()
        }
    }
}

struct PermisosVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.openURL) private var abrir

    var body: some View {
        VStack(spacing: 14) {
            Text("Conecta tu día").font(.system(size: 28, weight: .bold))
            Text("Agendia lee los calendarios y recordatorios que ya tienes en este Mac.")
                .foregroundStyle(.secondary)
            if modelo.permisos.sinPreguntar {
                Button("Dar acceso") { Task { await modelo.pedirPermisos() } }
                    .buttonStyle(.glassProminent).controlSize(.large)
            } else {
                Text("Falta un permiso. Actívalo en Ajustes del Sistema, en Privacidad y seguridad.")
                    .foregroundStyle(.secondary)
                Button("Abrir Ajustes del Sistema") {
                    abrir(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                }
                .buttonStyle(.glass).controlSize(.large)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
