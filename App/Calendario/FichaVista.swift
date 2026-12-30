import AppKit
import Nucleo
import SwiftUI

extension NSEvent {
    static var esDobleClic: Bool { (NSApp.currentEvent?.type == .leftMouseUp ? NSApp.currentEvent?.clickCount : nil) == 2 }
}

extension View {
    /// La ficha nace del propio evento.
    func fichaDeEvento(_ agenda: Agenda, id: String) -> some View {
        popover(isPresented: Binding(get: { agenda.ficha == id }, set: { if !$0, agenda.ficha == id { agenda.cerrarFicha() } }), arrowEdge: .trailing) {
            FichaVista(agenda: agenda)
        }
    }

    /// Un clic selecciona y dos abren la ficha. Es un solo gesto: con uno aparte para el doble,
    /// el primer clic y el arrastre se quedarían esperando.
    func tocable(_ agenda: Agenda, _ e: Elemento, id: String) -> some View {
        onTapGesture { NSEvent.esDobleClic ? agenda.abrirFicha(e, en: id) : agenda.seleccionar(e, en: id) }
            .accessibilityAddTraits(agenda.seleccion?.elemento.id == e.id ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { agenda.abrirFicha(e, en: id) }
            .accessibilityAction(named: "Eliminar") { agenda.eliminar(e) }
    }
}

struct FichaVista: View {
    @Bindable var agenda: Agenda
    @FocusState private var enTitulo: Bool
    @State private var conZona = false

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
                    if !e.sinHora && (conZona || otraZona) {
                        fila("Zona") {
                            VStack(alignment: .leading, spacing: 4) {
                                Picker("Zona horaria", selection: zona) { ForEach(zonas(e), id: \.self) { Text(Zonas.nombre($0)).tag($0) } }.labelsHidden().fixedSize()
                                if otraZona, let a = e.inicio, let b = e.fin {
                                    Text("Para ti, de \(a.hora) a \(b.hora)").font(.system(size: 12)).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    repeticion(e)
                    avisos(e)
                    fila("Calendario") {
                        Picker("Calendario", selection: campo(\.coleccion, e.coleccion)) {
                            ForEach(puede ? agenda.editables : [e.coleccion]) { Text("\($0.nombre) (\($0.cuenta))").tag($0) }
                        }
                        .labelsHidden().frame(maxWidth: 200)
                    }
                    fila("Lugar") { TextField("Añadir lugar", text: lugar).textFieldStyle(.plain) }
                }
                .font(.system(size: 13))
                // Las horas se escriben en la zona del evento.
                .environment(\.timeZone, zonaDe(e))
                if puede && !e.sinHora && !conZona && !otraZona {
                    Button("Cambiar zona horaria") { withAnimation(.suave) { conZona = true } }
                        .buttonStyle(.plain).font(.system(size: 12)).foregroundStyle(.secondary)
                }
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
            .frame(width: 340)
            .animation(.suave, value: e.sinHora)
            .animation(.suave, value: e.repeticion)
            .animation(.suave, value: e.avisos.count)
            .onAppear { enTitulo = nuevo }
        }
    }

    // MARK: Filas

    private var partes: DatePickerComponents { agenda.edicion?.sinHora == true ? .date : [.date, .hourAndMinute] }

    private func fila<C: View>(_ titulo: String, @ViewBuilder _ contenido: () -> C) -> some View {
        GridRow {
            Text(titulo).foregroundStyle(.secondary)
            contenido().disabled(agenda.edicion?.modificable != true)
        }
    }

    @ViewBuilder private func repeticion(_ e: Elemento) -> some View {
        // Un evento ya separado de su serie no puede volver a repetirse por su cuenta.
        if !(e.repetido && agenda.original?.repeticion.ritmo == .nunca) {
            fila("Repetir") {
                Picker("Repetir", selection: campo(\.repeticion.ritmo, .nunca)) {
                    ForEach(Repeticion.Ritmo.elegibles, id: \.self) { Text($0.nombre).tag($0) }
                    if agenda.original?.repeticion.ritmo == .propia { Text(Repeticion.Ritmo.propia.nombre).tag(Repeticion.Ritmo.propia) }
                }
                .labelsHidden().fixedSize()
            }
            if e.repeticion.ritmo != .nunca && e.repeticion.ritmo != .propia {
                fila("Hasta") {
                    HStack {
                        Toggle("Con final", isOn: conFinal).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        if e.repeticion.hasta != nil {
                            DatePicker("Hasta", selection: campo(\.repeticion.hasta, .now), in: (e.inicio ?? .now)..., displayedComponents: .date).labelsHidden()
                        } else {
                            Text("Sin final").foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder private func avisos(_ e: Elemento) -> some View {
        ForEach(0...min(e.avisos.count, 1), id: \.self) { i in
            fila(i == 0 ? "Aviso" : "Otro aviso") {
                Picker("Aviso", selection: aviso(i)) {
                    Text("Ninguno").tag(Int?.none)
                    ForEach(opciones(e, i), id: \.self) { Text(Antelacion.texto($0, todoElDia: e.sinHora)).tag(Int?.some($0)) }
                }
                .labelsHidden().fixedSize()
            }
        }
    }

    private func opciones(_ e: Elemento, _ i: Int) -> [Int] {
        let lista = Antelacion.opciones(todoElDia: e.sinHora)
        guard e.avisos.indices.contains(i), !lista.contains(e.avisos[i]) else { return lista }
        return (lista + [e.avisos[i]]).sorted()
    }

    private func nota(_ e: Elemento) -> String? {
        if e.ajeno { return "Lo organiza otra persona. Para responder o cambiarlo, ábrelo en Calendario." }
        if !e.coleccion.editable { return "Este calendario es de solo lectura." }
        if e.conInvitados { return "Tiene invitados. Los cambios pueden avisarles." }
        return e.repetido ? "Se repite. Al guardar podrás elegir a cuáles afecta." : nil
    }

    // MARK: Enlaces

    private func campo<V>(_ ruta: WritableKeyPath<Elemento, V>, _ defecto: V) -> Binding<V> {
        Binding(get: { agenda.edicion?[keyPath: ruta] ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private func campo(_ ruta: WritableKeyPath<Elemento, Date?>, _ defecto: Date) -> Binding<Date> {
        Binding(get: { (agenda.edicion?[keyPath: ruta] ?? nil) ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private var lugar: Binding<String> {
        Binding(get: { agenda.edicion?.lugar ?? "" }, set: { agenda.edicion?.lugar = $0.isEmpty ? nil : $0 })
    }

    private var conFinal: Binding<Bool> {
        Binding(get: { agenda.edicion?.repeticion.hasta != nil }, set: { si in
            let desde = agenda.edicion?.inicio ?? .now
            agenda.edicion?.repeticion.hasta = si ? Calendar.current.date(byAdding: .month, value: 3, to: desde) : nil
        })
    }

    private func aviso(_ i: Int) -> Binding<Int?> {
        Binding(get: { agenda.edicion.flatMap { $0.avisos.indices.contains(i) ? $0.avisos[i] : nil } }, set: { nuevo in
            guard var lista = agenda.edicion?.avisos else { return }
            if lista.indices.contains(i) { lista.remove(at: i) }
            if let nuevo, !lista.contains(nuevo) { lista.insert(nuevo, at: min(i, lista.count)) }
            agenda.edicion?.avisos = lista
        })
    }

    private func zonaDe(_ e: Elemento) -> TimeZone { e.sinHora ? .current : e.zona.flatMap(TimeZone.init(identifier:)) ?? .current }
    private var otraZona: Bool {
        guard let e = agenda.edicion, let a = e.inicio else { return false }
        return zonaDe(e).secondsFromGMT(for: a) != TimeZone.current.secondsFromGMT(for: a)
    }
    private func zonas(_ e: Elemento) -> [String] {
        let lista = Zonas.frecuentes.map(\.id), propias = [TimeZone.current.identifier, zonaDe(e).identifier]
        return Array(Set(propias)).filter { !lista.contains($0) }.sorted() + lista
    }

    /// Cambiar de zona conserva la hora escrita: las 10:00 siguen siendo las 10:00, pero de allí.
    private var zona: Binding<String> {
        Binding(get: { agenda.edicion.map { zonaDe($0).identifier } ?? "" }, set: { id in
            guard let e = agenda.edicion, let a = e.inicio, let b = e.fin, let nueva = TimeZone(identifier: id) else { return }
            agenda.edicion?.inicio = Zonas.cambiar(a, de: zonaDe(e), a: nueva)
            agenda.edicion?.fin = Zonas.cambiar(b, de: zonaDe(e), a: nueva)
            agenda.edicion?.zona = id
        })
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
            agenda.edicion?.zona = si ? nil : TimeZone.current.identifier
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
