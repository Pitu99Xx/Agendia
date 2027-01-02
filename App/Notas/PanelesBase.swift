import Nucleo
import SwiftUI

/// El panel abierto, al lado de lo que se ha pulsado. Se pone por encima de todo para que nada lo corte.
struct PanelesBase: View {
    let k: Cuaderno

    var body: some View {
        GeometryReader { g in
            let o = g.frame(in: .global).origin
            Junto(marco: k.panelBase?.marco.offsetBy(dx: -o.x, dy: -o.y) ?? .zero) {
                if let p = k.panelBase, let n = k.nota(p.base), let b = n.base {
                    ZStack(alignment: .topLeading) { contenido(p, n.id, b) }
                        .padding(8).panelNota(22).alPulsarFuera { k.cerrarPanelBase() }
                        .id("\(p.base)\(p.marco)")
                        .transition(.asymmetric(insertion: .scale(scale: 0.88, anchor: .topLeading).combined(with: .opacity), removal: .scale(scale: 0.95, anchor: .topLeading).combined(with: .opacity)))
                }
            }
        }
    }

    @ViewBuilder private func contenido(_ p: PanelBase, _ id: UUID, _ b: Base) -> some View {
        switch p.que {
        case .propiedad(let q): if let q = b.propiedad(q) { PanelPropiedad(k: k, base: id, b: b, p: q).id(q.id).transition(.opacity) }
        case .nueva: PanelTipos(k: k, base: id, b: b).transition(.opacity)
        case .filtro: PanelFiltro(k: k, base: id, b: b)
        case .valor(let f, let q):
            if let n = k.pagina?.id == f ? k.pagina : k.nota(f), let q = b.propiedad(q) {
                if q.tipo == .fecha { PanelFecha(k: k, ficha: f, p: q, dia: n.datos[q.id]?.dia) } else { PanelOpciones(k: k, base: id, ficha: f, p: q, puestas: q.elegidas(n.datos[q.id])) }
            }
        }
    }
}

/// Debajo de lo pulsado o, si no cabe, encima; y nunca fuera de la ventana.
private struct Junto: Layout {
    let marco: CGRect
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { proposal.replacingUnspecifiedDimensions() }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for s in subviews {
            let t = s.sizeThatFits(.unspecified), debajo = marco.maxY + 6, encima = marco.minY - 6 - t.height
            let y = debajo + t.height <= b.height - 10 ? debajo : encima >= 10 ? encima : max(10, b.height - 10 - t.height)
            // El de los filtros sale de un botón de la derecha: se alinea con él por ese lado.
            let x = marco.midX > b.width * 0.72 ? marco.maxX - t.width : marco.minX - 10
            s.place(at: CGPoint(x: b.minX + min(max(x, 10), max(10, b.width - t.width - 10)), y: b.minY + y), proposal: ProposedViewSize(t))
        }
    }
}

/// Una línea de un panel.
private struct Linea: View {
    let icono: String
    let texto: String
    var valor = ""
    var rojo = false
    let accion: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 11) {
                Image(systemName: icono).font(.system(size: 13.5, weight: .medium)).frame(width: 18)
                Text(texto).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 6)
                if !valor.isEmpty { Text(valor).font(.system(size: 13.5)).foregroundStyle(.secondary) }
            }
            .foregroundStyle(rojo ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
            .padding(.horizontal, 11).frame(height: 36).background(Color.marca.opacity(encima ? 1 : 0), in: .rect(cornerRadius: 12)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.12), value: encima)
    }
}

private struct Raya: View { var body: some View { Rectangle().fill(.primary.opacity(0.09)).frame(height: 1).padding(.horizontal, 11).padding(.vertical, 6) } }

private struct Tipos: View {
    var puesto: Propiedad.Tipo?
    let elegir: (Propiedad.Tipo) -> Void
    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 2), spacing: 0) {
            ForEach(Propiedad.Tipo.allCases, id: \.self) { t in
                Linea(icono: t.icono, texto: t.nombre) { elegir(t) }.background(Color.marca.opacity(t == puesto ? 0.8 : 0), in: .rect(cornerRadius: 12)).accessibilityAddTraits(t == puesto ? .isSelected : [])
            }
        }
    }
}

