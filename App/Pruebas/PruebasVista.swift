import AppKit
import Nucleo
import SwiftUI

struct PruebasVista: View {
    @Environment(Modelo.self) private var modelo
    let mac: FuenteMac
    @State private var calendario = ""
    @State private var lista = ""
    @State private var resultados: [Resultado] = []
    @State private var ocupado = false

    private var pruebas: Pruebas { Pruebas(almacen: mac.almacen) }

    var body: some View {
        let todas = mac.colecciones()
        Form {
            Section("Permisos") {
                LabeledContent("Calendario", value: modelo.permisos.calendario.texto)
                LabeledContent("Recordatorios", value: modelo.permisos.recordatorios.texto)
                if modelo.permisos.sinPreguntar { Button("Dar acceso") { Task { await modelo.pedirPermisos() } } }
            }
            Section {
                elegir("Calendario", $calendario, todas.filter { $0.tipo == .calendario && $0.editable })
                Button("Probar a escribir un evento") { lanzar("Evento en \(nombre(calendario, todas))") { await pruebas.evento(en: calendario) } }
                    .disabled(calendario.isEmpty)
            } header: { Text("Calendarios") } footer: {
                Text("Crea un evento dentro de 60 días a las 3:00, lo mueve, espera 25 segundos y lo borra. Repítelo con un Gmail, la universidad e iCloud. Si otras personas ven ese calendario, podrían verlo un momento.")
            }
            Section {
                elegir("Lista", $lista, todas.filter { $0.tipo == .lista && $0.editable })
                Button("Probar a escribir un recordatorio") { lanzar("Recordatorio en \(nombre(lista, todas))") { await pruebas.recordatorio(en: lista) } }
                    .disabled(lista.isEmpty)
                Button("Probar listas y recordatorios completos") { lanzar("Listas y recordatorios") { await pruebas.recordatorios(mac) } }
            } header: { Text("Recordatorios") } footer: {
                Text("La segunda prueba crea una lista propia, hace todo dentro de ella y la borra. No toca las tuyas.")
            }
            Section {
                Button("Probar a guardar en la nube") { lanzar("Nube") { await pruebas.nube(modelo.cuenta) } }
            } header: { Text("Nube") } footer: {
                Text("Guarda un dato de prueba en Firebase, lo lee, lo borra y comprueba que no puedes ver lo de otra persona.")
            }
            Section("Sesión y caducidad") {
                Button("Probar el llavero y la caducidad") { lanzar("Llavero y caducidad") { pruebas.llavero() + pruebas.caducidad() } }
            }
            if !resultados.isEmpty || ocupado {
                Section("Resultados") {
                    ForEach(resultados) { r in
                        LabeledContent {
                            Text(r.detalle).textSelection(.enabled)
                        } label: {
                            Label(r.titulo, systemImage: icono(r.estado)).foregroundStyle(r.estado == .mal ? .red : .primary)
                        }
                    }
                    if ocupado { ProgressView().controlSize(.small) }
                    Button("Copiar resultados") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(resultados.map(\.linea).joined(separator: "\n"), forType: .string)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .disabled(ocupado)
        .navigationTitle("Pruebas")
    }

    private func elegir(_ titulo: String, _ valor: Binding<String>, _ opciones: [Coleccion]) -> some View {
        Picker(titulo, selection: valor) {
            Text("Elige uno").tag("")
            ForEach(opciones) { Text("\($0.nombre) (\($0.cuenta))").tag($0.id) }
        }
    }

    private func nombre(_ id: String, _ todas: [Coleccion]) -> String {
        todas.first { $0.id == id }.map { "\($0.nombre) (\($0.cuenta))" } ?? ""
    }

    private func icono(_ e: Resultado.Estado) -> String {
        switch e { case .bien: "checkmark.circle"; case .mal: "xmark.octagon"; case .dato: "info.circle" }
    }

    private func lanzar(_ titulo: String, _ prueba: @escaping @MainActor () async -> [Resultado]) {
        ocupado = true
        Task {
            resultados.append(Resultado(estado: .dato, titulo: titulo))
            resultados += await prueba()
            ocupado = false
            await modelo.cargar()
        }
    }
}
