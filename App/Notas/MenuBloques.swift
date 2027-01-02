import Nucleo
import SwiftUI

/// Lo que sale al escribir «/». Se mueve con las flechas sin dejar de escribir.
struct MenuBloques: View {
    let cuaderno: Cuaderno
    let i: Cuaderno.Insercion
    static let fila = 40.0, vistas = 8, alto = Double(vistas) * fila + 14
    @State private var dentro = false

    var body: some View {
        let o = cuaderno.opciones
        ScrollViewReader { r in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(o.enumerated()), id: \.element.id) { j, x in
                        Button { cuaderno.elegirOpcion(x) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: x.icono).font(.system(size: 15, weight: .medium)).frame(width: 20)
                                Text(x.nombre).font(.system(size: 14, weight: .semibold))
                                Spacer(minLength: 0)
                            }
                            .foregroundStyle(j == i.indice ? .white : .primary)
                            .padding(.horizontal, 12).frame(height: Self.fila).contentShape(.rect)
                        }
                        .buttonStyle(.plain).id(x.id)
                        .onHover { if $0 { cuaderno.insercion?.indice = j } }
                        .aparece(j, espera: 0.03, escalon: 0.02).transition(.opacity)
                    }
                }
                .background(alignment: .top) {
                    RoundedRectangle(cornerRadius: 14).fill(.tint).frame(height: Self.fila).offset(y: Double(i.indice) * Self.fila).animation(.vivo, value: i.indice)
                }
            }
            .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
            .onChange(of: i.indice) { if o.indices.contains(i.indice) { r.scrollTo(o[i.indice].id) } }
        }
        .frame(width: 256, height: Double(min(o.count, Self.vistas)) * Self.fila)
        .padding(7).panelNota(22)
        .animation(.vivo, value: i.filtro)
    }
}

extension View {
    /// Un panel de cristal que flota sobre la página.
    func panelNota(_ radio: Double) -> some View {
        background(Color.tarjeta.opacity(0.72)).clipShape(.rect(cornerRadius: radio)).glassEffect(.regular, in: .rect(cornerRadius: radio))
            .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
    }
}

/// Una lista corta con su campo para buscar. Se maneja también con las flechas.
struct Buscador: View {
    struct Linea: Identifiable { var id: String; var icono: String; var tinte: Color?; var texto: String; var detalle = ""; var elegir: () -> Void }
    let pista: String
    let lineas: (String) -> [Linea]
    @State private var texto = ""
    @State private var marcada = 0
    @FocusState private var dentro: Bool

    var body: some View {
        let l = lineas(texto)
        VStack(spacing: 6) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                TextField(pista, text: $texto, prompt: Text(pista).foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 13.5)).focused($dentro)
                    .onSubmit { let l = lineas(texto); if l.indices.contains(marcada) { l[marcada].elegir() } }
                    .onKeyPress(.downArrow) { mover(1, l.count) }.onKeyPress(.upArrow) { mover(-1, l.count) }
            }
            .padding(.horizontal, 11).frame(height: 34).background(Color.marca, in: .rect(cornerRadius: 11))
            VStack(spacing: 1) {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, x in
                    Button(action: x.elegir) {
                        HStack(spacing: 10) {
                            Image(systemName: x.icono).font(.system(size: 13, weight: .medium)).foregroundStyle(x.tinte ?? .secondary).frame(width: 18)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(x.texto).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                if !x.detalle.isEmpty { Text(x.detalle).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1) }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10).frame(height: 40)
                        .background(Color.marca.opacity(i == marcada ? 1 : 0), in: .rect(cornerRadius: 10)).contentShape(.rect)
                    }
                    .buttonStyle(.plain).onHover { if $0 { marcada = i } }.transition(.opacity).accessibilityAddTraits(i == marcada ? .isSelected : [])
                }
            }
        }
        .animation(.suave, value: l.map(\.id)).animation(.easeOut(duration: 0.12), value: marcada)
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: texto) { marcada = 0 }
    }

    private func mover(_ n: Int, _ total: Int) -> KeyPress.Result {
        guard total > 0 else { return .ignored }
        marcada = (min(marcada, total - 1) + n + total) % total
        return .handled
    }
}

/// Un evento o un recordatorio al que vincular la página. De lo que se repite se elige si es ese día o siempre.
struct EligeCosa: View {
    let modelo: Modelo
    let elegir: (Vinculo) -> Void
    @State private var eventos: [Elemento] = []
    @State private var repetido: Elemento?

    var body: some View {
        ZStack(alignment: .top) {
            if let e = repetido {
                SoloOSiempre(e: e) { elegir(modelo.cuaderno.vinculo(e, serie: $0)) }.transition(.offset(x: 20).combined(with: .opacity))
            } else {
                Buscador(pista: "Busca un evento o recordatorio") { t in
                    salen(t).map { e in
                        Buscador.Linea(id: e.id, icono: e.tipo == .recordatorio ? (e.hecho ? "checkmark.square" : "square") : "calendar", tinte: Color(e.coleccion.tinte), texto: e.titulo,
                                       detalle: e.inicio.map { Cuando.texto($0, conHora: !e.sinHora, ahora: .now) } ?? e.coleccion.nombre) {
                            if e.tipo != .recordatorio, e.repetido { withAnimation(.suave) { repetido = e } } else { elegir(modelo.cuaderno.vinculo(e)) }
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .task { eventos = modelo.agenda.paraBuscar() }
    }

    private func salen(_ t: String) -> [Elemento] {
        let t = t.trimmingCharacters(in: .whitespaces).sencillo, r = modelo.recordatorios
        guard !t.isEmpty else {
            let hoy = Calendar.current.startOfDay(for: .now)
            return Array((eventos.filter { $0.inicio! >= hoy } + r.proximos).sorted { $0.inicio! < $1.inicio! }.prefix(6))
        }
        return Array(eventos.filter { $0.titulo.sencillo.contains(t) }.prefix(4) + r.buscar(t).prefix(3))
    }
}

struct SoloOSiempre: View {
    let e: Elemento
    let elegir: (_ serie: Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("«\(e.titulo)» se repite").font(.system(size: 13.5, weight: .semibold)).lineLimit(2)
            Flujo {
                Pildora(texto: e.inicio.map { "Solo el " + $0.formatted(.dateTime.day().month(.wide)) } ?? "Solo este día", puesta: false) { elegir(false) }
                Pildora(texto: "Toda la serie", puesta: false) { elegir(true) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(4)
    }
}

/// Una de las páginas, o una nueva con lo que se haya escrito.
struct EligeNota: View {
    let cuaderno: Cuaderno
    var menos: Set<UUID> = []
    /// Sin identificador, hay que crearla con ese título.
    var nueva: ((String) -> Void)?
    let elegir: (UUID) -> Void

    var body: some View {
        Buscador(pista: "Busca una página") { t in
            let s = t.trimmingCharacters(in: .whitespaces)
            let salen = cuaderno.lista.filter { !menos.contains($0.id) && (nueva == nil || $0.base == nil) && (s.isEmpty || $0.titulo.sencillo.contains(s.sencillo)) }.sorted { $0.cambiada > $1.cambiada }.prefix(5)
            var l = salen.map { n in Buscador.Linea(id: n.id.uuidString, icono: n.icono, texto: n.nombre, detalle: cuaderno.nota(n.madre)?.nombre ?? "") { elegir(n.id) } }
            if let nueva { l.append(Buscador.Linea(id: "nueva", icono: "plus", tinte: .accentColor, texto: s.isEmpty ? "Página nueva" : "Página nueva: «\(s)»") { nueva(s) }) }
            return l
        }
    }
}