/// De qué es la propiedad nueva. También devuelve a la vista las que están ocultas.
private struct PanelTipos: View {
    let k: Cuaderno
    let base: UUID
    let b: Base

    var body: some View {
        let o = b.propiedades.filter(\.oculta)
        VStack(alignment: .leading, spacing: 0) {
            Tipos { k.anadir($0, a: base) }
            if !o.isEmpty, k.pagina?.id == base {
                Raya()
                ForEach(o) { p in Linea(icono: "eye", texto: p.nombre, valor: "Mostrar") { k.cambiar(base: base) { $0.cambiar(p.id) { $0.oculta = false } } } }
            }
        }
        .frame(width: 336)
    }
}

/// Todo lo de una propiedad: cómo se llama, de qué es y qué opciones tiene.
private struct PanelPropiedad: View {
    let k: Cuaderno
    let base: UUID
    let b: Base
    let p: Propiedad
    @State private var nombre = ""
    @State private var nueva = ""
    @State private var tipos = false
    @State private var color: UUID?
    @FocusState private var foco: Foco?
    private enum Foco { case nombre, nueva }

    var body: some View {
        let orden = b.orden == .propiedad(p.id)
        VStack(alignment: .leading, spacing: 0) {
            TextField("Nombre", text: $nombre).textFieldStyle(.plain).font(.system(size: 14, weight: .semibold)).focused($foco, equals: .nombre)
                .padding(.horizontal, 12).frame(height: 36).background(Color.marca, in: .rect(cornerRadius: 13)).padding(.bottom, 4)
                .onSubmit { k.cerrarPanelBase() }
            Linea(icono: p.tipo.icono, texto: "Tipo", valor: p.tipo.nombre) { withAnimation(.suave) { tipos.toggle() } }
            if tipos {
                Tipos(puesto: p.tipo) { t in withAnimation(.suave) { tipos = false }; k.cambiar(base: base, .suave) { $0.cambiar(p.id) { $0.tipo = t } } }.font(.system(size: 13)).padding(.vertical, 4).transition(.fila)
            }
            if p.tipo.conOpciones {
                Raya()
                let filas = ForEach(p.opciones) { o in
                    OpcionFila(k: k, base: base, p: p, o: o, abierta: color == o.id) { withAnimation(.vivo) { color = color == o.id ? nil : o.id } }.transition(.opacity)
                }
                if p.opciones.count > 7 { ScrollView { VStack(spacing: 0) { filas } }.frame(height: 260).scrollIndicators(.never) } else { filas }
                HStack(spacing: 11) {
                    Image(systemName: "plus").font(.system(size: 12.5, weight: .medium)).frame(width: 18)
                    TextField("Añadir opción", text: $nueva, prompt: Text("Añadir opción").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 14)).focused($foco, equals: .nueva).onSubmit(anadir)
                }
                .foregroundStyle(nueva.isEmpty ? .secondary : .primary).padding(.horizontal, 11).frame(height: 34)
                if p.tipo == .seleccion { Linea(icono: p.pasos ? "checkmark.square" : "square", texto: "Son pasos seguidos") { k.cambiar(base: base) { $0.cambiar(p.id) { $0.pasos.toggle() } } }.help("De lo que no ha empezado a lo terminado, como el estado de un proyecto") }
            }
            Raya()
            Linea(icono: orden ? (b.alReves ? "arrow.down" : "arrow.up") : "arrow.up.arrow.down", texto: orden && !b.alReves ? "Ordenar al revés" : "Ordenar por esta") { k.cambiar(base: base, mirando: true, .suave) { $0.ordenar(.propiedad(p.id)) } }
            Linea(icono: p.oculta ? "eye" : "eye.slash", texto: p.oculta ? "Mostrar" : "Ocultar") { k.cerrarPanelBase(); k.cambiar(base: base, .suave) { $0.cambiar(p.id) { $0.oculta.toggle() } } }.help("En la página de cada ficha se sigue viendo")
            Linea(icono: "trash", texto: "Eliminar la propiedad", rojo: true) { k.eliminar(propiedad: p, de: base) }
        }
        .frame(width: tipos ? 318 : 250)
        .onAppear { nombre = p.nombre; if p.nombre.hasPrefix(p.tipo.nombre) { trasPintar { trasPintar { foco = .nombre } } } }
        .onChange(of: foco) { antes, _ in if antes == .nombre { renombrar() } }
        .onChange(of: p.nombre) { if foco != .nombre { nombre = p.nombre } }
        .onDisappear(perform: renombrar)
    }

    private func renombrar() {
        let t = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t != p.nombre else { nombre = p.nombre; return }
        k.cambiar(base: base) { $0.cambiar(p.id) { $0.nombre = t } }
    }
    private func anadir() {
        k.cambiar(base: base) { _ = $0.opcion(nueva, en: p.id) }
        nueva = ""
        trasPintar { foco = .nueva }
    }
}

