import AppKit
import Nucleo
import SwiftUI

struct FichaVista: View {
    @Bindable var agenda: Agenda
    var abierta = true
    /// Las que se harán en el bloque que se está viendo.
    var tareas: [Elemento] = []
    var completar: (Elemento) -> Void = { _ in }
    @FocusState private var enTitulo: Bool
    @State private var panel: Panel?

    private enum Panel { case empieza, termina, hasta, calendario, lugar }

    var body: some View {
        // Mientras se recoge ya no hay nada que editar: se sigue viendo lo último.
        if let e = agenda.edicion ?? agenda.fantasma {
            let nuevo = agenda.original == nil, puede = e.modificable
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    Capsule().fill(Color(e.coleccion.tinte)).frame(width: 4, height: 24)
                    TextField("Título", text: campo(\.titulo, "")).textFieldStyle(.plain).font(.system(size: 20, weight: .bold)).tracking(-0.3).disabled(!puede)
                        .focused($enTitulo).onSubmit { agenda.terminarFicha() }
                }
                .padding(.leading, 6).padding(.bottom, 7)
                .entra(0, abierta)
                Group {
                    Fila("sun.max", "Todo el día") { Toggle("Todo el día", isOn: entero).labelsHidden().toggleStyle(.switch).controlSize(.small) }.entra(1, abierta)
                    momento("clock", "Empieza", .empieza, e, e.inicio, inicio).entra(2, abierta)
                    momento("arrow.right.to.line", "Termina", .termina, e, e.fin, fin).entra(3, abierta)
                    if otraZona || panel == .empieza, !e.sinHora { filaZona(e).transition(.fila) }
                    repeticion(e).entra(4, abierta)
                    avisos(e).entra(5, abierta)
                    calendario(e, puede).entra(6, abierta)
                }
                .disabled(!puede)
                // Fuera del grupo: aunque el evento sea de otra persona, se puede ver dónde es y cómo llegar.
                if puede || e.lugar != nil {
                    LugarFila(lugar: campo(\.sitio, nil), abierta: Binding(get: { panel == .lugar }, set: { panel = $0 ? .lugar : nil }), puede: puede).entra(7, abierta)
                }
                if !tareas.isEmpty { TareasCaja(tareas: tareas, completar: completar).entra(8, abierta) }
                if puede || e.notas != nil || !e.enlaces.isEmpty { NotasEvento(agenda: agenda, e: e).entra(8, abierta) }
                if e.id != Agenda.idBorrador, e.tipo != .bloque { NotasDeFicha(e: agenda.original ?? e).entra(9, abierta) }
                if let nota = nota(e) {
                    Text(nota).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8).padding(.top, 3).entra(9, abierta)
                }
                acciones(e, nuevo, puede).entra(10, abierta)
            }
            .padding(16)
            .animation(.suave, value: e.sinHora)
            .animation(.suave, value: e.repeticion)
            .animation(.suave, value: e.avisos.count)
            .animation(.suave, value: otraZona)
            .onAppear { enTitulo = nuevo }
        }
    }

    private func acciones(_ e: Elemento, _ nuevo: Bool, _ puede: Bool) -> some View {
        HStack {
            if nuevo {
                Button("Descartar") { agenda.cerrarFicha(descartar: true) }.buttonStyle(.accion)
            } else if puede, let original = agenda.original {
                Button("Eliminar") { agenda.eliminar(original) }.buttonStyle(.peligro)
            }
            Spacer()
            Button(nuevo ? "Crear" : "Listo") { agenda.terminarFicha() }
                .buttonStyle(.principal).disabled(nuevo && e.titulo.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.top, 9)
    }

    // MARK: Filas

    private func abrir(_ p: Panel) { withAnimation(.suave) { panel = panel == p ? nil : p } }

    /// Pulsar la fila abre debajo el mes y las horas.
    private func momento(_ icono: String, _ titulo: String, _ p: Panel, _ e: Elemento, _ valor: Date?, _ enlace: Binding<Date>) -> some View {
        let cal = calendarioDe(e)
        return Fila(icono, titulo, abierta: panel == p, pulsar: { abrir(p) }) {
            HStack(spacing: 8) {
                Text(fecha(valor, cal))
                if !e.sinHora { HoraCampo(fecha: enlace, calendario: cal) }
            }
        } debajo: {
            EligeFecha(fecha: enlace, calendario: cal, conHora: !e.sinHora, desde: p == .termina ? e.inicio : nil)
        }
    }

    private func fecha(_ d: Date?, _ cal: Calendar) -> String {
        guard let d else { return "" }
        var f = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        f.timeZone = cal.timeZone
        if cal.component(.year, from: d) != cal.component(.year, from: .now) { f = f.year() }
        return d.formatted(f)
    }

    private func filaZona(_ e: Elemento) -> some View {
        Fila("globe", "Zona horaria", menu: {
            Picker("Zona horaria", selection: zona) { ForEach(zonas(e), id: \.self) { Text(Zonas.nombre($0)).tag($0) } }.pickerStyle(.inline).labelsHidden()
        }) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(Zonas.nombre(zonaDe(e).identifier))
                if otraZona, let a = e.inicio, let b = e.fin {
                    Text("Para ti, de \(a.hora) a \(b.hora)").font(.system(size: 11, weight: .regular)).foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder private func repeticion(_ e: Elemento) -> some View {
        // Un evento ya separado de su serie no puede volver a repetirse por su cuenta.
        if !(e.repetido && agenda.original?.repeticion.ritmo == .nunca) {
            FilasRepeticion(repeticion: campo(\.repeticion, Repeticion()), desde: e.inicio, propia: agenda.original?.repeticion.ritmo == .propia,
                            abierta: Binding(get: { panel == .hasta }, set: { panel = $0 ? .hasta : nil }))
        }
    }

    @ViewBuilder private func avisos(_ e: Elemento) -> some View {
        ForEach(0...min(e.avisos.count, 1), id: \.self) { i in
            Fila("bell", i == 0 ? "Aviso" : "Otro aviso", menu: {
                Picker("Aviso", selection: aviso(i)) {
                    Text("Ninguno").tag(Int?.none)
                    ForEach(opciones(e, i), id: \.self) { Text(Antelacion.texto($0, todoElDia: e.sinHora)).tag(Int?.some($0)) }
                }
                .pickerStyle(.inline).labelsHidden()
            }) {
                Text(aviso(i).wrappedValue.map { Antelacion.texto($0, todoElDia: e.sinHora) } ?? "Ninguno").apagado(aviso(i).wrappedValue == nil)
            }
            .transition(.fila)
        }
    }

    private func calendario(_ e: Elemento, _ puede: Bool) -> some View {
        Fila("calendar", "Calendario", abierta: panel == .calendario, pulsar: puede ? { abrir(.calendario) } : nil) {
            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary)
                .rotationEffect(.degrees(panel == .calendario ? 180 : 0)).opacity(puede ? 1 : 0)
        } debajo: {
            EligeCalendario(agenda: agenda, elegido: e.coleccion) { c in
                agenda.edicion?.coleccion = c
                withAnimation(.suave) { panel = nil }
            }
        }
        .con(e.coleccion)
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
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?[keyPath: ruta] ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private func aviso(_ i: Int) -> Binding<Int?> {
        Binding(get: { (agenda.edicion ?? agenda.fantasma).flatMap { $0.avisos.indices.contains(i) ? $0.avisos[i] : nil } }, set: { nuevo in
            guard var lista = agenda.edicion?.avisos else { return }
            if lista.indices.contains(i) { lista.remove(at: i) }
            if let nuevo, !lista.contains(nuevo) { lista.insert(nuevo, at: min(i, lista.count)) }
            agenda.edicion?.avisos = lista
        })
    }

    private func zonaDe(_ e: Elemento) -> TimeZone { e.sinHora ? .current : e.zona.flatMap(TimeZone.init(identifier:)) ?? .current }
    /// Las horas se eligen en la zona del evento.
    private func calendarioDe(_ e: Elemento) -> Calendar {
        var c = Calendar.current
        c.timeZone = zonaDe(e)
        return c
    }
    private var otraZona: Bool {
        guard let e = agenda.edicion ?? agenda.fantasma, let a = e.inicio else { return false }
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
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?.inicio ?? .now }, set: { nuevo in
            guard let e = agenda.edicion, let a = e.inicio else { return }
            agenda.edicion?.inicio = nuevo
            agenda.edicion?.fin = nuevo.addingTimeInterval((e.fin ?? a).timeIntervalSince(a))
        })
    }

    /// El final nunca queda antes del comienzo: si la hora elegida ya ha pasado, es la del día siguiente.
    private var fin: Binding<Date> {
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?.fin ?? .now }, set: { nuevo in
            guard let e = agenda.edicion, let a = e.inicio else { return }
            if e.sinHora { agenda.edicion?.fin = max(nuevo, a); return }
            var b = nuevo
            while b <= a { b = calendarioDe(e).date(byAdding: .day, value: 1, to: b)! }
            agenda.edicion?.fin = b
        })
    }

    private var entero: Binding<Bool> {
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?.sinHora ?? false }, set: { si in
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

private struct TareasCaja: View {
    let tareas: [Elemento]
    let completar: (Elemento) -> Void

    var body: some View {
        Caja(titulo: "Tareas") {
            ForEach(tareas) { t in
                HStack(spacing: 5) {
                    Casilla(t, color: Color(t.coleccion.tinte)) { completar(t) }.padding(.leading, -5)
                    Text(t.titulo).font(.system(size: 13.5, weight: .medium)).lineLimit(1).tachado(t.hecho)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 30)
            }
        }
    }
}

/// Lo que se escribe se guarda aparte mientras se escribe: al separarlo en notas y URL se perderían los saltos de línea.
private struct NotasEvento: View {
    let agenda: Agenda
    let e: Elemento
    @State private var texto = ""

    var body: some View {
        let bloque = e.tipo == .bloque
        NotasCaja(texto: Binding(get: { texto }, set: { t in
            texto = t
            guard let antes = agenda.edicion else { return }
            // La URL de un bloque es su marca: no se toca ni se enseña.
            let v: (notas: String?, enlace: URL?) = bloque ? (t.isEmpty ? nil : t, antes.enlace) : Notas.separar(t, antes: antes.enlace)
            agenda.edicion?.notas = v.notas; agenda.edicion?.enlace = v.enlace
        }), enlaces: e.enlaces, editable: e.modificable)
        .onChange(of: "\(e.id) \(agenda.edicion == nil)", initial: true) { texto = bloque ? e.notas ?? "" : Notas.juntar(e.notas, e.enlace) }
    }
}
