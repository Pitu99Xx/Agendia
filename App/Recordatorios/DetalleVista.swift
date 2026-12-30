import Nucleo
import SwiftUI

/// Todo lo de un recordatorio. Lo que se cambia se guarda solo.
/// Al elegir otro no se crea de nuevo, que se nota: cambia lo que dice y sus filas vuelven a entrar.
struct DetalleVista: View {
    let modelo: Modelo
    let e: Elemento
    @State private var panel: Panel?
    private enum Panel { case fecha, hasta }

    var body: some View {
        let r = modelo.recordatorios
        ScrollView {
            VStack(alignment: .leading, spacing: 7) {
                TituloCampo(recordatorios: r, titulo: campo(\.titulo)).padding(.horizontal, 6).padding(.bottom, 7).llega(0, e.id)
                Group {
                    Fila("list.bullet", "Lista", menu: {
                        Picker("Lista", selection: campo(\.coleccion)) { ForEach(r.listas.filter { $0.editable || $0.id == e.coleccion.id }) { Text($0.nombre).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    }) {
                        HStack(spacing: 7) {
                            Circle().fill(Color(e.coleccion.tinte)).frame(width: 9, height: 9)
                            Text(e.coleccion.nombre).lineLimit(1)
                        }
                    }
                    .llega(1, e.id)
                    fecha(r).llega(2, e.id)
                    if e.inicio != nil {
                        hora(r).transition(.fila).llega(3, e.id)
                        if !e.sinHora { aviso(r).transition(.fila).llega(4, e.id) }
                        FilasRepeticion(repeticion: campo(\.repeticion), desde: e.inicio, propia: r.original?.repeticion.ritmo == .propia,
                                        abierta: Binding(get: { panel == .hasta }, set: { panel = $0 ? .hasta : nil })).transition(.fila).llega(5, e.id)
                    }
                    Fila("flag", "Prioridad", menu: {
                        Picker("Prioridad", selection: campo(\.prioridad)) { ForEach(Prioridad.allCases, id: \.self) { Text($0.nombre).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    }) { Text(e.prioridad.nombre).apagado(e.prioridad == .ninguna) }.llega(6, e.id)
                    SubtareasCaja(recordatorios: r, e: e).llega(7, e.id)
                    NotasCaja(notas: Binding(get: { e.notas ?? "" }, set: { t in r.editar { $0.notas = t.isEmpty ? nil : t } })).llega(8, e.id)
                }
                .disabled(!e.modificable)
                HStack {
                    Button("Eliminar") { r.eliminar(e) }.buttonStyle(.peligro).disabled(!e.modificable)
                    Spacer()
                    if let c = e.completado, e.hecho {
                        Text("Hecho: \(Cuando.texto(c, conHora: false, ahora: .now).lowercased())").font(.system(size: 12)).foregroundStyle(.secondary).padding(.trailing, 8)
                    }
                }
                .llega(9, e.id)
            }
            .padding(14).padding(.top, 6)
        }
        .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
        .clipShape(.rect(cornerRadius: 24))
        .onChange(of: e.id) { panel = nil }
    }

    private func campo<V>(_ ruta: WritableKeyPath<Elemento, V>) -> Binding<V> {
        Binding(get: { e[keyPath: ruta] }, set: { v in modelo.recordatorios.editar { $0[keyPath: ruta] = v } })
    }

    private func fecha(_ r: Recordatorios) -> some View {
        Fila("calendar", "Fecha", abierta: panel == .fecha, pulsar: {
            if e.inicio == nil { r.editar { $0.pasar(al: .now) } }
            withAnimation(.suave) { panel = panel == .fecha ? nil : .fecha }
        }) {
            HStack(spacing: 6) {
                Text(e.inicio.map { Cuando.texto($0, conHora: false, ahora: .now) } ?? "Añadir").apagado(e.inicio == nil)
                if e.inicio != nil { BotonQuitar("Quitar la fecha") { withAnimation(.suave) { panel = nil }; r.editar { $0.pasar(al: nil) } } }
            }
        } debajo: {
            EligeFecha(fecha: Binding(get: { e.inicio ?? .now }, set: { d in r.editar { $0.pasar(al: d) } }), calendario: .current, conHora: false)
        }
    }

    private func hora(_ r: Recordatorios) -> some View {
        Fila("clock", "Hora", abierta: false, pulsar: { if e.sinHora { r.editar { $0.poner(hora: true) } } }) {
            HStack(spacing: 6) {
                if e.sinHora {
                    Text("Añadir").apagado(true)
                } else {
                    HoraCampo(fecha: Binding(get: { e.inicio ?? .now }, set: { d in r.editar { $0.inicio = d } }), calendario: .current).id(e.id)
                    BotonQuitar("Quitar la hora") { r.editar { $0.poner(hora: false) } }
                }
            }
        } debajo: { EmptyView() }
    }

    /// Se cambia el primero; si trae más de otra app, se conservan.
    private func aviso(_ r: Recordatorios) -> some View {
        let actual = e.avisos.first, lista = Antelacion.opciones(todoElDia: false)
        let opciones = actual.map { lista.contains($0) ? lista : (lista + [$0]).sorted() } ?? lista
        return Fila("bell", "Aviso", menu: {
            Picker("Aviso", selection: Binding(get: { actual }, set: { n in r.editar { $0.avisos = [n].compactMap { $0 } + $0.avisos.dropFirst().filter { $0 != n } } })) {
                Text("Ninguno").tag(Int?.none)
                ForEach(opciones, id: \.self) { Text(Antelacion.texto($0, todoElDia: false)).tag(Int?.some($0)) }
            }
            .pickerStyle(.inline).labelsHidden()
        }) { Text(actual.map { Antelacion.texto($0, todoElDia: false) } ?? "Ninguno").apagado(actual == nil) }
    }
}

private struct TituloCampo: View {
    let recordatorios: Recordatorios
    @Binding var titulo: String
    @FocusState private var dentro: Bool

    var body: some View {
        TextField("Título", text: $titulo, axis: .vertical).textFieldStyle(.plain).font(.system(size: 18, weight: .bold)).tracking(-0.2).lineLimit(1...4)
            .focused($dentro)
            .onSubmit { dentro = false; recordatorios.guardarYa() }
            .onChange(of: recordatorios.pideTitulo) { trasPintar { dentro = true } }
    }
}

private struct Caja<C: View>: View {
    let titulo: String
    @ViewBuilder let contenido: C

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(titulo).font(.system(size: 13.5, weight: .semibold))
            contenido
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Color.filaFicha, in: .rect(cornerRadius: 16))
    }
}

private struct NotasCaja: View {
    @Binding var notas: String

    var body: some View {
        Caja(titulo: "Notas") {
            TextField("Notas", text: $notas, prompt: Text("Añadir").foregroundStyle(.secondary), axis: .vertical).textFieldStyle(.plain).font(.system(size: 13.5)).lineLimit(1...12)
        }
    }
}

/// Las subtareas son de Agendia: Recordatorios no las enseña a otras apps ni deja guardarlas.
private struct SubtareasCaja: View {
    let recordatorios: Recordatorios
    let e: Elemento
    @State private var nueva = ""
    @FocusState private var dentro: Bool

    var body: some View {
        Caja(titulo: "Subtareas") {
            ForEach(recordatorios.subtareas(e)) { s in
                SubtareaFila(s: s, cambiar: { n in recordatorios.cambiarSubtareas(e) { t in t = t.map { $0.id == n.id ? n : $0 } } },
                             quitar: { recordatorios.cambiarSubtareas(e) { $0.removeAll { $0.id == s.id } } })
                    .transition(.fila)
            }
            HStack(spacing: 9) {
                Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(width: 19)
                TextField("Subtarea nueva", text: $nueva, prompt: Text("Añadir").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 13.5)).focused($dentro)
                    .onSubmit {
                        let t = nueva.trimmingCharacters(in: .whitespaces)
                        guard !t.isEmpty else { return }
                        recordatorios.cambiarSubtareas(e) { $0.append(Subtarea(texto: t)) }
                        nueva = ""
                        trasPintar { dentro = true }
                    }
            }
            .frame(minHeight: 28)
        }
        .onChange(of: e.id) { nueva = "" }
    }
}

private struct SubtareaFila: View {
    let s: Subtarea
    let cambiar: (Subtarea) -> Void
    let quitar: () -> Void
    @State private var texto = ""
    @State private var encima = false
    @FocusState private var dentro: Bool