/// Una opción: su nombre, su color y eliminarla.
private struct OpcionFila: View {
    let k: Cuaderno
    let base: UUID
    let p: Propiedad
    let o: Propiedad.Opcion
    let abierta: Bool
    let abrir: () -> Void
    @State private var nombre = ""
    @State private var encima = false
    @FocusState private var dentro: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Button(action: abrir) { SenalOpcion(p: p, o: o).frame(width: 18, height: 30).contentShape(.rect) }.buttonStyle(.plain).disabled(p.pasos).accessibilityLabel("Color de \(o.nombre)")
                TextField("Opción", text: $nombre).textFieldStyle(.plain).font(.system(size: 14, weight: .medium)).focused($dentro).onSubmit { dentro = false }
                if encima { BotonQuitar("Eliminar la opción") { k.cambiar(base: base) { $0.cambiar(p.id) { $0.opciones.removeAll { $0.id == o.id } } } }.transition(.ficha) }
            }
            .padding(.horizontal, 11).frame(height: 34).background(Color.marca.opacity(encima ? 0.6 : 0), in: .rect(cornerRadius: 11)).contentShape(.rect)
            .onHover { si in withAnimation(.vivo) { encima = si } }
            if abierta {
                HStack(spacing: 9) {
                    ForEach(Array(Periodo.paleta.enumerated()), id: \.offset) { i, c in
                        Button { k.cambiar(base: base) { b in b.cambiar(p.id) { q in if let j = q.opciones.firstIndex(where: { $0.id == o.id }) { q.opciones[j].color = i } } } } label: {
                            Circle().fill(Color(c)).frame(width: 18, height: 18).overlay { Circle().strokeBorder(.primary, lineWidth: 2).padding(-3.5).opacity(o.color == i ? 1 : 0) }.contentShape(.circle)
                        }
                        .buttonStyle(Hundido()).accessibilityLabel("Color \(i + 1)").accessibilityAddTraits(o.color == i ? .isSelected : [])
                    }
                }
                .padding(.leading, 40).padding(.vertical, 8).transition(.fila)
            }
        }
        .onAppear { nombre = o.nombre }
        .onChange(of: o.nombre) { if !dentro { nombre = o.nombre } }
        .onChange(of: dentro) { if !dentro { guardar() } }
        .onDisappear { if dentro { guardar() } }
    }
    private func guardar() {
        let t = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, t != o.nombre else { nombre = o.nombre; return }
        k.cambiar(base: base) { b in b.cambiar(p.id) { q in if let j = q.opciones.firstIndex(where: { $0.id == o.id }) { q.opciones[j].nombre = t } } }
    }
}

/// Las opciones de una ficha. Al escribir se buscan y, si no está, se crea.
private struct PanelOpciones: View {
    let k: Cuaderno
    let base: UUID
    let ficha: UUID
    let p: Propiedad
    let puestas: [Propiedad.Opcion]
    @State private var texto = ""
    @State private var marcada = 0
    @FocusState private var dentro: Bool
    private static let alto = 34.0

