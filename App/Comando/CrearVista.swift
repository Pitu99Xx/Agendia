import Nucleo
import SwiftUI

/// Se escribe «Revisar informes mañana a las 17» y la app entiende el resto. Lo entendido se señala y sale debajo.
struct CrearVista: View {
    let modelo: Modelo
    @State private var texto: String
    @State private var tipo: Elemento.Tipo
    @State private var elegida: [Elemento.Tipo: Coleccion] = [:]
    @State private var eligiendo = false
    @State private var lugar = ""
    @State private var notas = ""
    /// Sin tocarlo, el que toca según lo escrito.
    @State private var aviso: Int??
    @State private var alarma = false
    /// Un evento sin hora puede ocupar todo el día; un recordatorio sin día puede ser para hoy.
    @State private var otra = false
    @State private var fallo: String?
    @State private var temblor = 0
    @State private var creando = false
    @FocusState private var dentro: Bool

    init(modelo: Modelo, texto: String) {
        self.modelo = modelo
        _texto = State(initialValue: texto)
        _tipo = State(initialValue: modelo.seccion == .recordatorios ? .recordatorio : .evento)
        _otra = State(initialValue: false)
    }

    var body: some View {
        let f = Frase(texto, colecciones: colecciones), p = propuesta(f)
        VStack(alignment: .leading, spacing: 0) {
            Segmentos(opciones: [(.evento, "Evento", 257), (.recordatorio, "Recordatorio", 257)], elegido: $tipo, plano: true, alto: 34)
                .aparece(0, espera: 0.08, escalon: 0.032, desde: Self.abajo).padding(.bottom, 16)
            campo(f).modifier(Temblor(veces: temblor)).aparece(1, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            fichas(f, p).frame(minHeight: 32, alignment: .topLeading).padding(.top, 10).padding(.bottom, 8).aparece(2, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            VStack(spacing: 7) { filas(f, p); NotasCaja(texto: $notas) }.aparece(3, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            if let fallo { Text(fallo).font(.system(size: 13)).foregroundStyle(.red).padding(.top, 10).padding(.horizontal, 6).transition(.fila) }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancelar") { modelo.cerrarComando() }.buttonStyle(.accion)
                Button { crear() } label: { Rueda(tipo == .evento ? "Crear evento" : "Crear recordatorio") }.buttonStyle(.principal).opacity(f.titulo.isEmpty ? 0.45 : 1)
            }
            .padding(.top, 14).aparece(4, espera: 0.08, escalon: 0.032, desde: Self.abajo)
        }
        .padding(20)
        .animation(.suave, value: tipo)
        .animation(.vivo, value: f)
        .animation(.vivo, value: otra)
        .animation(.suave, value: fallo)
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: tipo) { eligiendo = false; aviso = nil; otra = false }
        .onChange(of: texto) { fallo = nil }
    }

    private static let abajo = CGSize(width: 0, height: 12)

    // MARK: Lo que saldría

    private var colecciones: [Coleccion] { tipo == .evento ? modelo.agenda.editables : modelo.recordatorios.listas.filter(\.editable) }

    private func propuesta(_ f: Frase) -> Propuesta {
        let c = elegida[tipo] ?? f.coleccion ?? (tipo == .evento ? modelo.agenda.calendarioPropuesto : modelo.recordatorios.destino)
        // En Hoy, lo que se apunta es para hoy si no se dice otra cosa.
        return Propuesta(f, tipo: tipo, en: c, otra: otra, paraHoy: modelo.seccion == .hoy, lugar: lugar, notas: notas, aviso: aviso)
    }

    private func nombre(_ d: Date) -> String { Cuando.texto(d, conHora: false, ahora: .now) }

    // MARK: Piezas

    private func campo(_ f: Frase) -> some View {
        CampoFrase(texto: $texto, frase: f, pista: "Escribe qué y cuándo", letra: 22, dentro: $dentro, alEnviar: crear).padding(.horizontal, 6)
    }

    private func fichas(_ f: Frase, _ p: Propuesta) -> some View {
        Flujo(hueco: 8) {
            if texto.isEmpty {
                ForEach(["Revisar informes mañana a las 17", "Comprar pan el viernes"], id: \.self) { t in
                    Button { texto = t; dentro = true } label: { FichaGris(texto: t) }.buttonStyle(.plain).transition(.ficha)
                }
            } else {
                if let d = f.dia { FichaEntendida(icono: "calendar", texto: nombre(d)) }
                if f.empieza != nil { FichaEntendida(icono: "clock", texto: f.horas(tipo)) }
                if f.ritmo != .nunca { FichaEntendida(icono: "repeat", texto: f.ritmo.nombre) }
                if elegida[tipo] == nil, let c = f.coleccion { FichaEntendida(icono: "list.bullet", texto: c.nombreVisible) }
                if tipo == .recordatorio {
                    if f.prioridad != .ninguna { FichaEntendida(icono: "flag", texto: f.prioridad.nombre) }
                    ForEach(f.etiquetas, id: \.self) { FichaEntendida(icono: "tag", texto: $0) }
                }
                if let s = p.supuesto {
                    Button { otra.toggle() } label: { FichaGris(texto: s, cambia: p.cambia) }.buttonStyle(.plain).disabled(!p.cambia).transition(.ficha)
                        .help(p.cambia ? "Pulsa para cambiarlo, o escríbelo" : "Es lo que se entiende si no dices otra cosa")
                }
            }
        }
    }

    @ViewBuilder private func filas(_ f: Frase, _ p: Propuesta) -> some View {
        if tipo == .evento {
            if let c = p.coleccion {
                Fila("calendar", "Calendario", abierta: eligiendo, pulsar: { withAnimation(.suave) { eligiendo.toggle() } }) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(eligiendo ? 180 : 0))
                } debajo: {
                    EligeCalendario(agenda: modelo.agenda, elegido: c) { x in
                        elegida[.evento] = x
                        withAnimation(.suave) { eligiendo = false }
                        dentro = true
                    }
                }
                .con(c)
            } else {
                Text("No hay ningún calendario en el que se pueda escribir.").foregroundStyle(.secondary)
            }
            Fila("mappin.and.ellipse", "Lugar") {
                TextField("Lugar", text: $lugar, prompt: Text(verbatim: "")).textFieldStyle(.plain).multilineTextAlignment(.trailing).onSubmit(crear)
                    .overlay(alignment: .trailing) { if lugar.isEmpty { Text("Añadir").foregroundStyle(.secondary).allowsHitTesting(false).accessibilityHidden(true) } }
            }
            filaAviso(p)
        } else {
            if let c = p.coleccion {
                Fila("list.bullet", "Lista", menu: {
                    Picker("Lista", selection: Binding(get: { c }, set: { elegida[.recordatorio] = $0 })) { ForEach(colecciones) { Text($0.nombre).tag($0) } }.pickerStyle(.inline).labelsHidden()
                }) {
                    HStack(spacing: 7) {
                        Circle().fill(Color(c.tinte)).frame(width: 9, height: 9)
                        Text(c.nombre).lineLimit(1)
                    }
                }
            } else {
                Text("Primero crea una lista, con el «+» de la barra lateral.").foregroundStyle(.secondary)
            }
            filaAviso(p)
            if p.e?.avisos.isEmpty == false {
                Fila("alarm", "Que suene hasta pararlo") {
                    Toggle("Que suene hasta pararlo", isOn: $alarma).labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                .transition(.fila)
            }
        }
    }