    var body: some View {
        HStack(spacing: 4) {
            Casilla(s.texto, hecho: s.hecha, lado: 19) { var n = s; n.hecha.toggle(); cambiar(n) }.padding(.leading, -5.5)
            if dentro || !s.hecha {
                TextField("Subtarea", text: $texto).textFieldStyle(.plain).focused($dentro).onSubmit { dentro = false }
            } else {
                Text(s.texto).lineLimit(1).tachado(true)
                Spacer(minLength: 0)
            }
            if encima { BotonQuitar("Eliminar subtarea", accion: quitar).transition(.opacity) }
        }
        .font(.system(size: 13.5)).frame(minHeight: 30)
        .onHover { encima = $0 }
        .onAppear { texto = s.texto }
        .onChange(of: s.texto) { if !dentro { texto = s.texto } }
        .onChange(of: dentro) { if !dentro { guardar() } }
        .onDisappear(perform: guardar)
    }

    /// Vacía, se borra.
    private func guardar() {
        let t = texto.trimmingCharacters(in: .whitespaces)
        guard t != s.texto else { return }
        if t.isEmpty { quitar() } else { var n = s; n.texto = t; cambiar(n) }
    }
}

private extension View {
    /// Al elegir otro, sus filas entran por la derecha una detrás de otra.
    func llega(_ turno: Int, _ id: String) -> some View { aparece(turno, escalon: 0.022, desde: CGSize(width: 14, height: 0), vez: id) }
}
