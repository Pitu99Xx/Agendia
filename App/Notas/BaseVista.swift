import Nucleo
import SwiftUI

/// Una base de datos: las mismas fichas en tablero, tabla, lista o calendario.
struct BaseVista: View {
    let modelo: Modelo
    let n: Nota
    let b: Base
    let dentro: Bool
    let tituloQuieto: Bool
    let alMedirTitulo: (CGRect) -> Void
    private var k: Cuaderno { modelo.cuaderno }
    static let titulo = Letra(tamano: 30, peso: .bold, linea: 36, apretada: -0.7)

    var body: some View {
        let todas = k.fichas(de: n.id), v = b.ver(todas)
        GeometryReader { g in
            VStack(alignment: .leading, spacing: 0) {
                if n.madre != nil { RutaBase(k: k, n: n).entraEn(0, dentro).padding(.bottom, 2) }
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 1) {
                        CampoNota(cuaderno: k, nota: n.id, campo: .titulo, texto: n.titulo, letra: Self.titulo, pista: "Sin título", pistaFija: true, vez: k.foco?.vez ?? 0)
                            .opacity(tituloQuieto ? 1 : 0).onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { alMedirTitulo($0) }
                        Rueda(cuenta(v.count, todas.count)).font(.system(size: 14)).foregroundStyle(.secondary).entraEn(0, dentro)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    HStack(spacing: 8) {
                        EligeVista(vista: b.vista, corto: g.size.width < 840) { x in k.cambiar(base: n.id, mirando: true, .suave) { $0.vista = x } }
                        utiles
                    }
                    .entraEn(1, dentro)
                }
                .padding(.bottom, 14)
                if !b.activos.isEmpty { FiltrosPuestos(k: k, base: n.id, b: b).padding(.bottom, 14).transition(.offset(y: -8).combined(with: .opacity)) }
                ZStack(alignment: .topLeading) {
                    switch b.vista {
                    case .tablero: TableroVista(k: k, n: n, b: b, fichas: todas, ancho: g.size.width).transition(Self.cambio)
                    case .tabla: TablaBase(k: k, n: n, b: b, fichas: v, ancho: g.size.width).transition(Self.cambio)
                    case .lista: ListaBase(k: k, n: n, b: b, fichas: v).transition(Self.cambio)
                    case .calendario: CalendarioBase(k: k, n: n, b: b, fichas: v, alto: g.size.height - 130).transition(Self.cambio)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .entraEn(2, dentro)
            }
        }
        .padding(.horizontal, 28).padding(.top, 14)
        .background { Color.fondo.contentShape(.rect).onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil) } }
    }

    private static let cambio = AnyTransition.asymmetric(insertion: .offset(y: 12).combined(with: .opacity), removal: .opacity.animation(.easeOut(duration: 0.1)))

    private func cuenta(_ v: Int, _ n: Int) -> String { v == n ? (n == 1 ? "1 ficha" : "\(n) fichas") : "\(v) de \(n) fichas" }

    private var utiles: some View {
        HStack(spacing: 2) {
            let abierto = k.panelBase?.que == .filtro
            Ancla { k.abrirPanel(.filtro, de: n.id, $0) } contenido: {
                Image(systemName: "line.3.horizontal.decrease").font(.system(size: 14, weight: .semibold)).frame(width: 36, height: 32)
                    .background(Color.marca.opacity(abierto ? 1 : 0), in: .capsule)
                    .overlay(alignment: .topTrailing) { Circle().fill(.tint).frame(width: 7, height: 7).padding(5).opacity(b.activos.isEmpty ? 0 : 1).scaleEffect(b.activos.isEmpty ? 0.3 : 1) }
            }
            .help("Filtrar y ordenar").accessibilityLabel("Filtrar y ordenar")
            Menu { AccionesNota(cuaderno: k, n: n) } label: { Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold)).frame(width: 36, height: 32).contentShape(.capsule) }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize().accessibilityLabel("Más")
        }
        .padding(3).glassEffect(.regular, in: .capsule)
    }
}

/// De qué página cuelga la base.
private struct RutaBase: View {
    let k: Cuaderno
    let n: Nota
    var body: some View {
        HStack(spacing: 2) { if let m = k.nota(n.madre) { BotonCamino(icono: "chevron.left", texto: m.nombre) { k.abrir(m.id) } } }.frame(height: 34).padding(.leading, -8)
    }
}

/// Las cuatro vistas, con la marca que se desliza. Si no hay sitio, solo los dibujos.
private struct EligeVista: View {
    let vista: Base.Vista
    let corto: Bool
    let poner: (Base.Vista) -> Void
    @Namespace private var marca

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Base.Vista.allCases, id: \.self) { v in
                let es = v == vista
                Button { poner(v) } label: {
                    HStack(spacing: 7) {
                        Image(systemName: v.icono).font(.system(size: 13, weight: .medium))
                        if !corto { Text(v.nombre).font(.system(size: 13, weight: .semibold)).fixedSize() }
                    }
                    .foregroundStyle(es ? .primary : .secondary).padding(.leading, corto ? 11 : 11).padding(.trailing, corto ? 11 : 13).frame(height: 32)
                    .background { if es { Capsule().fill(Color.pulgar).shadow(color: .black.opacity(0.12), radius: 3, y: 1).matchedGeometryEffect(id: "marca", in: marca) } }
                    .contentShape(.capsule)
                }
                .buttonStyle(.plain).help(v.nombre).accessibilityLabel(v.nombre).accessibilityAddTraits(es ? .isSelected : [])
            }
        }
        .animation(.vivo, value: vista)
        .padding(3).glassEffect(.regular, in: .capsule)
    }
}

