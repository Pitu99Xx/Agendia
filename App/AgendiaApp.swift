import AppKit
import SwiftUI

@main
struct AgendiaApp: App {
    @State private var modelo = Modelo()
    @NSApplicationDelegateAdaptor private var delegado: Delegado

    var body: some Scene {
        Window("Agendia", id: "principal") {
            RaizVista()
                .environment(modelo)
                .frame(minWidth: 980, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 750)
    }
}

final class Delegado: NSObject, NSApplicationDelegate {
    /// El Dock puede guardar un icono antiguo para la ruta de la app: al abrir se le da el de ahora.
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.applicationIconImage = NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }
}