    private func filaAviso(_ p: Propuesta) -> some View {
        let entero = p.e?.sinHora ?? true, actual = p.e?.avisos.first
        // Un recordatorio sin hora no tiene cuándo avisar.
        let puede = p.e?.inicio != nil && (tipo == .evento || !entero)
        return Fila("bell", "Aviso", menu: {
            Picker("Aviso", selection: Binding(get: { actual }, set: { aviso = .some($0) })) {
                Text("Ninguno").tag(Int?.none)
                ForEach(Antelacion.opciones(todoElDia: entero), id: \.self) { Text(Antelacion.texto($0, todoElDia: entero)).tag(Int?.some($0)) }
            }
            .pickerStyle(.inline).labelsHidden()
        }) {
            Rueda(actual.map { Antelacion.texto($0, todoElDia: entero) } ?? (puede ? "Ninguno" : "Di una hora")).apagado(actual == nil)
        }
        .disabled(!puede)
    }

    private func crear() {
        let f = Frase(texto, colecciones: colecciones), p = propuesta(f)
        guard !creando else { return }
        guard !f.titulo.isEmpty, let e = p.e else { temblor += 1; trasPintar { dentro = true }; return }
        creando = true
        var t = tipo == .recordatorio ? f.etiquetas : []
        // Lo que se crea viendo unas etiquetas las lleva: si no, no se vería.
        if tipo == .recordatorio, modelo.seccion == .recordatorios { t += (modelo.recordatorios.etiquetasVistas ?? []).filter { !t.contains($0) } }
        let suena = alarma && !e.avisos.isEmpty && tipo == .recordatorio
        if suena { modelo.alarmas.pedirPermiso() }
        Task {
            fallo = await modelo.crear(e, etiquetas: t, alarma: suena)
            creando = false
        }
    }
}

extension AnyTransition {
    static var ficha: AnyTransition { .scale(scale: 0.8).combined(with: .opacity) }
}