/// Los filtros que están quitando fichas. Pulsarlos los retira.
private struct FiltrosPuestos: View {
    let k: Cuaderno
    let base: UUID
    let b: Base

    var body: some View {
        Flujo(hueco: 7) {
            ForEach(b.activos, id: \.propiedad.id) { p, o in
                ForEach(o, id: \.self) { id in
                    let t = p.tipo == .casilla ? "\(p.nombre): \(id == Base.si ? "sí" : "no")" : p.opciones.first { $0.id == id }?.nombre ?? ""
                    Button { k.cambiar(base: base, mirando: true, .suave) { $0.alternar(id, en: p.id) } } label: {
                        HStack(spacing: 7) { Text(t).font(.system(size: 13, weight: .semibold)); Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary) }
                            .padding(.leading, 12).padding(.trailing, 10).frame(height: 28).background(Color.marca, in: .capsule).contentShape(.capsule)
                    }
                    .buttonStyle(Hundido()).accessibilityLabel("Quitar el filtro \(t)").transition(.ficha)
                }
            }
        }
    }
}

/// Con qué empieza una base recién hecha.
struct BaseNueva: View {
    let k: Cuaderno

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cada ficha es una página con los mismos datos arriba.").font(.system(size: 16)).foregroundStyle(.secondary).padding(.bottom, 34)
            Text("Empieza con").font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3), spacing: 12) {
                ForEach(Base.inicios) { i in Comienzo(icono: i.icono, nombre: i.nombre, detalle: i.detalle) { k.empezar(i) } }
                Comienzo(icono: "plus", nombre: "En blanco", detalle: "Solo el nombre de cada ficha", nueva: true) { k.empezar(nil) }
            }
        }
        .padding(.top, 10)
    }
}

/// «+ Nueva ficha», al final de cada columna o de la tabla.
struct NuevaFicha: View {
    let crear: (CGRect) -> Void
    @State private var encima = false
    var body: some View {
        Ancla(accion: crear) {
            HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 12.5, weight: .medium)); Text("Nueva ficha").font(.system(size: 14)); Spacer(minLength: 0) }
                .foregroundStyle(encima ? .primary : .secondary).padding(.horizontal, 10).frame(height: 36).background(Color.marca.opacity(encima ? 0.7 : 0), in: .rect(cornerRadius: 12))
        }
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.13), value: encima)
    }
}

/// Lo que falta para poder ver las fichas así.
private struct Falta: View {
    let texto: String
    let boton: String
    let accion: () -> Void
    var body: some View {
        VStack(spacing: 14) {
            Text(texto).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 360)
            Button(boton, action: accion).buttonStyle(.principal)
        }
        .font(.system(size: 15)).frame(maxWidth: .infinity).padding(.top, 120)
    }
}

extension View {
    /// Anota dónde está la ficha, para que su página nazca de ahí y vuelva ahí.
    func hueco(_ k: Cuaderno, _ id: UUID, dx: Double, dy: Double, letra: Double) -> some View {
        onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { k.huecos[id] = Hueco(marco: $0, dx: dx, dy: dy, letra: letra) }
    }
    /// Pulsarla abre su página. No es un botón para que también se pueda arrastrar.
    func abreFicha(_ k: Cuaderno, _ f: Nota) -> some View {
        contentShape(.rect).onTapGesture { k.abrir(f.id, desde: k.huecos[f.id]?.marco) }
            .contextMenu { AccionesNota(cuaderno: k, n: f) }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isButton).accessibilityAction { k.abrir(f.id, desde: k.huecos[f.id]?.marco) }
    }
}

// MARK: Tablero

/// Una columna por opción. Las fichas se arrastran de una a otra y las demás les hacen sitio.
private struct TableroVista: View {
    let k: Cuaderno
    let n: Nota
    let b: Base
    let fichas: [Nota]
    let ancho: Double
    @Environment(\.colorScheme) private var luz
    @State private var arrastre: Arrastre?
    @State private var caja = Caja()

    private struct Arrastre: Equatable {
        var ficha: Nota
        var de: UUID
        var marco: CGRect
        var corrido = CGSize.zero
        var a: UUID
        var i: Int
        var suelto = false
    }
    private final class Caja { var tarjetas: [String: CGRect] = [:]; var columnas: [UUID: CGRect] = [:]; var origen = CGPoint.zero }
    private static let cima = 42.0, hueco = 9.0