    var body: some View {
        let t = texto.trimmingCharacters(in: .whitespaces), salen = p.opciones.filter { t.isEmpty || $0.nombre.sencillo.contains(t.sencillo) }
        let crear = !t.isEmpty && !p.opciones.contains { $0.nombre.sencillo == t.sencillo }, n = salen.count + (crear ? 1 : 0)
        VStack(spacing: 5) {
            TextField("Busca o crea una opción", text: $texto, prompt: Text(p.opciones.isEmpty ? "Escribe la primera opción" : "Busca o crea una opción").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 13.5)).focused($dentro)
                .padding(.horizontal, 12).frame(height: 34).background(Color.marca, in: .rect(cornerRadius: 12))
                .onSubmit { if salen.indices.contains(marcada) { elegir(salen[marcada]) } else if crear { nueva(t) } }
                .onKeyPress(.downArrow) { mover(1, n) }.onKeyPress(.upArrow) { mover(-1, n) }
            if n > 0 {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(salen.enumerated()), id: \.element.id) { i, o in
                            fila(i) { SenalOpcion(p: p, o: o).frame(width: 18); Text(o.nombre).lineLimit(1) } detras: { Image(systemName: "checkmark").font(.system(size: 11.5, weight: .bold)).opacity(puestas.contains(o) ? 1 : 0) } accion: { elegir(o) }
                                .accessibilityAddTraits(puestas.contains(o) ? .isSelected : []).transition(.opacity)
                        }
                        if crear { fila(salen.count) { Image(systemName: "plus").font(.system(size: 12, weight: .semibold)).foregroundStyle(.tint).frame(width: 18); Text("Crear «\(t)»").lineLimit(1) } detras: {} accion: { nueva(t) } }
                    }
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize).frame(height: Double(min(n, 8)) * Self.alto)
            }
        }
        .frame(width: 244).animation(.vivo, value: n)
        .onAppear { trasPintar { trasPintar { dentro = true } } }
        .onChange(of: texto) { marcada = 0 }
    }

    private func fila(_ i: Int, @ViewBuilder _ c: () -> some View, @ViewBuilder detras: () -> some View, accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            HStack(spacing: 9) { c(); Spacer(minLength: 4); detras() }.font(.system(size: 14, weight: .medium))
                .padding(.horizontal, 10).frame(height: Self.alto).background(Color.marca.opacity(i == marcada ? 1 : 0), in: .rect(cornerRadius: 11)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { if $0 { marcada = i } }
    }
    private func mover(_ n: Int, _ total: Int) -> KeyPress.Result {
        guard total > 0 else { return .ignored }
        marcada = (min(marcada, total - 1) + n + total) % total
        return .handled
    }
    /// Una selección se cierra al elegir; las etiquetas, no: suelen ser varias.
    private func elegir(_ o: Propiedad.Opcion) {
        let ya = puestas.contains(o)
        k.poner(ficha, p.id) { d in
            if p.tipo == .seleccion { d.opciones = ya ? [] : [o.id] } else if ya { d.opciones.removeAll { $0 == o.id } } else { d.opciones.append(o.id) }
        }
        texto = ""
        if p.tipo == .seleccion { k.cerrarPanelBase() }
    }
    private func nueva(_ t: String) {
        var o: Propiedad.Opcion?
        k.cambiar(base: base) { o = $0.opcion(t, en: p.id) }
        if let o { elegir(o) }
    }
}

private struct PanelFecha: View {
    let k: Cuaderno
    let ficha: UUID
    let p: Propiedad
    let dia: Int?

    var body: some View {
        let alm = Almanaque()
        VStack(spacing: 4) {
            EligeFecha(fecha: Binding(get: { dia.map(alm.fecha) ?? .now }, set: { f in k.poner(ficha, p.id) { $0.dia = alm.numero(f) }; k.cerrarPanelBase() }), calendario: .current, conHora: false).padding(4)
            if dia != nil { Linea(icono: "xmark", texto: "Quitar la fecha") { k.poner(ficha, p.id) { $0.dia = nil }; k.cerrarPanelBase() } }
        }
        .frame(width: 252)
    }
}

