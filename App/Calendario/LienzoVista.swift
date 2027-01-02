import Nucleo
import SwiftUI

private struct Arrastre {
    var id: String
    var alarga = false
    var traslado: CGSize
    var propuesta: Elemento
    var destino: CGRect?
}

private enum Cogido { case nada, mover(Pieza), alargar(Pieza), barra(Barra), fijo }

/// Día, Semana y Mes son la misma vista: los mismos días y eventos cambian de sitio y de forma.
struct LienzoVista: View, Equatable {
    let agenda: Agenda
    let m: Medidas
    @State private var arrastre: Arrastre?
    /// Lo que se ha cogido al empezar a arrastrar. `nada` es un hueco: se pinta un evento.
    @State private var cogido: Cogido?
    @State private var enBorde = false
    @State private var bajo = Bajo()
    @Environment(Modelo.self) private var modelo
    @State private var vertical = ScrollPosition()
    @Environment(\.accessibilityReduceMotion) private var quieto
    /// Los de todo el día no pueden comerse el calendario: a partir de aquí, se desplazan.
    private static let filasVisibles = 3

    init(agenda: Agenda, medidas: Medidas) {
        self.agenda = agenda; m = medidas
        _vertical = State(initialValue: ScrollPosition(y: agenda.altura))
    }

    nonisolated static func == (a: Self, b: Self) -> Bool { a.agenda === b.agenda && a.m == b.m }

    /// El mes al que se va: los días de los vecinos se atenúan ya por el camino.
    private var mesVisto: ClosedRange<Int> { agenda.camara.mes.dias }

