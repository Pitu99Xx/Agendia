import Nucleo
import SwiftUI

private struct Arrastre {
    var id: String
    var alarga = false
    var traslado: CGSize
    var propuesta: Elemento
    var destino: CGRect?
}

/// Día, Semana y Mes son la misma vista: los mismos días y eventos cambian de sitio y de forma.
struct LienzoVista: View {
    let agenda: Agenda
    let m: Medidas
    @State private var arrastre: Arrastre?
    @State private var vertical = ScrollPosition()
    @Environment(\.accessibilityReduceMotion) private var quieto
    /// Los de todo el día no pueden comerse el calendario: a partir de aquí, se desplazan.
    private static let filasVisibles = 3

    init(agenda: Agenda, medidas: Medidas) {
        self.agenda = agenda; m = medidas
        _vertical = State(initialValue: ScrollPosition(y: agenda.altura))
    }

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
                    lienzo.modifier(Deslizante(desliz: agenda.desliz)).clipShape(Recorte(izquierda: m.margen))
                }
                .frame(height: 24 * Medidas.hora, alignment: .topLeading)
                .coordinateSpace(.named("horas"))
                .padding(.vertical, Medidas.colchon)
            }
            .scrollIndicators(.never)
            .scrollPosition($vertical)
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
                    DiaVista(dia: d, enMes: m.enMes, fuera: m.enMes && !m.mes.dias.contains(d)) { agenda.abrir(d, en: .dia) }
                        .offset(x: m.x(d) + (m.enMes ? 4 : 2), y: m.enMes ? m.cabecera + 1 + m.ySemana(d) + 3 : 4)
                        .allowsHitTesting(m.visible(d)).accessibilityHidden(!m.visible(d))
                        .animation(paso(d), value: m.camara.modo)
                }
            }
            .modifier(Deslizante(desliz: agenda.desliz))
            .clipShape(Recorte(izquierda: m.margen, arriba: m.enMes ? m.cabecera : 0))
        }
    }

    static func nombre(_ dia: Int) -> String { Almanaque.actual.fecha(dia).formatted(.dateTime.weekday(.abbreviated)).lowercased() }

    // MARK: Todo el día

    private var franjas: some View {
        let enVista = m.camara.visibles
        let filas = m.enMes ? 0 : (agenda.rejilla.franjas.filter { $0.desde <= enVista.upperBound && $0.hasta >= enVista.lowerBound }.map(\.fila).max() ?? -1) + 1
        return ScrollView {
            ZStack(alignment: .topLeading) {
                Color.clear
                ForEach(m.enMes ? [] : agenda.rejilla.franjas) { f in
                    let ancho = Double(f.hasta - f.desde + 1) * m.columna - 5, a = arrastre?.id == f.id ? arrastre : nil
                    FranjaVista(texto: titulo(f.elemento), color: Color(f.elemento.coleccion.tinte), elegida: agenda.seleccion?.elemento.id == f.elemento.id, alto: 21)
                        // El nombre se queda a la vista aunque el evento empiece antes.
                        .modifier(Pegado(desliz: agenda.desliz, tapado: m.margen - m.x(f.desde)))
                        .anclaDeFicha(agenda, id: f.id)
                        .frame(width: max(10, ancho), height: 21)
                        .tocable(agenda, f.elemento, id: f.id)
                        .gesture(trasladar(f.elemento, id: f.id), isEnabled: f.elemento.modificable && m.camara.modo != .dia)
                        .offset(x: m.x(f.desde) + (a?.traslado.width ?? 0), y: Double(f.fila) * 24)
                        .zIndex(a == nil ? 0 : 1)
                        .transition(.opacity)
                }
            }
            .frame(height: Double(filas) * 24, alignment: .topLeading)
            .modifier(Deslizante(desliz: agenda.desliz))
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
            // Se queda quieto mientras los días se deslizan.
            Color.clear.contentShape(.rect).gesture(pintar, isEnabled: !m.enMes)
                .onTapGesture(coordinateSpace: .named("horas")) { p in tocarVacio(p) }
            if let d = arrastre?.destino, let e = arrastre?.propuesta { hueco(d, Color(e.coleccion.tinte)) }
            ForEach(agenda.rejilla.piezas) { pieza($0) }
            if m.enMes {
                ForEach(agenda.rejilla.barras) { barra($0).transition(.opacity) }
                ForEach(Array(m.camara.visibles), id: \.self) { mas($0).transition(.opacity) }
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

    private func pieza(_ p: Pieza) -> some View {
        let a = arrastre?.id == p.id ? arrastre : nil
        let linea = agenda.rejilla.huecos[p.id] ?? 0, r = m.marco(p, linea: linea)
        let cabe = !m.enMes || (p.segmento == 0 && agenda.rejilla.cabe(linea, en: p.dia...p.dia, maximo: m.lineas))
        let alto = r.height + (a?.alarga == true ? a!.traslado.height : 0)
        let mueve = a != nil && a?.alarga == false
        return PiezaVista(pieza: p, titulo: titulo(p.elemento), alto: max(18, alto), horas: a?.propuesta ?? p.elemento, amplia: m.camara.modo == .dia,
                          elevada: a != nil, elegida: agenda.seleccion?.elemento.id == p.elemento.id, enMes: m.enMes, tenue: m.enMes && !m.mes.dias.contains(p.dia))
            .overlay(alignment: .bottom) {
                if !m.enMes && p.esFin && p.elemento.modificable && alto > 26 {
                    Color.clear.frame(height: 8).contentShape(.rect).pointerStyle(.frameResize(position: .bottom))
                        .highPriorityGesture(arrastrar(p, alarga: true))
                }
            }
            .anclaDeFicha(agenda, id: p.id)
            .frame(width: r.width, height: max(18, alto))
            .scaleEffect(mueve ? 1.03 : 1)
            .offset(x: r.minX + (mueve ? a!.traslado.width : 0), y: r.minY + (mueve ? a!.traslado.height : 0))
            .opacity(cabe ? 1 : 0)
            .animation(paso(p.dia), value: m.camara.modo)
            .allowsHitTesting(cabe).accessibilityHidden(!cabe || !m.visible(p.dia))
            .zIndex(a == nil ? 0 : 1)
            .tocable(agenda, p.elemento, id: p.id)
            .gesture(arrastrar(p, alarga: false), isEnabled: p.esInicio && p.elemento.modificable)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    private func barra(_ b: Barra) -> some View {
        let r = m.marco(dias: b.desde...b.hasta, linea: b.hueco), a = arrastre?.id == b.id ? arrastre : nil
        let cabe = agenda.rejilla.cabe(b.hueco, en: b.desde...b.hasta, maximo: m.lineas)
        return FranjaVista(texto: titulo(b.elemento), color: Color(b.elemento.coleccion.tinte), elegida: agenda.seleccion?.elemento.id == b.elemento.id, alto: r.height)
            .opacity(m.mes.dias.overlaps(b.desde...b.hasta) ? 1 : 0.5)
            .anclaDeFicha(agenda, id: b.id)
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX + (a?.traslado.width ?? 0), y: r.minY + (a?.traslado.height ?? 0))
            .opacity(cabe ? 1 : 0).allowsHitTesting(cabe).accessibilityHidden(!cabe)
            .zIndex(a == nil ? 0 : 1)
            .tocable(agenda, b.elemento, id: b.id)
            .gesture(trasladar(b.elemento, id: b.id), isEnabled: b.elemento.modificable)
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

    private func tocarVacio(_ p: CGPoint) {
        agenda.soltar()
        guard NSEvent.esDobleClic, p.x > m.margen else { return }
        let dia = m.dia(p)
        if m.enMes { return withAnimation(.vivo) { agenda.crear(en: dia) } }
        let a = (m.minuto(p.y) / 30).rounded(.down) * 30
        withAnimation(.vivo) { agenda.pintarBorrador(agenda.rejilla.hueco(dia: dia, de: a, a: a + 60)) }
        agenda.terminarBorrador()
    }

    private func diasRecorridos(_ v: DragGesture.Value) -> Int {
        if m.camara.modo == .dia { return 0 }
        return m.enMes ? m.dia(v.location) - m.dia(v.startLocation) : Int((v.translation.width / m.columna).rounded())
    }

    private func arrastrar(_ p: Pieza, alarga: Bool) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("horas"))
            .onChanged { v in
                let r = agenda.rejilla, minutos = m.enMes ? 0 : m.minuto(v.translation.height)
                let nuevo = alarga ? r.alargar(p, minutos: minutos) : r.mover(p, dias: diasRecorridos(v), minutos: minutos)
                let caida = Rejilla(dias: r.dias, elementos: [nuevo]).piezas.first { alarga ? $0.segmento == p.segmento : $0.segmento == 0 }
                if arrastre == nil { agenda.cerrarFicha() }
                withAnimation(arrastre == nil ? .vivo : nil) {
                    arrastre = Arrastre(id: p.id, alarga: alarga, traslado: v.translation, propuesta: nuevo, destino: caida.map { m.enMes ? casilla($0.dia) : m.marco($0, linea: 0) })
                }
            }
            .onEnded { _ in terminar(p.elemento) }
    }

    /// Los de día completo cambian de día, no de hora.
    private func trasladar(_ e: Elemento, id: String) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("horas"))
            .onChanged { v in
                let n = diasRecorridos(v), nuevo = agenda.rejilla.mover(e, dias: n)
                withAnimation(arrastre == nil ? .vivo : nil) {
                    arrastre = Arrastre(id: id, traslado: v.translation, propuesta: n == 0 ? e : nuevo, destino: m.enMes ? casilla(m.dia(v.location)) : nil)
                }
            }
            .onEnded { _ in terminar(e) }
    }

    private func terminar(_ e: Elemento) {
        guard let a = arrastre else { return }
        withAnimation(.suave) { arrastre = nil }
        agenda.cambiar(e, a: a.propuesta)
    }

    private func casilla(_ d: Int) -> CGRect {
        CGRect(x: m.x(d) + 2, y: m.yCasilla(d) + 3, width: m.columna - 4, height: m.fila - 5)
    }

    private var pintar: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named("horas"))
            .onChanged { v in
                guard v.startLocation.x > m.margen else { return }
                withAnimation(.vivo) {
                    agenda.pintarBorrador(agenda.rejilla.hueco(dia: m.dia(v.startLocation), de: m.minuto(v.startLocation.y), a: m.minuto(v.location.y)))
                }
            }
            .onEnded { _ in agenda.terminarBorrador() }
    }
}

