import SwiftUI

@main
struct AgendiaApp: App {
    @NSApplicationDelegateAdaptor private var delegado: Delegado

    var body: some Scene {
        Window("Agendia", id: "principal") {
            RaizVista()
                .environment(delegado.modelo)
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 750)
    }
}

/// Agendia sigue en la barra de menús aunque se cierre la ventana.
@MainActor
final class Delegado: NSObject, NSApplicationDelegate {
    let modelo = Modelo()
    private lazy var barra = BarraMenus(modelo: modelo)

    func applicationDidFinishLaunching(_ n: Notification) { modelo.vivir(); barra.empezar() }
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { false }
    /// Lo que espera a que se vaya un aviso se borra ahora.
    func applicationWillTerminate(_ n: Notification) { modelo.cuaderno.guardarYa(); modelo.recordatorios.terminar() }
}