    var body: some View {
        let g = b.grupos(fichas)
        if let p = b.columnas, !g.isEmpty {
            let w = min(322, max(186, (ancho - Double(g.count - 1) * 12) / Double(g.count)))
            ScrollView(w * Double(g.count) + Double(g.count - 1) * 12 > ancho + 1 ? [.vertical, .horizontal] : .vertical) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(puestas(g)) { c in columna(c, p).frame(width: w).transition(.opacity) }
                }
                .padding(.bottom, 90).padding(.top, 2)
            }
            .scrollIndicators(.never)
            .simultaneousGesture(DragGesture(minimumDistance: 6, coordinateSpace: .global).onChanged { mover($0, g) }.onEnded { _ in soltar(p) })
            .overlay(alignment: .topLeading) {
                if let a = arrastre {
                    TarjetaFicha(b: b, f: a.ficha, menos: p.id).frame(width: a.marco.width)
                        .scaleEffect(a.suelto ? 1 : 1.03).rotationEffect(.degrees(a.suelto ? 0 : 1.2))
                        .shadow(color: .black.opacity(a.suelto ? 0 : 0.2), radius: 18, y: 12)
                        .offset(x: a.marco.minX - caja.origen.x + a.corrido.width, y: a.marco.minY - caja.origen.y + a.corrido.height)
                        .allowsHitTesting(false).transition(.identity)
                }
            }
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { caja.origen = $0 }
        } else {
            Falta(texto: "El tablero reparte las fichas según una propiedad de tipo Selección o Etiquetas. Aún no hay ninguna.", boton: "Añadir Estado") {
                k.cambiar(base: n.id, .suave) { b in
                    b.propiedades.append(Base.inicios[0].base.propiedades[0])
                }
            }
        }
    }

    private func clave(_ c: UUID, _ f: UUID) -> String { "\(c)|\(f)" }

    private func columna(_ c: Base.Grupo, _ p: Propiedad) -> some View {
        VStack(alignment: .leading, spacing: Self.hueco) {
            HStack(spacing: 8) {
                if let o = c.opcion { SenalOpcion(p: p, o: o) }
                Text(c.opcion?.nombre ?? "Sin \(p.nombre.lowercased())").font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Rueda("\(c.fichas.count)").font(.system(size: 13.5)).monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.horizontal, 7).frame(height: Self.cima - Self.hueco - 2).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            // Una columna muy larga solo monta lo que se ve.
            if c.fichas.count > 40 { LazyVStack(spacing: Self.hueco) { tarjetas(c, p) } } else { tarjetas(c, p) }
            NuevaFicha { k.crearFicha(en: n.id, opcion: c.id, desde: $0) }
        }
        .padding(10)
        .frame(minHeight: 420, alignment: .top)
        .background(Color.marca.opacity(arrastre?.a == c.id && arrastre?.suelto == false ? 0.75 : 0.45 * (luz == .dark ? 0.45 : 1)), in: .rect(cornerRadius: 24))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.columnas[c.id] = $0 }
    }

    private func tarjetas(_ c: Base.Grupo, _ p: Propiedad) -> some View {
        ForEach(c.fichas) { f in
            let esta = arrastre?.ficha.id == f.id && arrastre?.a == c.id
            TarjetaFicha(b: b, f: f, menos: p.id).opacity(esta ? 0 : 1)
                .background { if esta { RoundedRectangle(cornerRadius: 17).fill(Color.marca.opacity(0.7)) } }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.tarjetas[clave(c.id, f.id)] = $0 }
                .hueco(k, f.id, dx: 15, dy: 13, letra: 15).abreFicha(k, f)
                .transition(arrastre == nil ? .scale(scale: 0.92).combined(with: .opacity) : .identity)
        }
    }

    /// Mientras se arrastra, la ficha ya está en su hueco nuevo.
    private func puestas(_ g: [Base.Grupo]) -> [Base.Grupo] {
        guard let a = arrastre else { return g }
        return g.map { c in
            var c = c
            if c.id == a.de || c.id == a.a { c.fichas.removeAll { $0.id == a.ficha.id } }
            if c.id == a.a { c.fichas.insert(a.ficha, at: min(a.i, c.fichas.count)) }
            return c
        }
    }

    private func mover(_ v: DragGesture.Value, _ g: [Base.Grupo]) {
        if arrastre == nil {
            guard k.panelBase == nil, let c = g.first(where: { caja.columnas[$0.id]?.contains(v.startLocation) == true }),
                  let i = c.fichas.firstIndex(where: { caja.tarjetas[clave(c.id, $0.id)]?.contains(v.startLocation) == true }), let m = caja.tarjetas[clave(c.id, c.fichas[i].id)] else { return }
            NSApp.keyWindow?.makeFirstResponder(nil)
            withAnimation(.vivo) { arrastre = Arrastre(ficha: c.fichas[i], de: c.id, marco: m, a: c.id, i: i) }
        }
        guard var a = arrastre, !a.suelto else { return }
        arrastre?.corrido = v.translation
        let x = a.marco.midX + v.translation.width, y = a.marco.midY + v.translation.height
        // La columna que tiene debajo el centro de la tarjeta o, fuera de todas, la más cercana.
        guard let c = g.min(by: { lejos($0.id, x) < lejos($1.id, x) }) else { return }
        let demas = c.fichas.filter { $0.id != a.ficha.id }
        a.a = c.id
        a.i = b.orden == .mano ? sitio(y, c.id, demas) : ordenado(a, c, demas)
        if a.a != arrastre?.a || a.i != arrastre?.i { Toque.dia(); withAnimation(.vivo) { arrastre?.a = a.a; arrastre?.i = a.i } }
    }
    private func lejos(_ c: UUID, _ x: Double) -> Double { caja.columnas[c].map { x < $0.minX ? $0.minX - x : max(0, x - $0.maxX) } ?? .infinity }
    private func alto(_ c: UUID, _ f: UUID) -> Double { Double(caja.tarjetas[clave(c, f)]?.height ?? 80) }
    private func arriba(_ c: UUID) -> Double { (caja.columnas[c]?.minY ?? 0) + 10 + Self.cima - 2 }

    /// Entre qué dos cae. Se cuenta con las alturas, y no con dónde están: mientras se apartan, eso cambia.
    private func sitio(_ y: Double, _ c: UUID, _ demas: [Nota]) -> Int {
        var t = arriba(c)
        for (i, f) in demas.enumerated() { let h = alto(c, f.id); if y < t + h / 2 { return i }; t += h + Self.hueco }
        return demas.count
    }
    /// Si no se ordena a mano, cae donde le toca.
    private func ordenado(_ a: Arrastre, _ c: Base.Grupo, _ demas: [Nota]) -> Int {
        guard let p = b.columnas else { return 0 }
        var f = a.ficha
        f.datos[p.id] = b.pasar(f.datos[p.id], p, de: a.de == Base.no ? nil : a.de, a: c.id == Base.no ? nil : c.id)
        var libre = b
        libre.filtros = [:]
        return libre.ver(demas + [f]).firstIndex { $0.id == f.id } ?? demas.count
    }

    /// Vuela a su hueco y entonces se cambia: nada se mueve al hacerlo.
    private func soltar(_ p: Propiedad) {
        guard let a = arrastre, !a.suelto else { return }
        let demas = b.grupos(fichas).first { $0.id == a.a }?.fichas.filter { $0.id != a.ficha.id } ?? []
        let y = demas.prefix(a.i).reduce(arriba(a.a)) { $0 + alto(a.a, $1.id) + Self.hueco }, x = (caja.columnas[a.a]?.minX ?? 0) + 10
        withAnimation(.vivo) { arrastre?.corrido = CGSize(width: x - a.marco.minX, height: y - a.marco.minY); arrastre?.suelto = true } completion: {
            guard arrastre?.ficha.id == a.ficha.id else { return }
            var seco = Transaction()
            seco.disablesAnimations = true
            withTransaction(seco) {
                if b.orden == .mano {
                    k.cambiar(base: n.id, mirando: true, nil) { $0.colocar(a.ficha.id, antesDe: demas.indices.contains(a.i) ? demas[a.i].id : nil, detrasDe: demas.last?.id, todas: fichas) }
                }
                if a.a != a.de { k.cambiar(ficha: a.ficha.id, nil) { $0.datos[p.id] = b.pasar($0.datos[p.id], p, de: a.de == Base.no ? nil : a.de, a: a.a == Base.no ? nil : a.a) } }
                arrastre = nil
            }
        }
    }
}