    /// Cada día de la semana sale un instante después que el anterior.
    private func paso(_ dia: Int) -> Animation {
        quieto ? .easeOut(duration: 0.14) : .amplio.delay(Double(Almanaque.diaDeSemana(dia)) * 0.011)
    }

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: m.cabecera)
            franjas
            Rectangle().fill(.quaternary).frame(height: 1)
            ScrollView {
                ZStack(alignment: .topLeading) {
                    horas
                    lineasDeMes
                    // Los gestos se atienden aquí, y no en cada evento: se sabe dónde está cada uno.
                    Color.clear.contentShape(.rect)
                        .gesture(arrastrar)
                        .onTapGesture(coordinateSpace: .named("horas")) { p in tocar(p) }
                        .onContinuousHover(coordinateSpace: .named("horas")) { f in
                            let si = if !m.enMes, case .active(let p) = f, case .alargar = coger(p) { true } else { false }
                            if si != enBorde { enBorde = si }
                            if case .active(let p) = f { bajo.e = p.x > m.margen ? tocado(p)?.0 : nil }
                        }
                        .contextMenu { MenuBajo(modelo: modelo, bajo: bajo) }
                        .pointerStyle(enBorde ? .frameResize(position: .bottom) : nil)
                    lienzo.modifier(Hoja(agenda: agenda, m: m)).clipShape(Recorte(izquierda: m.margen))
                }
                .frame(height: 24 * Medidas.hora, alignment: .topLeading)
                .coordinateSpace(.named("horas"))
                .padding(.vertical, Medidas.colchon)
            }
            .scrollIndicators(.never)
            .scrollPosition($vertical)
            .onChange(of: agenda.subirA.veces) { withAnimation(.amplio) { vertical.scrollTo(y: agenda.subirA.y) } }
            .scrollDisabled(m.enMes || agenda.ficha != nil)
            .onScrollGeometryChange(for: Double.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in agenda.anotar(altura: y) }
        }
        .overlay(alignment: .topLeading) { dias }
        .clipped()
    }

    // MARK: Días

    private var dias: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<7, id: \.self) { i in
                Text(Self.nombre(m.mes.inicio + i)).font(.system(size: 13)).foregroundStyle(.secondary)
                    .offset(x: Double(i) * m.tamano.width / 7 + 9, y: 3)
                    .opacity(m.enMes ? 1 : 0)
            }
            .accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(Array(agenda.rejilla.dias), id: \.self) { d in
                    DiaVista(dia: d, enMes: m.enMes, fuera: m.enMes && !mesVisto.contains(d)) { agenda.abrir(d, en: .dia) }.equatable()
                        .offset(x: m.x(d) + (m.enMes ? 4 : 2), y: m.enMes ? m.cabecera + 1 + m.ySemana(d) + 3 : 4)
                        .allowsHitTesting(m.visible(d)).accessibilityHidden(!m.visible(d))
                        .animation(paso(d), value: m.camara.modo)
                }
            }
            .modifier(Hoja(agenda: agenda, m: m))
            .clipShape(Recorte(izquierda: m.margen, arriba: m.enMes ? m.cabecera : 0))
        }
    }

    static func nombre(_ dia: Int) -> String { nombres[Almanaque.diaDeSemana(dia)] }
    private static let nombres = (0..<7).map { Almanaque.actual.fecha($0).formatted(.dateTime.weekday(.abbreviated)).lowercased() }

    // MARK: Todo el día

    private var franjas: some View {
        let enVista = agenda.camara.visibles
        let filas = m.enMes ? 0 : (agenda.rejilla.franjas.filter { $0.desde <= enVista.upperBound && $0.hasta >= enVista.lowerBound }.map(\.fila).max() ?? -1) + 1
        return ScrollView {
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(m.enMes ? [] : agenda.rejilla.franjas) { f in
                    let ancho = Double(f.hasta - f.desde + 1) * m.columna - 5, a = arrastre?.id == f.id ? arrastre : nil
                    FranjaVista(texto: titulo(f.elemento), color: Color(f.elemento.coleccion.tinte), elegida: agenda.seleccion?.elemento.id == f.elemento.id, alto: 21)
                        // El nombre se queda a la vista aunque el evento empiece antes.
                        .modifier(Pegado(desliz: agenda.desliz, tapado: m.margen - m.x(f.desde), tope: ancho - 14))
                        .anclaDeFicha(agenda, id: f.id)
                        .frame(width: max(10, ancho), height: 21)
                        .nace(f.elemento.id, radio: 7)
                        .tocable(agenda, f.elemento, id: f.id)
                        .gesture(arrastrarFranja(f.elemento, id: f.id), isEnabled: f.elemento.modificable && m.camara.modo != .dia)
                        .offset(x: m.x(f.desde) + (a?.traslado.width ?? 0), y: Double(f.fila) * 24)
                        .zIndex(a == nil ? 0 : 1)
                        .transition(.opacity)
                }
            }
            .frame(height: Double(filas) * 24, alignment: .topLeading)
            .modifier(Hoja(agenda: agenda, m: m))
            .clipShape(Recorte(izquierda: m.margen))
        }
        .scrollDisabled(filas <= Self.filasVisibles)
        .scrollIndicators(filas > Self.filasVisibles ? .automatic : .never)
        .frame(height: Double(min(filas, Self.filasVisibles)) * 24)
        .padding(.bottom, filas == 0 ? 0 : 4)
        .overlay(alignment: .bottomLeading) {
            if filas > Self.filasVisibles {
                Text("+\(filas - Self.filasVisibles)").font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(.secondary)
                    .frame(width: 44, height: 24, alignment: .trailing).padding(.bottom, 4)
                    .help("Hay más eventos de todo el día: desplázate para verlos")
                    .accessibilityLabel("\(filas - Self.filasVisibles) filas más de eventos de todo el día")
            }
        }
    }

    // MARK: Fondo

    /// Al pasar al mes, las horas se pliegan hasta caber en su semana.
    private var horas: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { h in
                HStack(spacing: 8) {
                    Text("\(h):00").font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                    Rectangle().fill(.quaternary).frame(height: 1)
                }
                .frame(height: 0).frame(height: Medidas.hora, alignment: .top)
            }
        }
        .scaleEffect(x: 1, y: m.enMes ? m.fila / (24 * Medidas.hora) : 1, anchor: .top)
        .offset(y: m.enMes ? m.yCasilla(m.camara.elegido) : 0)
        .opacity(m.enMes ? 0 : 1)
        .accessibilityHidden(true)
    }

    private var lineasDeMes: some View {
        ForEach(1..<6, id: \.self) { i in
            Rectangle().fill(.quaternary).frame(height: 1)
                .offset(y: m.yCasilla(m.mes.inicio) + Double(i) * m.fila)
                .opacity(m.enMes && i < m.mes.filas ? 1 : 0)
        }
        .accessibilityHidden(true)
    }

    // MARK: Eventos

    private var lienzo: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(agenda.rejilla.dias), id: \.self) { d in
                Rectangle().fill(.quaternary.opacity(0.6)).frame(width: 1).offset(x: m.x(d) - 3).opacity(m.enMes || m.camara.modo == .dia ? 0 : 1)
            }
            .accessibilityHidden(true)
            Color.clear.allowsHitTesting(false)
            if let d = arrastre?.destino, let e = arrastre?.propuesta { hueco(d, Color(e.coleccion.tinte)) }
            ForEach(agenda.rejilla.piezas) { pieza($0) }
            if m.enMes {
                ForEach(agenda.rejilla.barras) { barra($0).transition(.opacity) }
                ForEach(Array(agenda.rejilla.dias), id: \.self) { mas($0).transition(.opacity) }
            }
            ahora
        }
    }

    /// Dónde caerá al soltar.
    private func hueco(_ r: CGRect, _ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 9).fill(color.opacity(0.10))
            .strokeBorder(color.opacity(0.5), style: .init(lineWidth: 1.5, dash: [4, 4]))
            .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
            .animation(.vivo, value: r)
            .transition(.opacity)
            .allowsHitTesting(false)
    }

    private func cabe(_ p: Pieza) -> Bool {
        !m.enMes || (p.segmento == 0 && agenda.rejilla.cabe(agenda.rejilla.huecos[p.id] ?? 0, en: p.dia...p.dia, maximo: m.lineas))
    }
    private func marco(_ p: Pieza) -> CGRect { m.marco(p, linea: agenda.rejilla.huecos[p.id] ?? 0) }

    private func pieza(_ p: Pieza) -> some View {
        let a = arrastre?.id == p.id ? arrastre : nil, r = marco(p), cabe = cabe(p)
        let alto = max(18, r.height + (a?.alarga == true ? a!.traslado.height : 0)), mueve = a != nil && a?.alarga == false
        return PiezaVista(pieza: p, titulo: titulo(p.elemento), alto: alto, horas: a?.propuesta ?? p.elemento, amplia: m.camara.modo == .dia,
                          elevada: a != nil, elegida: agenda.seleccion?.elemento.id == p.elemento.id, enMes: m.enMes, tenue: m.enMes && !mesVisto.contains(p.dia))
            .anclaDeFicha(agenda, id: p.id)
            .frame(width: r.width, height: alto)
            .nace(cabe ? p.elemento.id : "", radio: 9)
            .scaleEffect(mueve ? 1.03 : 1)
            .offset(x: r.minX + (mueve ? a!.traslado.width : 0), y: r.minY + (mueve ? a!.traslado.height : 0))
            .opacity(cabe ? 1 : 0)
            .animation(paso(p.dia), value: m.camara.modo)
            .allowsHitTesting(false)
            .accesible(agenda, p.elemento, id: p.id, visible: cabe && m.visible(p.dia))
            .zIndex(a == nil ? 0 : 1)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    private func cabe(_ b: Barra) -> Bool { agenda.rejilla.cabe(b.hueco, en: b.desde...b.hasta, maximo: m.lineas) }

    private func barra(_ b: Barra) -> some View {
        let r = m.marco(dias: b.desde...b.hasta, linea: b.hueco), a = arrastre?.id == b.id ? arrastre : nil, cabe = cabe(b)
        return FranjaVista(texto: titulo(b.elemento), color: Color(b.elemento.coleccion.tinte), elegida: agenda.seleccion?.elemento.id == b.elemento.id, alto: r.height)
            .anclaDeFicha(agenda, id: b.id)
            .frame(width: r.width, height: r.height)
            .nace(cabe ? b.elemento.id : "", radio: 7)
            .offset(x: r.minX + (a?.traslado.width ?? 0), y: r.minY + (a?.traslado.height ?? 0))
            .opacity(cabe ? mesVisto.overlaps(b.desde...b.hasta) ? 1 : 0.5 : 0)
            .allowsHitTesting(false)
            .accesible(agenda, b.elemento, id: b.id, visible: cabe)
            .zIndex(a == nil ? 0 : 1)
    }

    @ViewBuilder private func mas(_ d: Int) -> some View {
        let n = agenda.rejilla.escondidos(d, maximo: m.lineas)
        if n > 0 {
            let r = m.marco(dias: d...d, linea: m.lineas - 1)
            Button { agenda.abrir(d, en: .dia) } label: {
                Text("\(n) más").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
            }
            .buttonStyle(.plain).frame(width: r.width - 14, height: r.height).offset(x: r.minX + 14, y: r.minY)
        }
    }

    private var ahora: some View {
        TimelineView(.everyMinute) { reloj in
            let c = Calendar.current.dateComponents([.hour, .minute], from: reloj.date), d = Almanaque.actual.numero(reloj.date)
            HStack(spacing: 0) {
                Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                Rectangle().fill(Color.accentColor).frame(height: 1.5)
            }
            .frame(width: m.columna)
            .offset(x: m.x(d) - 4, y: m.enMes ? m.yCasilla(d) : m.y(c.hour! * 60 + c.minute!) - 4)
            .opacity(m.enMes || !agenda.rejilla.dias.contains(d) ? 0 : 1)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func titulo(_ e: Elemento) -> String {
        let t = agenda.edicion?.id == e.id ? agenda.edicion!.titulo : e.titulo
        return t.isEmpty ? "Nuevo evento" : t
    }

    // MARK: Gestos

    /// Mientras la hoja se corre, lo que se ve bajo el puntero está en otro sitio.
    private func punto(_ p: CGPoint) -> CGPoint {
        p.x > m.margen ? CGPoint(x: p.x + agenda.corrido.width * m.columna, y: p.y + agenda.corrido.height * m.fila) : p
    }

    private func dia(_ p: CGPoint) -> Int { m.dia(p) + Int(agenda.corrido.width) + Int(agenda.corrido.height) * 7 }
    private func aLaVista(_ dia: Int) -> Bool { agenda.camara.visibles.contains(dia) }

    /// Qué hay debajo del puntero. El último pintado queda encima.
    private func coger(_ p: CGPoint) -> Cogido {
        guard p.x > m.margen else { return .fijo }
        let q = punto(p)
        if let x = agenda.rejilla.piezas.last(where: { aLaVista($0.dia) && marco($0).contains(q) && cabe($0) }) {
            guard x.elemento.modificable else { return .fijo }
            let r = marco(x)
            if !m.enMes, x.esFin, r.height > 26, q.y > r.maxY - 8 { return .alargar(x) }
            return x.esInicio ? .mover(x) : .fijo
        }
        if m.enMes, let b = agenda.rejilla.barras.last(where: { m.marco(dias: $0.desde...$0.hasta, linea: $0.hueco).contains(q) && cabe($0) }) {
            return b.elemento.modificable ? .barra(b) : .fijo
        }
        return .nada
    }

    private func tocado(_ p: CGPoint) -> (Elemento, String)? {
        let q = punto(p)
        return agenda.rejilla.piezas.last { aLaVista($0.dia) && marco($0).contains(q) && cabe($0) }.map { ($0.elemento, $0.id) }
            ?? (m.enMes ? agenda.rejilla.barras.last { m.marco(dias: $0.desde...$0.hasta, linea: $0.hueco).contains(q) && cabe($0) }.map { ($0.elemento, $0.id) } : nil)
    }

    private func tocar(_ p: CGPoint) {
        guard p.x > m.margen else { return agenda.soltar() }
        let doble = NSEvent.esDobleClic
        if let (e, id) = tocado(p) { return doble ? agenda.abrirFicha(e, en: id) : agenda.seleccionar(e, en: id) }
        agenda.soltar()
        guard doble else { return }
        let dia = dia(p)
        if m.enMes { return withAnimation(.vivo) { agenda.crear(en: dia) } }
        let a = (m.minuto(p.y) / 30).rounded(.down) * 30
        withAnimation(.vivo) { agenda.pintarBorrador(agenda.rejilla.hueco(dia: dia, de: a, a: a + 60)) }
        agenda.terminarBorrador()
    }

    private func diasRecorridos(_ v: DragGesture.Value) -> Int {
        if m.camara.modo == .dia { return 0 }
        return m.enMes ? dia(v.location) - dia(v.startLocation) : Int((v.translation.width / m.columna).rounded())
    }

    private var arrastrar: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("horas"))
            .onChanged { v in
                if cogido == nil {
                    cogido = coger(v.startLocation)
                    agenda.cerrarFicha()
                }
                switch cogido {
                case .mover(let p): llevar(p, v, alarga: false)
                case .alargar(let p): llevar(p, v, alarga: true)
                case .barra(let b): trasladar(b.elemento, id: b.id, v)
                case .nada where !m.enMes:
                    withAnimation(.vivo) {
                        agenda.pintarBorrador(agenda.rejilla.hueco(dia: dia(v.startLocation), de: m.minuto(v.startLocation.y), a: m.minuto(v.location.y)))
                    }
                default: break
                }
            }
            .onEnded { _ in
                switch cogido {
                case .mover(let p), .alargar(let p): terminar(p.elemento)
                case .barra(let b): terminar(b.elemento)
                case .nada where !m.enMes: agenda.terminarBorrador()
                default: break
                }
                cogido = nil
            }
    }

    private func llevar(_ p: Pieza, _ v: DragGesture.Value, alarga: Bool) {
        let r = agenda.rejilla, minutos = m.enMes ? 0 : m.minuto(v.translation.height)
        let nuevo = alarga ? r.alargar(p, minutos: minutos) : r.mover(p, dias: diasRecorridos(v), minutos: minutos)
        let caida = Rejilla(dias: r.dias, elementos: [nuevo]).piezas.first { alarga ? $0.segmento == p.segmento : $0.segmento == 0 }
        withAnimation(arrastre == nil ? .vivo : nil) {
            arrastre = Arrastre(id: p.id, alarga: alarga, traslado: v.translation, propuesta: nuevo, destino: caida.map { m.enMes ? casilla($0.dia) : m.marco($0, linea: 0) })
        }
    }

    /// Los de día completo cambian de día, no de hora.
    private func trasladar(_ e: Elemento, id: String, _ v: DragGesture.Value) {
        let n = diasRecorridos(v)
        withAnimation(arrastre == nil ? .vivo : nil) {
            arrastre = Arrastre(id: id, traslado: v.translation, propuesta: n == 0 ? e : agenda.rejilla.mover(e, dias: n), destino: m.enMes ? casilla(dia(v.location)) : nil)
        }
    }

    private func arrastrarFranja(_ e: Elemento, id: String) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .global).onChanged { trasladar(e, id: id, $0) }.onEnded { _ in terminar(e) }
    }

    private func terminar(_ e: Elemento) {
        guard let a = arrastre else { return }
        withAnimation(.suave) { arrastre = nil }
        agenda.cambiar(e, a: a.propuesta)
    }

    private func casilla(_ d: Int) -> CGRect {
        CGRect(x: m.x(d) + 2, y: m.yCasilla(d) + 3, width: m.columna - 4, height: m.fila - 5)
    }
}