/// «lun 28» en la semana; solo el número en el mes.
private struct DiaVista: View {
    let dia: Int
    let enMes: Bool
    let fuera: Bool
    let abrir: () -> Void

    var body: some View {
        let fecha = Almanaque.actual.fecha(dia), hoy = dia == Almanaque.hoy
        Button(action: abrir) {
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
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(fecha, format: .dateTime.weekday(.wide).day().month(.wide)))
    }
}

/// Mantiene el nombre a la vista mientras el principio del evento queda tapado por la izquierda.
private struct Pegado: ViewModifier {
    let desliz: Desliz
    let tapado: Double
    func body(content: Content) -> some View { content.environment(\.sangria, max(0, tapado - desliz.x)) }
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
        HStack(alignment: enMes ? .center : .top, spacing: 6) {
            // La barra de color se encoge hasta ser un punto.
            Capsule().fill(color).frame(width: enMes ? 7 : 3).frame(maxHeight: enMes ? 7 : .infinity)
            VStack(alignment: .leading, spacing: 1) {
                Text(titulo).font(.system(size: enMes ? 12 : 13, weight: enMes ? .medium : .semibold)).lineLimit(!enMes && alto > 44 && (amplia || pieza.columnas == 1) ? 2 : 1)
                if !enMes {
                    if elevada || (alto > 38 && amplia) || (alto > 60 && pieza.columnas == 1) {
                        Text(rango).font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                    }
                    if amplia, alto > 60, let lugar = pieza.elemento.lugar {
                        Text(lugar).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 4).padding(.trailing, 3).padding(.vertical, enMes || alto < 24 ? 1 : 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: enMes ? .leading : .topLeading)
        .background(color.opacity(fuerza), in: .rect(cornerRadius: radio))
        .background(Color.fondo.opacity(enMes && !elevada ? 0 : 1), in: .rect(cornerRadius: radio))
        .clipShape(.rect(cornerRadius: radio))
        .overlay { RoundedRectangle(cornerRadius: radio).strokeBorder(color, lineWidth: 1.5).opacity(elegida ? 1 : 0) }
        .shadow(color: .black.opacity(elevada ? 0.24 : 0), radius: elevada ? 14 : 0, y: elevada ? 10 : 0)
        .opacity(tenue ? 0.45 : 1)
        .contentShape(.rect(cornerRadius: radio))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(titulo), \(rango), \(pieza.elemento.coleccion.nombreVisible)")
    }

    private var rango: String { "\(horas.inicio?.hora ?? "") – \(horas.fin?.hora ?? "")" }
}
