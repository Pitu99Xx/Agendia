import SwiftUI

@main
struct AgendiaApp: App {
    @State private var modelo = Modelo()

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