/// «lun 28» en la semana; solo el número en el mes.
private struct DiaVista: View, Equatable {
    let dia: Int
    let enMes: Bool
    let fuera: Bool
    let abrir: () -> Void

    nonisolated static func == (a: Self, b: Self) -> Bool { a.dia == b.dia && a.enMes == b.enMes && a.fuera == b.fuera }

    var body: some View {
        let fecha = Almanaque.actual.fecha(dia), hoy = dia == Almanaque.hoy
        ZStack(alignment: .leading) {
            Text(LienzoVista.nombre(dia)).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize().opacity(enMes ? 0 : 1)
            Text(fecha, format: .dateTime.day()).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                .frame(width: 28, height: 28)
                .foregroundStyle(hoy ? .white : .primary)
                .background(hoy ? Color.accentColor : .clear, in: .circle)
                .opacity(fuera ? 0.35 : 1)
                .offset(x: enMes ? 0 : 30)
        }
        .frame(width: enMes ? 28 : 60, height: 28, alignment: .leading)
        .contentShape(.rect)
        .onTapGesture(perform: abrir)
        .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton).accessibilityAction(.default, abrir)
        .accessibilityLabel(Text(fecha, format: .dateTime.weekday(.wide).day().month(.wide)))
    }
}

/// Mantiene el nombre a la vista mientras el principio del evento queda tapado por la izquierda.
private struct Pegado: ViewModifier {
    let desliz: Desliz
    let tapado: Double
    /// Con más que esto no cabría en su evento, y asomaría por el otro lado.
    let tope: Double
    func body(content: Content) -> some View { content.environment(\.sangria, max(0, min(tapado - desliz.x, tope))) }
}