/// Una ficha en el tablero: su título y lo más importante de sus datos.
private struct TarjetaFicha: View {
    let b: Base
    let f: Nota
    /// Ya lo dice la columna.
    let menos: UUID
    @State private var encima = false

    var body: some View {
        let ps = b.visibles.filter { $0.id != menos }, dia = b.calendario.flatMap { d in ps.contains(d) ? d : nil }
        let demas = ps.filter { $0.id != dia?.id && !$0.vacia(f.datos[$0.id]) }.prefix(3)
        VStack(alignment: .leading, spacing: 12) {
            Text(f.nombre).font(.system(size: 15, weight: .semibold)).lineLimit(3).foregroundStyle(f.titulo.isEmpty ? .secondary : .primary).frame(maxWidth: .infinity, alignment: .leading)
            if !demas.isEmpty || dia != nil {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { ForEach(demas) { dato($0) }; Spacer(minLength: 4); if let dia { fecha(dia) } }
                    VStack(alignment: .leading, spacing: 7) { Flujo(hueco: 9) { ForEach(demas) { dato($0) } }; if let dia { fecha(dia) } }
                }
                .font(.system(size: 12.5)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 15).padding(.vertical, 14)
        .background(Color.tarjeta, in: .rect(cornerRadius: 17))
        .overlay { RoundedRectangle(cornerRadius: 17).strokeBorder(.primary.opacity(0.055)) }
        .shadow(color: .black.opacity(encima ? 0.13 : 0.07), radius: encima ? 9 : 2, y: encima ? 6 : 1)
        .offset(y: encima ? -2 : 0)
        .onHover { encima = $0 }.animation(.vivo, value: encima)
    }

    private func dato(_ p: Propiedad) -> some View { DatoVista(p: p, d: f.datos[p.id], suelto: true) }
    private func fecha(_ p: Propiedad) -> some View {
        HStack(spacing: 6) { Image(systemName: "calendar").font(.system(size: 11.5, weight: .medium)); Text(f.datos[p.id]?.dia.map { Cuaderno.fecha($0) } ?? "Sin fecha") }.fixedSize()
    }
}

// MARK: Tabla

private struct TablaBase: View {
    let k: Cuaderno
    let n: Nota
    let b: Base
    let fichas: [Nota]
    let ancho: Double