/// Qué fichas se ven, en qué orden y cómo se reparten.
private struct PanelFiltro: View {
    let k: Cuaderno
    let base: UUID
    let b: Base

    var body: some View {
        let filtran = b.propiedades.filter { $0.tipo == .casilla || $0.tipo.conOpciones && !$0.opciones.isEmpty }
        VStack(alignment: .leading, spacing: 18) {
            ForEach(filtran) { p in
                trozo(p.nombre) {
                    Flujo(hueco: 6) {
                        if p.tipo == .casilla {
                            pildora(p, Base.si, "Sí"); pildora(p, Base.no, "No")
                        } else { ForEach(p.opciones) { o in pildora(p, o.id, o.nombre, p.pasos ? nil : Color(o.tinte)) } }
                    }
                }
            }
            trozo("Ordenar por") {
                segmentos(ordenes, b.orden) { o in k.cambiar(base: base, mirando: true, .suave) { if $0.orden != o { $0.ordenar(o) } } }
            }
            if b.vista == .tablero, b.agrupables.count > 1, let g = b.columnas {
                trozo("Agrupar el tablero por") { segmentos(b.agrupables.map { ($0.id, $0.nombre) }, g.id) { id in k.cambiar(base: base, mirando: true, .suave) { $0.grupo = id } } }
            }
            if b.vista == .calendario, b.fechas.count > 1, let d = b.calendario {
                trozo("Colocar por") { segmentos(b.fechas.map { ($0.id, $0.nombre) }, d.id) { id in k.cambiar(base: base, mirando: true, .suave) { $0.dia = id } } }
            }
        }
        .frame(width: 286).padding(10)
    }

    /// A mano, por la primera fecha y por el nombre; si se ha elegido otra en la tabla, también esa.
    private var ordenes: [(Base.Orden, String)] {
        var o: [(Base.Orden, String)] = [(.mano, "A mano")]
        if let f = b.calendario { o.append((.propiedad(f.id), f.nombre)) }
        o.append((.nombre, "Nombre"))
        if case .propiedad(let id) = b.orden, let p = b.propiedad(id), !o.contains(where: { $0.0 == b.orden }) { o.append((b.orden, p.nombre)) }
        return o
    }

    private func trozo(_ t: String, @ViewBuilder _ c: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary); c() }
    }
    /// Si no caben en una línea, como píldoras.
    @ViewBuilder private func segmentos<V: Hashable>(_ o: [(V, String)], _ puesto: V, _ poner: @escaping (V) -> Void) -> some View {
        if o.count <= 4, o.allSatisfy({ $0.1.count <= 34 / max(o.count, 1) }) {
            Segmentos(opciones: o.map { ($0.0, $0.1, 280 / Double(o.count)) }, elegido: Binding(get: { puesto }, set: poner), plano: true)
        } else {
            Flujo(hueco: 6) { ForEach(Array(o.enumerated()), id: \.offset) { _, x in Pildora(texto: x.1, puesta: x.0 == puesto) { poner(x.0) } } }
        }
    }

    private func pildora(_ p: Propiedad, _ o: UUID, _ t: String, _ color: Color? = nil) -> some View {
        let si = b.filtros[p.id]?.contains(o) == true
        return Button { k.cambiar(base: base, mirando: true, .suave) { $0.alternar(o, en: p.id) } } label: {
            HStack(spacing: 7) { if let color { Circle().fill(color).frame(width: 8, height: 8) }; Text(t).font(.system(size: 13, weight: .semibold)).lineLimit(1) }
                .foregroundStyle(si ? Color.ahoraTexto : .primary).padding(.horizontal, 12).frame(height: 30)
                .background { Capsule().fill(Color.marca.opacity(0.9)); Capsule().fill(Color.ahora).opacity(si ? 1 : 0).scaleEffect(si ? 1 : 0.86) }.contentShape(.capsule)
        }
        .buttonStyle(Hundido()).accessibilityAddTraits(si ? .isSelected : [])
    }
}