private extension EnvironmentValues { @Entry var sangria = 0.0 }

struct FranjaVista: View {
    let texto: String
    let color: Color
    let elegida: Bool
    let alto: Double
    @Environment(\.sangria) private var sangria

    var body: some View {
        Text(texto).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            .padding(.leading, 8 + sangria).padding(.trailing, 6).frame(maxWidth: .infinity, alignment: .leading).frame(height: alto)
            .background(color.opacity(elegida ? 0.4 : 0.2), in: .rect(cornerRadius: 7))
            .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(color, lineWidth: 1.5).opacity(elegida ? 1 : 0) }
            .contentShape(.rect)
    }
}

struct PiezaVista: View {
    let pieza: Pieza
    let titulo: String
    let alto: Double
    let horas: Elemento
    let amplia: Bool
    let elevada: Bool
    let elegida: Bool
    let enMes: Bool
    let tenue: Bool
    @Environment(\.colorScheme) private var tema

    var body: some View {
        let color = Color(pieza.elemento.coleccion.tinte), radio = enMes ? 6.0 : 9.0
        let fuerza = enMes ? (elevada ? 0.26 : elegida ? 0.3 : 0) : (elevada ? 0.26 : elegida ? 0.34 : 0.14) + (tema == .dark ? 0.12 : 0)
        // En una hora justa caben tres líneas si se aprietan un poco.
        let justa = alto < 60
        HStack(alignment: enMes ? .center : .top, spacing: 6) {
            // La barra de color se encoge hasta ser un punto.
            Capsule().fill(color).frame(width: enMes ? 7 : 3).frame(maxHeight: enMes ? 7 : .infinity)
            VStack(alignment: .leading, spacing: justa ? 0 : 1) {
                Text(titulo).font(.system(size: enMes ? 12 : 13, weight: enMes ? .medium : .semibold)).lineLimit(!enMes && alto > 44 && (amplia || pieza.columnas == 1) ? 2 : 1)
                // Primero el título; las horas y el lugar, si queda sitio debajo.
                if !enMes, elevada || alto > 38 && (amplia || pieza.columnas == 1) {
                    SiCabe { Text(rango).monospacedDigit() }.font(.system(size: justa ? 11 : 12)).layoutPriority(-1)
                    if let lugar = pieza.elemento.sitio?.nombre { SiCabe { Text(lugar) }.font(.system(size: justa ? 11 : 12)).layoutPriority(-2) }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 4).padding(.trailing, 3).padding(.vertical, enMes || alto < 24 ? 1 : justa ? 3 : 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: enMes ? .leading : .topLeading)
        .background {
            RoundedRectangle(cornerRadius: radio).fill(Color.fondo.mix(with: color, by: fuerza)).opacity(fuerza > 0 ? 1 : 0)
                .shadow(color: .black.opacity(elevada ? 0.24 : 0), radius: elevada ? 14 : 0, y: elevada ? 10 : 0)
        }
        .overlay { if elegida { RoundedRectangle(cornerRadius: radio).strokeBorder(color, lineWidth: 1.5).transition(.opacity) } }
        .opacity(tenue ? 0.45 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(titulo), \(rango), \(pieza.elemento.coleccion.nombreVisible)")
    }

    private var rango: String { "\(horas.inicio?.hora ?? "") – \(horas.fin?.hora ?? "")" }
}

/// Una línea que solo sale si queda altura para ella.
private struct SiCabe<C: View>: View {
    @ViewBuilder let contenido: C

    var body: some View {
        ViewThatFits(in: .vertical) {
            contenido.foregroundStyle(.secondary).lineLimit(1)
            Color.clear.frame(width: 0, height: 0)
        }
    }
}