    var body: some View {
        let ps = b.visibles, m = medidas(ps.count), total = m.nombre + m.otra * Double(ps.count) + 40
        ScrollView(total > ancho + 1 ? [.vertical, .horizontal] : .vertical) {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: .sectionHeaders) {
                Section {
                    ForEach(fichas) { f in FilaTabla(k: k, base: n.id, ps: ps, f: f, nombre: m.nombre, otra: m.otra).transition(.opacity) }
                    if fichas.isEmpty, !b.activos.isEmpty { Text("Ninguna ficha con esos filtros").font(.system(size: 15)).foregroundStyle(.secondary).padding(.vertical, 16).transition(.opacity) }
                    NuevaFicha { k.crearFicha(en: n.id, desde: $0) }.frame(width: m.nombre).padding(.leading, -10).padding(.top, 5)
                } header: { cabecera(ps, m) }
            }
            .frame(width: max(total, ancho), alignment: .leading).padding(.bottom, 90).padding(.horizontal, 10)
        }
        // Los fondos sobresalen un poco del texto: se les deja sitio para que no se corten.
        .scrollIndicators(.never).padding(.horizontal, -10)
    }

    private func medidas(_ c: Int) -> (nombre: Double, otra: Double) {
        let libre = ancho - 40, parte = libre / (1.9 + Double(c))
        let otra = max(128, parte)
        return (max(230, libre - otra * Double(c)), otra)
    }

    private func cabecera(_ ps: [Propiedad], _ m: (nombre: Double, otra: Double)) -> some View {
        HStack(spacing: 0) {
            Cabeza(icono: "textformat", texto: "Nombre", abierta: false, orden: b.orden == .nombre ? b.alReves : nil) { _ in k.cambiar(base: n.id, mirando: true, .suave) { $0.ordenar(.nombre) } }
                .help("Ordenar por el nombre").frame(width: m.nombre, alignment: .leading)
            ForEach(ps) { p in
                Cabeza(icono: p.tipo.icono, texto: p.nombre, abierta: k.panelBase?.que == .propiedad(p.id), orden: b.orden == .propiedad(p.id) ? b.alReves : nil) { k.abrirPanel(.propiedad(p.id), de: n.id, $0) }
                    .frame(width: m.otra, alignment: .leading).transition(.opacity)
            }
            Cabeza(icono: "plus", texto: "", abierta: k.panelBase?.que == .nueva, orden: nil) { k.abrirPanel(.nueva, de: n.id, $0) }.help("Añadir una propiedad").accessibilityLabel("Añadir una propiedad")
            Spacer(minLength: 0)
        }
        .frame(height: 38).background { Color.fondo.padding(.horizontal, -10) }
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.09)).frame(height: 1) }
    }

    private struct Cabeza: View {
        let icono: String
        let texto: String
        let abierta: Bool
        /// Si se ordena por ella, hacia dónde.
        let orden: Bool?
        let accion: (CGRect) -> Void
        @State private var encima = false
        var body: some View {
            Ancla(accion: accion) {
                HStack(spacing: 7) {
                    Image(systemName: icono).font(.system(size: 12, weight: .medium))
                    if !texto.isEmpty { Text(texto).font(.system(size: 13, weight: .semibold)).lineLimit(1) }
                    if let orden { Image(systemName: "arrow.up").font(.system(size: 9.5, weight: .bold)).rotationEffect(.degrees(orden ? 180 : 0)).transition(.ficha) }
                }
                .foregroundStyle(abierta || encima ? .primary : .secondary).padding(.horizontal, 9).frame(height: 28)
                .background(Color.marca.opacity(abierta ? 1 : encima ? 0.6 : 0), in: .rect(cornerRadius: 9))
            }
            .padding(.leading, -9).onHover { encima = $0 }.animation(.easeOut(duration: 0.13), value: encima)
        }
    }
}

private struct FilaTabla: View {
    let k: Cuaderno
    let base: UUID
    let ps: [Propiedad]
    let f: Nota
    let nombre: Double
    let otra: Double
    @State private var encima = false

    var body: some View {
        HStack(spacing: 0) {
            Text(f.nombre).font(.system(size: 15, weight: .medium)).lineLimit(1).foregroundStyle(f.titulo.isEmpty ? .secondary : .primary)
                .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading).padding(.trailing, 14).frame(width: nombre).abreFicha(k, f)
            ForEach(ps) { p in ValorVista(k: k, base: base, p: p, ficha: f.id, d: f.datos[p.id], enTabla: true).font(.system(size: 14)).padding(.trailing, 16).frame(width: otra) }
            Spacer(minLength: 0)
        }
        .hueco(k, f.id, dx: 0, dy: 14, letra: 15)
        .background { RoundedRectangle(cornerRadius: 10).fill(Color.marca.opacity(encima ? 0.4 : 0)).padding(.horizontal, -10) }
        .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.07)).frame(height: 1) }
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.13), value: encima)
    }
}

