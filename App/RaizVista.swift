import Nucleo
import SwiftUI

struct RaizVista: View {
    @Environment(Modelo.self) private var modelo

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
        .task { await modelo.cuenta.abrir() }
    }
}

struct DentroVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var quieto

    /// Lo que sale se va antes y se mueve menos que lo que llega.
    private var paso: AnyTransition {
        let s = Double(modelo.sentidoSeccion)
        return quieto ? .opacity : .asymmetric(insertion: .offset(y: 26 * s).combined(with: .opacity),
                                               removal: .offset(y: -14 * s).combined(with: .opacity).animation(.easeOut(duration: 0.16)))
    }

    var body: some View {
        @Bindable var modelo = modelo
        NavigationSplitView {
            List(selection: $modelo.seccion) {
                ForEach(Seccion.allCases) { Label($0.rawValue, systemImage: $0.icono).tag($0) }
                if modelo.seccion == .calendario {
                    CalendariosLista(agenda: modelo.agenda)
                } else if !modelo.listas.isEmpty {
                    Section("Listas") {
                        ForEach(modelo.listas) { lista in
                            Label { Text(lista.nombre) } icon: {
                                Circle().fill(Color(lista.tinte)).frame(width: 9, height: 9)
                            }
                            .selectionDisabled()
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Menu(modelo.cuenta.sesion?.correo ?? "") {
                    Button("Cerrar sesión") { modelo.cuenta.salir() }
                }
                .menuStyle(.borderlessButton).foregroundStyle(.secondary).padding(14)
            }
            .navigationSplitViewColumnWidth(232)
        } detail: {
            ZStack {
            if modelo.vista == .pruebas {
                PruebasVista(mac: modelo.mac).transition(paso)
            } else if !modelo.permisos.completos {
                PermisosVista().transition(paso)
            } else if modelo.vista == .calendario {
                CalendarioVista(agenda: modelo.agenda).transition(paso)
            } else {
                HoyVista().transition(paso)
            }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.fondo.ignoresSafeArea())
        }
        .animation(.suave, value: modelo.seccion)
        .task(id: modelo.seccion) { await modelo.cambiarSeccion() }
        .task { await modelo.cargar() }
        .task { await modelo.vigilarCambios() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await modelo.cargar() }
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
