import Nucleo
import SwiftUI

extension View {
    /// La ficha nace del propio evento.
    func fichaDeEvento(_ agenda: Agenda, id: String) -> some View {
        popover(isPresented: Binding(get: { agenda.ficha == id }, set: { if !$0, agenda.ficha == id { agenda.cerrarFicha() } }), arrowEdge: .trailing) {
            FichaVista(agenda: agenda)
        }
    }
}

struct FichaVista: View {
    @Bindable var agenda: Agenda
    @FocusState private var enTitulo: Bool

    var body: some View {
        // Al cerrarse, el globo sigue un instante en pantalla sin nada que editar.
        if let e = agenda.edicion {
            let nuevo = agenda.original == nil, puede = e.modificable
            VStack(alignment: .leading, spacing: 14) {
                TextField("Título", text: campo(\.titulo, "")).textFieldStyle(.plain).font(.system(size: 20, weight: .bold)).disabled(!puede)
                    .focused($enTitulo).onSubmit { agenda.cerrarFicha() }
                Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 10) {
                    fila("Todo el día") { Toggle("Todo el día", isOn: entero).labelsHidden().toggleStyle(.switch).controlSize(.small) }
                    fila("Empieza") { DatePicker("Empieza", selection: inicio, displayedComponents: partes).labelsHidden() }
                    fila("Termina") {
                        DatePicker("Termina", selection: campo(\.fin, .now), in: (e.inicio ?? .now).addingTimeInterval(e.sinHora ? 0 : 300)..., displayedComponents: partes).labelsHidden()
                    }
                    fila("Calendario") {
                        Picker("Calendario", selection: campo(\.coleccion, e.coleccion)) {
                            ForEach(puede ? agenda.editables : [e.coleccion]) { Text("\($0.nombre) (\($0.cuenta))").tag($0) }
                        }
                        .labelsHidden().frame(maxWidth: 200)
                    }
                    fila("Lugar") { TextField("Añadir lugar", text: lugar).textFieldStyle(.plain) }
                }
                .font(.system(size: 13))
                if let nota = nota(e) { Text(nota).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
                HStack {
                    if nuevo {
                        Button("Descartar") { agenda.cerrarFicha(descartar: true) }
                    } else if puede, let original = agenda.original {
                        Button("Eliminar", role: .destructive) { agenda.eliminar(original) }
                    }
                    Spacer()
                    Button(nuevo ? "Crear" : "Listo") { agenda.cerrarFicha() }
                        .buttonStyle(.glassProminent).disabled(nuevo && e.titulo.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .padding(18)
            .frame(width: 330)
            .onAppear { enTitulo = nuevo }
        }
    }

    private var partes: DatePickerComponents { agenda.edicion?.sinHora == true ? .date : [.date, .hourAndMinute] }

    private func fila<C: View>(_ titulo: String, @ViewBuilder _ contenido: () -> C) -> some View {
        GridRow {
            Text(titulo).foregroundStyle(.secondary)
            contenido().disabled(agenda.edicion?.modificable != true)
        }
    }

    private func nota(_ e: Elemento) -> String? {
        if e.ajeno { return "Lo organiza otra persona. Para responder o cambiarlo, ábrelo en Calendario." }
        if !e.coleccion.editable { return "Este calendario es de solo lectura." }
        if e.conInvitados { return "Tiene invitados. Los cambios pueden avisarles." }
        return e.repetido ? "Se repite. Al guardar podrás elegir a cuáles afecta." : nil
    }

    private func campo<V>(_ ruta: WritableKeyPath<Elemento, V>, _ defecto: V) -> Binding<V> {
        Binding(get: { agenda.edicion?[keyPath: ruta] ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private func campo(_ ruta: WritableKeyPath<Elemento, Date?>, _ defecto: Date) -> Binding<Date> {
        Binding(get: { (agenda.edicion?[keyPath: ruta] ?? nil) ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private var lugar: Binding<String> {
        Binding(get: { agenda.edicion?.lugar ?? "" }, set: { agenda.edicion?.lugar = $0.isEmpty ? nil : $0 })
    }

    /// Mover el comienzo arrastra el final: la duración se conserva.
    private var inicio: Binding<Date> {
        Binding(get: { agenda.edicion?.inicio ?? .now }, set: { nuevo in
            guard let e = agenda.edicion, let a = e.inicio else { return }
            agenda.edicion?.inicio = nuevo
            agenda.edicion?.fin = nuevo.addingTimeInterval((e.fin ?? a).timeIntervalSince(a))
        })
    }

    private var entero: Binding<Bool> {
        Binding(get: { agenda.edicion?.sinHora ?? false }, set: { si in
            guard let e = agenda.edicion, let a = e.inicio else { return }
            let cal = Calendar.current, dia = cal.startOfDay(for: a)
            agenda.edicion?.sinHora = si
            if si {
                agenda.edicion?.inicio = dia
                agenda.edicion?.fin = cal.startOfDay(for: max(a, (e.fin ?? a).addingTimeInterval(-1)))
            } else {
                agenda.edicion?.inicio = cal.date(bySettingHour: 9, minute: 0, second: 0, of: dia)
                agenda.edicion?.fin = cal.date(bySettingHour: 10, minute: 0, second: 0, of: dia)
            }
        })
    }
}