// MARK: Lista

private struct ListaBase: View {
    let k: Cuaderno
    let n: Nota
    let b: Base
    let fichas: [Nota]

    var body: some View {
        let senal = b.visibles.first { $0.pasos && $0.tipo == .seleccion }, dia = b.calendario.flatMap { $0.oculta ? nil : $0 }
        let otras = b.visibles.filter { $0.id != senal?.id && $0.id != dia?.id }.prefix(3)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(fichas) { f in Fila(k: k, f: f, senal: senal, dia: dia, otras: Array(otras)).transition(.opacity) }
                if fichas.isEmpty, !b.activos.isEmpty { Text("Ninguna ficha con esos filtros").font(.system(size: 15)).foregroundStyle(.secondary).padding(.vertical, 16).transition(.opacity) }
                NuevaFicha { k.crearFicha(en: n.id, desde: $0) }.frame(width: 220).padding(.leading, -10).padding(.top, 5)
            }
            .padding(.bottom, 90).padding(.horizontal, 10)
        }
        .scrollIndicators(.never).padding(.horizontal, -10)
    }

    private struct Fila: View {
        let k: Cuaderno
        let f: Nota
        let senal: Propiedad?
        let dia: Propiedad?
        let otras: [Propiedad]
        @State private var encima = false

        var body: some View {
            HStack(spacing: 13) {
                if let s = senal {
                    // Pulsar la señal pasa al paso siguiente.
                    Button { siguiente(s) } label: { Group { if let o = s.elegidas(f.datos[s.id]).first { Paso(avance: s.avance(o)) } else { Circle().strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.4, dash: [2.5, 2.5])).frame(width: 14, height: 14) } }.frame(width: 24, height: 34).contentShape(.rect) }
                        .buttonStyle(Hundido()).padding(.horizontal, -5).help(s.elegidas(f.datos[s.id]).first?.nombre ?? "Sin \(s.nombre.lowercased())")
                }
                HStack(spacing: 13) {
                    Text(f.nombre).font(.system(size: 15, weight: .medium)).lineLimit(1).foregroundStyle(f.titulo.isEmpty ? .secondary : .primary)
                    Spacer(minLength: 12)
                    HStack(spacing: 14) { ForEach(otras) { p in if !p.vacia(f.datos[p.id]) { DatoVista(p: p, d: f.datos[p.id], suelto: p.tipo != .etiquetas && p.tipo != .seleccion && p.tipo != .texto) } } }.font(.system(size: 13)).foregroundStyle(.secondary)
                    if let dia { Text(f.datos[dia.id]?.dia.map { Cuaderno.fecha($0) } ?? "Sin fecha").font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1).frame(minWidth: 78, alignment: .trailing) }
                }
                .frame(minHeight: 46).abreFicha(k, f)
            }
            .hueco(k, f.id, dx: senal == nil ? 0 : 27, dy: 14, letra: 15)
            .background { RoundedRectangle(cornerRadius: 10).fill(Color.marca.opacity(encima ? 0.4 : 0)).padding(.horizontal, -10) }
            .overlay(alignment: .bottom) { Rectangle().fill(.primary.opacity(0.07)).frame(height: 1) }
            .onHover { encima = $0 }.animation(.easeOut(duration: 0.13), value: encima)
        }

        private func siguiente(_ s: Propiedad) {
            guard !s.opciones.isEmpty else { return }
            let i = s.elegidas(f.datos[s.id]).first.flatMap { s.opciones.firstIndex(of: $0) } ?? -1
            k.poner(f.id, s.id) { $0.opciones = [s.opciones[(i + 1) % s.opciones.count].id] }
        }
    }
}

// MARK: Calendario

/// Un mes con las fichas en su día. Se arrastran de un día a otro, y de las que no tienen fecha a cualquiera.
private struct CalendarioBase: View {
    let k: Cuaderno
    let n: Nota
    let b: Base
    let fichas: [Nota]
    let alto: Double
    @State private var salto = 0
    @State private var sentido = 1
    @State private var arrastre: Arrastre?
    @State private var caja = Caja()

    private struct Arrastre: Equatable { var ficha: Nota; var marco: CGRect; var corrido = CGSize.zero; var sobre: Int?; var suelto = false }
    private final class Caja { var fichas: [UUID: CGRect] = [:]; var dias: [Int: CGRect] = [:]; var origen = CGPoint.zero }
    /// La bandeja de las que no tienen fecha.
    private static let sin = Int.min

