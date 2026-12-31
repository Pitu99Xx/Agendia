import Nucleo
import SwiftUI

/// El panel de la derecha en Recordatorios.
struct DetalleVista: View {
    let modelo: Modelo
    let e: Elemento
    @Binding var avisando: Bool

    var body: some View {
        ScrollView { DetalleCampos(modelo: modelo, e: e, avisando: $avisando).padding(14).padding(.top, 6) }
            .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
            .clipShape(.rect(cornerRadius: 24))
    }
}

/// Todo lo de un recordatorio. Lo que se cambia se guarda solo.
/// Al elegir otro no se crea de nuevo, que se nota: cambia lo que dice y sus filas vuelven a entrar.
struct DetalleCampos: View {
    let modelo: Modelo
    let e: Elemento
    @Binding var avisando: Bool
    /// En la ficha que se abre desde Hoy, si está abierta. Allí el aviso se elige dentro, y se cierra con «Listo».
    var enFicha: Bool?
    @State private var panel: Panel?
    private enum Panel { case lista, fecha, hasta }

    var body: some View {
        let r = modelo.recordatorios
        VStack(alignment: .leading, spacing: 7) {
            TituloCampo(recordatorios: r, titulo: campo(\.titulo)).padding(.horizontal, 6).padding(.bottom, 7).llega(0, e.id, enFicha)
            Group {
                Fila("list.bullet", "Lista", abierta: panel == .lista, pulsar: e.modificable ? { withAnimation(.suave) { panel = panel == .lista ? nil : .lista } } : nil) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(panel == .lista ? 180 : 0)).opacity(e.modificable ? 1 : 0)
                } debajo: {
                    EligeCalendario(recordatorios: r, elegido: e.coleccion) { l in
                        withAnimation(.suave) { panel = nil }
                        r.editar { $0.coleccion = l }
                    }
                }
                .con(e.coleccion)
                .llega(1, e.id, enFicha)
                if case let s = r.apartados(de: e.coleccion), !s.isEmpty { SeccionCaja(recordatorios: r, e: e, secciones: s).transition(.fila).llega(2, e.id, enFicha) }
                fecha(r).llega(2, e.id, enFicha)
                if e.inicio != nil {
                    hora(r).transition(.fila).llega(3, e.id, enFicha)
                }
                aviso().llega(4, e.id, enFicha)
                if !e.sinHora, !e.avisos.isEmpty { suena(r).transition(.fila).llega(4, e.id, enFicha) }
                if e.inicio != nil {
                    FilasRepeticion(repeticion: campo(\.repeticion), desde: e.inicio, propia: r.original?.repeticion.ritmo == .propia,
                                    abierta: Binding(get: { panel == .hasta }, set: { panel = $0 ? .hasta : nil })).transition(.fila).llega(5, e.id, enFicha)
                }
                Fila("flag", "Prioridad", menu: {
                    Picker("Prioridad", selection: campo(\.prioridad)) { ForEach(Prioridad.allCases, id: \.self) { Text($0.nombre).tag($0) } }.pickerStyle(.inline).labelsHidden()
                }) { Text(e.prioridad.nombre).apagado(e.prioridad == .ninguna) }.llega(6, e.id, enFicha)
                EtiquetasCaja(recordatorios: r, e: e).llega(7, e.id, enFicha)
                SubtareasCaja(recordatorios: r, e: e).llega(7, e.id, enFicha)
            }
            .disabled(!e.modificable)
            // Fuera del grupo: aunque la lista no deje escribir, sus enlaces se abren.
            NotasCaja(texto: Binding(get: { e.notas ?? "" }, set: { t in r.editar { $0.notas = t.isEmpty ? nil : t } }), enlaces: e.enlaces, editable: e.modificable).id(e.id).llega(8, e.id, enFicha)
            NotasDeFicha(e: e).llega(8, e.id, enFicha)
            HStack {
                Button("Eliminar") { enFicha == nil ? r.eliminar(e) : modelo.eliminarDetalle(e) }.buttonStyle(.peligro).disabled(!e.modificable)
                Spacer()
                if let c = e.completado, e.hecho {
                    Text("Hecho: \(Cuando.texto(c, conHora: false, ahora: .now).lowercased())").font(.system(size: 12)).foregroundStyle(.secondary).padding(.trailing, 8)
                }
                if enFicha != nil { Button("Listo") { modelo.cerrarDetalle() }.buttonStyle(.principal) }
            }
            .llega(9, e.id, enFicha)
        }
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

    /// Abre al lado, o dentro si es una ficha, dónde se elige la hora o el sitio.
    private func aviso() -> some View {
        let t = [e.avisos.first.map { Antelacion.texto($0, todoElDia: false) }, e.avisoLugar?.texto].compactMap { $0 }
        return Fila(e.avisoLugar == nil ? "bell" : "mappin.and.ellipse", "Aviso", abierta: avisando, pulsar: { withAnimation(enFicha == nil ? .amplio : .suave) { avisando.toggle() } }) {
            Text(t.isEmpty ? "Ninguno" : t.joined(separator: " · ")).lineLimit(1).apagado(t.isEmpty)
        } debajo: {
            if enFicha != nil { AvisoCuerpo(recordatorios: modelo.recordatorios, e: e, ancho: 284).padding(.top, 2) }
        }
    }

    private func suena(_ r: Recordatorios) -> some View {
        Fila("alarm", "Que suene") {
            Toggle("Que suene hasta pararlo", isOn: Binding(get: { r.anexo(e)?.alarma == true }, set: { si in
                r.cambiarAnexo(e) { $0.alarma = si }
                if si { modelo.alarmas.pedirPermiso() }
            })).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
        .help("A la hora del aviso, este Mac suena hasta que lo paras")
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
    @ViewBuilder func llega(_ turno: Int, _ id: String, _ enFicha: Bool?) -> some View {
        if let enFicha { entra(turno, enFicha) } else { aparece(turno, escalon: 0.022, desde: CGSize(width: 14, height: 0), vez: id) }
    }
}
