import AppKit
import Nucleo
import SwiftUI

struct FichaVista: View {
    @Bindable var agenda: Agenda
    var abierta = true
    @FocusState private var enTitulo: Bool
    @State private var panel: Panel?

    private enum Panel { case empieza, termina, hasta, calendario }

    var body: some View {
        // Mientras se recoge ya no hay nada que editar: se sigue viendo lo último.
        if let e = agenda.edicion ?? agenda.fantasma {
            let nuevo = agenda.original == nil, puede = e.modificable
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 10) {
                    Capsule().fill(Color(e.coleccion.tinte)).frame(width: 4, height: 24)
                    TextField("Título", text: campo(\.titulo, "")).textFieldStyle(.plain).font(.system(size: 20, weight: .bold)).tracking(-0.3).disabled(!puede)
                        .focused($enTitulo).onSubmit { agenda.cerrarFicha() }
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
                    Fila("mappin.and.ellipse", "Lugar") {
                        TextField("Lugar", text: lugar, prompt: Text(verbatim: "")).textFieldStyle(.plain).multilineTextAlignment(.trailing)
                            .overlay(alignment: .trailing) { if lugar.wrappedValue.isEmpty { Text("Añadir").foregroundStyle(.secondary).allowsHitTesting(false).accessibilityHidden(true) } }
                    }
                    .entra(7, abierta)
                }
                .disabled(!puede)
                if let nota = nota(e) {
                    Text(nota).font(.system(size: 12)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 8).padding(.top, 3).entra(8, abierta)
                }
                acciones(e, nuevo, puede).entra(9, abierta)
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
            Button(nuevo ? "Crear" : "Listo") { agenda.cerrarFicha() }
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
            Fila("repeat", "Repetir", menu: {
                Picker("Repetir", selection: campo(\.repeticion.ritmo, .nunca)) {
                    ForEach(Repeticion.Ritmo.elegibles, id: \.self) { Text($0.nombre).tag($0) }
                    if agenda.original?.repeticion.ritmo == .propia { Text(Repeticion.Ritmo.propia.nombre).tag(Repeticion.Ritmo.propia) }
                }
                .pickerStyle(.inline).labelsHidden()
            }) { Text(e.repeticion.ritmo.nombre).apagado(e.repeticion.ritmo == .nunca) }
            if e.repeticion.ritmo != .nunca && e.repeticion.ritmo != .propia {
                Fila("flag.checkered", "Hasta", abierta: panel == .hasta, pulsar: {
                    if e.repeticion.hasta == nil { conFinal.wrappedValue = true }
                    abrir(.hasta)
                }) {
                    HStack(spacing: 6) {
                        Text(e.repeticion.hasta.map { fecha($0, .current) } ?? "Sin final").apagado(e.repeticion.hasta == nil)
                        if e.repeticion.hasta != nil {
                            Button("Quitar el final", systemImage: "xmark.circle.fill") { withAnimation(.suave) { conFinal.wrappedValue = false; panel = nil } }
                                .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.tertiary)
                        }
                    }
                } debajo: {
                    EligeFecha(fecha: campo(\.repeticion.hasta, .now), calendario: .current, conHora: false, desde: e.inicio)
                }
                .transition(.fila)
            }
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
            HStack(spacing: 7) {
                Circle().fill(Color(e.coleccion.tinte)).frame(width: 9, height: 9)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(e.coleccion.nombreVisible).lineLimit(1)
                    // Dos calendarios se pueden llamar igual: la cuenta los distingue.
                    if !e.coleccion.cuenta.isEmpty { Text(e.coleccion.cuenta).font(.system(size: 11, weight: .regular)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                }
            }
        } debajo: {
            EligeCalendario(agenda: agenda, elegido: e.coleccion) { c in
                agenda.edicion?.coleccion = c
                withAnimation(.suave) { panel = nil }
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
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?[keyPath: ruta] ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private func campo(_ ruta: WritableKeyPath<Elemento, Date?>, _ defecto: Date) -> Binding<Date> {
        Binding(get: { ((agenda.edicion ?? agenda.fantasma)?[keyPath: ruta] ?? nil) ?? defecto }, set: { agenda.edicion?[keyPath: ruta] = $0 })
    }

    private var lugar: Binding<String> {
        Binding(get: { (agenda.edicion ?? agenda.fantasma)?.lugar ?? "" }, set: { agenda.edicion?.lugar = $0.isEmpty ? nil : $0 })
    }

    private var conFinal: Binding<Bool> {
        Binding(get: { agenda.edicion?.repeticion.hasta != nil }, set: { si in
            let desde = agenda.edicion?.inicio ?? .now
            agenda.edicion?.repeticion.hasta = si ? Calendar.current.date(byAdding: .month, value: 3, to: desde) : nil
        })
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

// MARK: Piezas de la ficha

private extension View {
    /// Al abrirse, las filas llegan una detrás de otra; al recogerse, se apagan juntas.
    func entra(_ turno: Int, _ dentro: Bool) -> some View {
        opacity(dentro ? 1 : 0).offset(y: dentro ? 0 : 8)
            .animation(dentro ? .suave.delay(0.07 + Double(turno) * 0.024) : .easeOut(duration: 0.1), value: dentro)
    }
    func apagado(_ si: Bool) -> some View { foregroundStyle(si ? .secondary : .primary) }
}

private extension AnyTransition {
    static var fila: AnyTransition { .offset(y: -8).combined(with: .opacity) }
}

/// Una línea de la ficha: icono, nombre y, a la derecha, su valor. Puede abrirse hacia abajo o desplegar un menú.
private struct Fila<Valor: View, Debajo: View, Opciones: View>: View {
    let icono: String
    let titulo: String
    var abierta = false
    var pulsar: (() -> Void)?
    var menu: Opciones?
    let valor: Valor
    var debajo: Debajo?
    @State private var encima = false
    @Environment(\.isEnabled) private var puede

    var body: some View {
        VStack(spacing: 0) {
            if let menu, puede {
                Menu { menu } label: { linea }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
            } else if let pulsar {
                linea.onTapGesture(perform: pulsar).accessibilityAddTraits(.isButton).accessibilityAction(.default, pulsar)
            } else {
                linea
            }
            if abierta, let debajo {
                debajo.padding(.horizontal, 10).padding(.bottom, 10).transition(.opacity)
            }
        }
        .background(encima && puede && (pulsar != nil || menu != nil) || abierta ? Color.filaFichaViva : Color.filaFicha, in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
        .onHover { encima = $0 }
        .animation(.easeOut(duration: 0.15), value: encima)
    }

    private var linea: some View {
        HStack(spacing: 11) {
            Image(systemName: icono).font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18)
            Text(titulo).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            Spacer(minLength: 8)
            valor.fontWeight(.semibold)
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 13).frame(minHeight: 42).contentShape(.rect)
    }
}

private extension Fila where Debajo == EmptyView, Opciones == EmptyView {
    init(_ icono: String, _ titulo: String, @ViewBuilder valor: () -> Valor) { self.init(icono: icono, titulo: titulo, valor: valor()) }
}
private extension Fila where Debajo == EmptyView {
    init(_ icono: String, _ titulo: String, @ViewBuilder menu: () -> Opciones, @ViewBuilder valor: () -> Valor) {
        self.init(icono: icono, titulo: titulo, menu: menu(), valor: valor())
    }
}
private extension Fila where Opciones == EmptyView {
    init(_ icono: String, _ titulo: String, abierta: Bool, pulsar: (() -> Void)?, @ViewBuilder valor: () -> Valor, @ViewBuilder debajo: () -> Debajo) {
        self.init(icono: icono, titulo: titulo, abierta: abierta, pulsar: pulsar, valor: valor(), debajo: debajo())
    }
}

struct BotonAccion: ButtonStyle {
    let principal: Bool
    var rojo = false
    @Environment(\.isEnabled) private var puede
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(principal ? AnyShapeStyle(Color.ahoraTexto) : rojo ? AnyShapeStyle(Color.red) : AnyShapeStyle(.foreground))
            .padding(.horizontal, principal ? 20 : 12).frame(height: 38)
            .background { if principal { Capsule().fill(Color.ahora) } }
            .contentShape(.capsule)
            .opacity(puede ? 1 : 0.35)
            .scaleEffect(c.isPressed ? 0.965 : 1).animation(.vivo, value: c.isPressed)
    }
}
extension ButtonStyle where Self == BotonAccion {
    static var accion: BotonAccion { .init(principal: false) }
    static var peligro: BotonAccion { .init(principal: false, rojo: true) }
    static var principal: BotonAccion { .init(principal: true) }
}