    var body: some View {
        if let p = b.calendario {
            let alm = Almanaque(), hoy = alm.numero(.now), mes = alm.mes(de: alm.sumar(meses: salto, a: alm.mes(de: hoy).primero))
            let de = Dictionary(grouping: fichas) { $0.datos[p.id]?.dia ?? Self.sin }, sueltas = de[Self.sin] ?? []
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Rueda(alm.fecha(mes.primero).formatted(.dateTime.month(.wide).year()).primeraMayuscula, sentido: sentido).font(.system(size: 18, weight: .bold)).tracking(-0.2).accessibilityAddTraits(.isHeader)
                        Spacer()
                        if salto != 0 { Button("Hoy") { ir(-salto) }.buttonStyle(.plain).font(.system(size: 13, weight: .semibold)).padding(.horizontal, 12).frame(height: 30).background(Color.marca, in: .capsule).transition(.ficha) }
                        flecha("chevron.left", "Mes anterior", -1); flecha("chevron.right", "Mes siguiente", 1)
                    }
                    HStack(spacing: 0) { ForEach(0..<7, id: \.self) { i in Text(alm.fecha(mes.inicio + i).formatted(.dateTime.weekday(.abbreviated))).font(.system(size: 12.5)).foregroundStyle(.secondary).padding(.leading, 10).frame(maxWidth: .infinity, alignment: .leading) } }.accessibilityHidden(true)
                    ZStack(alignment: .top) {
                        rejilla(mes, hoy, de, alm).id(mes.primero)
                            .transition(.asymmetric(insertion: .offset(x: 46 * Double(sentido)).combined(with: .opacity), removal: .offset(x: -46 * Double(sentido)).combined(with: .opacity)))
                    }
                    .clipShape(.rect(cornerRadius: 18)).overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.09)) }
                    if !sueltas.isEmpty || arrastre != nil { bandeja(sueltas).transition(.opacity) }
                }
                .padding(.bottom, 90).padding(.horizontal, 10)
            }
            .scrollIndicators(.never).padding(.horizontal, -10)
            .simultaneousGesture(DragGesture(minimumDistance: 6, coordinateSpace: .global).onChanged(mover).onEnded { _ in soltar(p) })
            .overlay(alignment: .topLeading) {
                if let a = arrastre {
                    Chapa(b: b, f: a.ficha).frame(width: a.marco.width)
                        .scaleEffect(a.suelto ? 0.9 : 1.05).shadow(color: .black.opacity(a.suelto ? 0 : 0.2), radius: 12, y: 8).opacity(a.suelto ? 0 : 1)
                        .offset(x: a.marco.minX - caja.origen.x + a.corrido.width, y: a.marco.minY - caja.origen.y + a.corrido.height)
                        .allowsHitTesting(false).transition(.identity)
                }
            }
            .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { caja.origen = $0 }
        } else {
            Falta(texto: "El calendario coloca las fichas según una propiedad de tipo Fecha. Aún no hay ninguna.", boton: "Añadir Fecha") { k.cambiar(base: n.id, .suave) { $0.anadir(.fecha) } }
        }
    }

    private func rejilla(_ mes: Mes, _ hoy: Int, _ de: [Int: [Nota]], _ alm: Almanaque) -> some View {
        let h = max(84, (alto - 120) / Double(mes.filas))
        return VStack(spacing: 0) {
            ForEach(0..<mes.filas, id: \.self) { s in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { c in
                        let d = mes.inicio + s * 7 + c
                        DiaCelda(k: k, b: b, base: n.id, d: d, numero: alm.calendario.component(.day, from: alm.fecha(d)), dentro: mes.dias.contains(d), hoy: d == hoy, fichas: de[d] ?? [], sobre: arrastre?.sobre == d, tomada: arrastre?.ficha.id,
                                 mide: { caja.dias[d] = $0 }, mideFicha: { caja.fichas[$0] = $1 })
                            .overlay(alignment: .trailing) { if c < 6 { Rectangle().fill(.primary.opacity(0.07)).frame(width: 1) } }
                    }
                }
                .frame(minHeight: h).fixedSize(horizontal: false, vertical: true)
                .overlay(alignment: .bottom) { if s < mes.filas - 1 { Rectangle().fill(.primary.opacity(0.07)).frame(height: 1) } }
            }
        }
        .onDisappear { caja.dias = caja.dias.filter { !(mes.inicio..<(mes.inicio + mes.filas * 7)).contains($0.key) } }
    }

    private func bandeja(_ f: [Nota]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("Sin fecha").font(.system(size: 13)).foregroundStyle(.secondary)
            Flujo(hueco: 7) {
                ForEach(f) { x in
                    Chapa(b: b, f: x).fixedSize().opacity(arrastre?.ficha.id == x.id ? 0.25 : 1)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.fichas[x.id] = $0 }
                        .hueco(k, x.id, dx: 22, dy: 5, letra: 12.5).abreFicha(k, x).transition(.ficha)
                }
            }
        }
        .padding(10).frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
        .background(Color.marca.opacity(arrastre?.sobre == Self.sin ? 0.9 : 0), in: .rect(cornerRadius: 14)).padding(.horizontal, -10)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.dias[Self.sin] = $0 }
    }

    private func flecha(_ icono: String, _ nombre: String, _ n: Int) -> some View {
        Button { ir(n) } label: { Image(systemName: icono).font(.system(size: 12.5, weight: .semibold)).frame(width: 30, height: 30).background(Color.marca, in: .circle).contentShape(.circle) }.buttonStyle(Hundido()).help(nombre).accessibilityLabel(nombre)
    }
    /// Primero se sabe hacia dónde se va, para que el mes que se marcha salga por su lado.
    private func ir(_ n: Int) {
        sentido = n.signum()
        trasPintar { withAnimation(.suave) { salto += n } }
    }

    private func mover(_ v: DragGesture.Value) {
        if arrastre == nil {
            guard k.panelBase == nil, let f = fichas.first(where: { caja.fichas[$0.id]?.contains(v.startLocation) == true }), let m = caja.fichas[f.id] else { return }
            withAnimation(.vivo) { arrastre = Arrastre(ficha: f, marco: m) }
        }
        guard arrastre?.suelto == false else { return }
        arrastre?.corrido = v.translation
        let s = caja.dias.first { $0.value.contains(v.location) }?.key
        if s != arrastre?.sobre { Toque.dia(); withAnimation(.easeOut(duration: 0.14)) { arrastre?.sobre = s } }
    }
    private func soltar(_ p: Propiedad) {
        guard let a = arrastre, !a.suelto else { return }
        let dia = a.sobre == Self.sin ? nil : a.sobre, cambia = a.sobre != nil && dia != a.ficha.datos[p.id]?.dia
        guard cambia, let s = a.sobre, let m = caja.dias[s] else {
            // Vuelve a su sitio.
            return withAnimation(.vivo) { arrastre?.corrido = .zero; arrastre?.sobre = nil } completion: { if arrastre?.ficha.id == a.ficha.id { arrastre = nil } }
        }
        withAnimation(.vivo) { arrastre?.corrido = CGSize(width: m.midX - a.marco.midX, height: m.midY - a.marco.midY); arrastre?.suelto = true; arrastre?.sobre = nil } completion: { if arrastre?.ficha.id == a.ficha.id { arrastre = nil } }
        k.cambiar(ficha: a.ficha.id, .vivo) { var d = $0.datos[p.id] ?? Dato(); d.dia = dia; $0.datos[p.id] = d }
    }
}

private struct DiaCelda: View {
    let k: Cuaderno
    let b: Base
    let base: UUID
    let d: Int
    let numero: Int
    let dentro: Bool
    let hoy: Bool
    let fichas: [Nota]
    let sobre: Bool
    let tomada: UUID?
    let mide: (CGRect) -> Void
    let mideFicha: (UUID, CGRect) -> Void
    @State private var encima = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 0) {
                Text("\(numero)").font(.system(size: 12.5, weight: hoy ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(hoy ? AnyShapeStyle(Color.ahoraTexto) : dentro ? AnyShapeStyle(.primary) : AnyShapeStyle(.tertiary))
                    .frame(minWidth: 23, minHeight: 23).background { if hoy { Circle().fill(Color.ahora) } }
                Spacer(minLength: 0)
                Ancla { k.crearFicha(en: base, dia: d, desde: $0) } contenido: { Image(systemName: "plus").font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary).frame(width: 23, height: 23).background(Color.marca, in: .circle) }
                    .help("Ficha nueva").accessibilityLabel("Ficha nueva").opacity(encima && tomada == nil ? 1 : 0)
            }
            ForEach(fichas) { f in
                Chapa(b: b, f: f).frame(maxWidth: .infinity, alignment: .leading).opacity(tomada == f.id ? 0.25 : 1)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { mideFicha(f.id, $0) }
                    .hueco(k, f.id, dx: 22, dy: 5, letra: 12.5).abreFicha(k, f).transition(.ficha)
            }
            Spacer(minLength: 0)
        }
        .padding(6).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.marca.opacity(sobre ? 0.9 : 0)).contentShape(.rect)
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.13), value: encima)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { mide($0) }
    }
}

/// Una ficha en el calendario.
private struct Chapa: View {
    let b: Base
    let f: Nota
    var body: some View {
        // El color de su etiqueta dice más que su estado.
        let c = b.propiedades.first { $0.tipo.conOpciones && !$0.pasos && !$0.elegidas(f.datos[$0.id]).isEmpty } ?? b.agrupables.first { !$0.elegidas(f.datos[$0.id]).isEmpty }
        HStack(spacing: 6) {
            if let c, let o = c.elegidas(f.datos[c.id]).first { if c.pasos { Paso(avance: c.avance(o)).scaleEffect(0.78).frame(width: 11) } else { SenalOpcion(p: c, o: o) } }
            Text(f.nombre).font(.system(size: 12.5, weight: .semibold)).lineLimit(1).foregroundStyle(f.titulo.isEmpty ? .secondary : .primary)
        }
        .padding(.horizontal, 8).frame(minHeight: 25)
        .background(Color.tarjeta, in: .rect(cornerRadius: 9)).overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.07)) }.shadow(color: .black.opacity(0.07), radius: 1.5, y: 1)
    }
}
