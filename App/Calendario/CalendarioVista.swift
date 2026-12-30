import Nucleo
import SwiftUI

struct CalendarioVista: View {
    @Bindable var agenda: Agenda
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        VStack(spacing: 14) {
            cabecera
            SemanaRejilla(agenda: agenda)
                // Cada semana es una hoja: la nueva entra por el lado al que se va.
                .id(agenda.rejilla.dias[0])
                .transition(quieto ? .opacity : .asymmetric(insertion: .offset(x: 70 * Double(agenda.sentido)).combined(with: .opacity),
                                                            removal: .offset(x: -70 * Double(agenda.sentido)).combined(with: .opacity)))
        }
        .padding(.horizontal, 28).padding(.top, 10)
        .background(Color.fondo.ignoresSafeArea())
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .overlay(alignment: .bottom) { AvisoVista(agenda: agenda).padding(.bottom, 24) }
        .confirmationDialog(agenda.pregunta?.titulo ?? "", isPresented: Binding(get: { agenda.pregunta != nil }, set: { if !$0 { agenda.pregunta = nil } }),
                            presenting: agenda.pregunta) { p in
            ForEach(p.opciones) { o in Button(o.texto, role: o.destruye ? .destructive : nil, action: o.accion) }
            Button("Cancelar", role: .cancel) { agenda.cancelarPregunta() }
        } message: { Text($0.detalle) }
        .onAppear { agenda.recargar() }
        .onDisappear { agenda.cerrarFicha() }
    }

    private var cabecera: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(titulo).font(.system(size: 28, weight: .bold)).tracking(-0.7).contentTransition(.numericText())
                Text(subtitulo).font(.system(size: 14)).foregroundStyle(.secondary).contentTransition(.numericText())
            }
            Spacer()
            Picker("Vista", selection: Binding(get: { agenda.modo }, set: { m in withAnimation(.amplio) { agenda.modo = m } })) {
                ForEach(Agenda.Modo.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
            ControlGroup {
                Button("Anterior", systemImage: "chevron.left") { agenda.avanzar(-1) }.keyboardShortcut(.leftArrow)
                Button("Hoy") { agenda.ir(a: .now) }.keyboardShortcut("t")
                Button("Siguiente", systemImage: "chevron.right") { agenda.avanzar(1) }.keyboardShortcut(.rightArrow)
            }
            .fixedSize()
            Button("Deshacer") { agenda.deshacer() }.keyboardShortcut("z").disabled(!agenda.puedeDeshacer)
                .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
                .modifier(Teclas(agenda: agenda))
        }
        .controlSize(.large)
        .frame(height: 52)
    }

    private var titulo: String {
        agenda.modo == .dia ? agenda.elegido.formatted(.dateTime.weekday(.wide).day()).primeraMayuscula
            : agenda.elegido.formatted(.dateTime.month(.wide).year()).primeraMayuscula
    }
    private var subtitulo: String {
        agenda.modo == .dia ? agenda.elegido.formatted(.dateTime.month(.wide).year()).primeraMayuscula
            : "Semana \(Calendar.current.component(.weekOfYear, from: agenda.elegido))"
    }
}

/// Medidas de la rejilla. En Día, el día elegido ocupa todo el ancho y los demás esperan a los lados.
struct Medidas {
    static let margen = 56.0, alto = 52.0
    var ancho: Double
    var modo: Agenda.Modo
    var elegido: Int

    var columna: Double { modo == .dia ? ancho - Self.margen : (ancho - Self.margen) / 7 }
    func x(_ dia: Int) -> Double { Self.margen + Double(modo == .dia ? dia - elegido : dia) * columna }
    func visible(_ dia: Int) -> Bool { modo == .semana || dia == elegido }
    func y(_ minuto: Int) -> Double { Double(minuto) / 60 * Self.alto }
    func minuto(_ y: Double) -> Double { y / Self.alto * 60 }
    func dia(_ x: Double) -> Int { modo == .dia ? elegido : min(max(Int((x - Self.margen) / columna), 0), 6) }
}

private struct Arrastre {
    var pieza: Pieza
    var alarga: Bool
    var traslado: CGSize
    var propuesta: Elemento
    var destino: Pieza?
}

struct SemanaRejilla: View {
    let agenda: Agenda
    @State private var arrastre: Arrastre?
    /// Los de todo el día no pueden comerse el calendario: a partir de aquí, se desplazan.
    private static let filasVisibles = 3

    var body: some View {
        GeometryReader { g in
            let elegido = agenda.rejilla.dias.firstIndex(of: agenda.elegido) ?? 0
            let m = Medidas(ancho: g.size.width, modo: agenda.modo, elegido: elegido)
            VStack(spacing: 0) {
                dias(m)
                franjas(m)
                Divider()
                ScrollViewReader { lector in
                    ScrollView {
                        horas(m).frame(height: 24 * Medidas.alto, alignment: .topLeading).padding(.vertical, 10)
                    }
                    .scrollIndicators(.never)
                    .onAppear { lector.scrollTo(8, anchor: UnitPoint(x: 0, y: 0.03)) }
                }
            }
            .clipped()
        }
    }

    // MARK: Cabecera de días

    private func dias(_ m: Medidas) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(Array(agenda.rejilla.dias.enumerated()), id: \.offset) { i, d in
                let hoy = Calendar.current.isDateInToday(d)
                Button { agenda.abrirDia(d) } label: {
                    HStack(spacing: 6) {
                        Text(d.formatted(.dateTime.weekday(.abbreviated)).lowercased()).font(.system(size: 13)).foregroundStyle(.secondary)
                        Text(d, format: .dateTime.day()).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                            .frame(width: 28, height: 28)
                            .foregroundStyle(hoy ? .white : .primary)
                            .background(hoy ? Color.accentColor : .clear, in: .circle)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(d, format: .dateTime.weekday(.wide).day().month(.wide)))
                .offset(x: m.x(i) + 2)
                .opacity(m.visible(i) ? 1 : 0).allowsHitTesting(m.visible(i)).accessibilityHidden(!m.visible(i))
            }
        }
        .frame(height: 36)
    }

    private func franjas(_ m: Medidas) -> some View {
        let visibles = agenda.rejilla.franjas.filter { m.modo == .semana || ($0.desde...$0.hasta).contains(m.elegido) }
        let filas = (visibles.map(\.fila).max() ?? -1) + 1
        return ScrollView {
            ZStack(alignment: .topLeading) {
            Color.clear
            ForEach(visibles) { f in
                let dia = m.modo == .dia
                let ancho = dia ? m.columna : Double(f.hasta - f.desde + 1) * m.columna
                let color = Color(f.elemento.coleccion.tinte), elegido = agenda.seleccion?.elemento.id == f.elemento.id
                Text(titulo(f.elemento)).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                    .padding(.horizontal, 8).frame(maxWidth: .infinity, alignment: .leading).frame(height: 21)
                    .background(color.opacity(elegido ? 0.4 : 0.2), in: .rect(cornerRadius: 7))
                    .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(color, lineWidth: 1.5).opacity(elegido ? 1 : 0) }
                    .contentShape(.rect)
                    .tocable(agenda, f.elemento, id: f.id)
                .fichaDeEvento(agenda, id: f.id)
                .frame(width: max(10, ancho - 5))
                .offset(x: dia ? Medidas.margen : m.x(f.desde), y: Double(f.fila) * 24)
                .transition(.opacity)
            }
            }
            .frame(height: Double(filas) * 24)
        }
        .scrollDisabled(filas <= Self.filasVisibles)
        .scrollIndicators(filas > Self.filasVisibles ? .automatic : .never)
        .frame(height: filas == 0 ? 0 : Double(min(filas, Self.filasVisibles)) * 24)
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

    // MARK: Horas

    private func horas(_ m: Medidas) -> some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(0..<24, id: \.self) { h in
                    HStack(spacing: 8) {
                        Text("\(h):00").font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary).frame(width: 44, alignment: .trailing)
                        Rectangle().fill(.quaternary).frame(height: 1)
                    }
                    .frame(height: 0).frame(height: Medidas.alto, alignment: .top)
                    .id(h)
                }
            }
            .accessibilityHidden(true)
            ForEach(1..<7, id: \.self) { i in
                Rectangle().fill(.quaternary.opacity(0.6)).frame(width: 1).offset(x: m.x(i) - 3).opacity(m.modo == .semana ? 1 : 0)
            }
            Color.clear.contentShape(.rect).gesture(pintar(m))
                .onTapGesture(coordinateSpace: .named("horas")) { p in
                    agenda.soltar()
                    guard NSEvent.esDobleClic else { return }
                    guard p.x > Medidas.margen else { return }
                    let a = (m.minuto(p.y) / 30).rounded(.down) * 30
                    withAnimation(.vivo) { agenda.pintarBorrador(agenda.rejilla.hueco(dia: m.dia(p.x), de: a, a: a + 60)) }
                    agenda.terminarBorrador()
                }
            if let d = arrastre?.destino { hueco(d, m) }
            ForEach(agenda.rejilla.piezas) { pieza($0, m) }
            ahora(m)
        }
        .coordinateSpace(.named("horas"))
    }

    /// Dónde caerá al soltar.
    private func hueco(_ p: Pieza, _ m: Medidas) -> some View {
        RoundedRectangle(cornerRadius: 9).fill(Color(p.elemento.coleccion.tinte).opacity(0.10))
            .strokeBorder(Color(p.elemento.coleccion.tinte).opacity(0.5), style: .init(lineWidth: 1.5, dash: [4, 4]))
            .frame(width: max(8, m.columna - 7), height: max(12, m.y(p.hasta - p.desde) - 2))
            .offset(x: m.x(p.dia), y: m.y(p.desde) + 1)
            .animation(.vivo, value: p)
            .transition(.opacity)
            .allowsHitTesting(false)
    }

    private func pieza(_ p: Pieza, _ m: Medidas) -> some View {
        let a = arrastre?.pieza.id == p.id ? arrastre : nil
        let ancho = (m.columna - 7) / Double(p.columnas)
        let alto = max(18, m.y(p.hasta - p.desde) - 2 + (a?.alarga == true ? a!.traslado.height : 0))
        let mueve = a != nil && a?.alarga == false
        return PiezaVista(pieza: p, titulo: titulo(p.elemento), alto: alto, horas: a?.propuesta ?? p.elemento, amplia: m.modo == .dia, elevada: a != nil,
                          elegida: agenda.seleccion?.elemento.id == p.elemento.id)
            .overlay(alignment: .bottom) {
                if p.esFin && p.elemento.modificable && alto > 26 {
                    Color.clear.frame(height: 8).contentShape(.rect).pointerStyle(.frameResize(position: .bottom))
                        .highPriorityGesture(arrastrar(p, m, alarga: true))
                }
            }
            .fichaDeEvento(agenda, id: p.id)
            .frame(width: max(8, ancho - (p.columnas > 1 ? 2 : 0)), height: alto)
            .scaleEffect(mueve ? 1.03 : 1)
            .offset(x: m.x(p.dia) + Double(p.columna) * ancho + (mueve ? a!.traslado.width : 0),
                    y: m.y(p.desde) + 1 + (mueve ? a!.traslado.height : 0))
            .opacity(m.visible(p.dia) ? 1 : 0)
            .allowsHitTesting(m.visible(p.dia)).accessibilityHidden(!m.visible(p.dia))
            .zIndex(a == nil ? 0 : 1)
            .tocable(agenda, p.elemento, id: p.id)
            .gesture(arrastrar(p, m, alarga: false), isEnabled: p.esInicio && p.elemento.modificable)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    @ViewBuilder private func ahora(_ m: Medidas) -> some View {
        TimelineView(.everyMinute) { reloj in
            if let i = agenda.rejilla.dias.firstIndex(where: { Calendar.current.isDate($0, inSameDayAs: reloj.date) }) {
                let c = Calendar.current.dateComponents([.hour, .minute], from: reloj.date)
                HStack(spacing: 0) {
                    Circle().fill(Color.accentColor).frame(width: 8, height: 8)
                    Rectangle().fill(Color.accentColor).frame(height: 1.5)
                }
                .frame(width: m.columna)
                .offset(x: m.x(i) - 4, y: m.y(c.hour! * 60 + c.minute!) - 4)
                .opacity(m.visible(i) ? 1 : 0)
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func titulo(_ e: Elemento) -> String {
        let t = agenda.edicion?.id == e.id ? agenda.edicion!.titulo : e.titulo
        return t.isEmpty ? "Nuevo evento" : t
    }

    // MARK: Gestos

    private func arrastrar(_ p: Pieza, _ m: Medidas, alarga: Bool) -> some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("horas"))
            .onChanged { v in
                let r = agenda.rejilla, minutos = m.minuto(v.translation.height)
                let nuevo = alarga ? r.alargar(p, minutos: minutos) : r.mover(p, dias: m.modo == .dia ? 0 : Int((v.translation.width / m.columna).rounded()), minutos: minutos)
                let destino = Rejilla(semanaDe: r.dias[0], elementos: [nuevo]).piezas.first { alarga ? $0.segmento == p.segmento : true }
                if arrastre == nil { agenda.cerrarFicha() }
                withAnimation(arrastre == nil ? .vivo : nil) {
                    arrastre = Arrastre(pieza: p, alarga: alarga, traslado: v.translation, propuesta: nuevo, destino: destino)
                }
            }
            .onEnded { _ in
                guard let a = arrastre else { return }
                withAnimation(.suave) { arrastre = nil }
                agenda.cambiar(p.elemento, a: a.propuesta)
            }
    }

    private func pintar(_ m: Medidas) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named("horas"))
            .onChanged { v in
                guard v.startLocation.x > Medidas.margen else { return }
                withAnimation(.vivo) {
                    agenda.pintarBorrador(agenda.rejilla.hueco(dia: m.dia(v.startLocation.x), de: m.minuto(v.startLocation.y), a: m.minuto(v.location.y)))
                }
            }
            .onEnded { _ in agenda.terminarBorrador() }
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
    @Environment(\.colorScheme) private var tema

    var body: some View {
        let color = Color(pieza.elemento.coleccion.tinte)
        HStack(alignment: .top, spacing: 6) {
            Capsule().fill(color).frame(width: 3)
            VStack(alignment: .leading, spacing: 1) {
                Text(titulo).font(.system(size: 13, weight: .semibold)).lineLimit(alto > 44 && (amplia || pieza.columnas == 1) ? 2 : 1)
                if elevada || (alto > 38 && amplia) || (alto > 60 && pieza.columnas == 1) {
                    Text(rango).font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1)
                }
                if amplia, alto > 60, let lugar = pieza.elemento.lugar {
                    Text(lugar).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 4).padding(.trailing, 3).padding(.vertical, alto < 24 ? 1 : 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(color.opacity((elevada ? 0.26 : elegida ? 0.34 : 0.14) + (tema == .dark ? 0.12 : 0)), in: .rect(cornerRadius: 9))
        .background(Color.fondo, in: .rect(cornerRadius: 9))
        .clipShape(.rect(cornerRadius: 9))
        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(color, lineWidth: 1.5).opacity(elegida ? 1 : 0) }
        .shadow(color: .black.opacity(elevada ? 0.24 : 0), radius: elevada ? 14 : 0, y: elevada ? 10 : 0)
        .contentShape(.rect(cornerRadius: 9))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(titulo), \(rango), \(pieza.elemento.coleccion.nombre)")
    }

    private var rango: String { "\(horas.inicio?.hora ?? "") – \(horas.fin?.hora ?? "")" }
}

struct AvisoVista: View {
    let agenda: Agenda

    var body: some View {
        ZStack {
            if let a = agenda.aviso {
                HStack(spacing: 12) {
                    Text(a.texto).font(.system(size: 14, weight: .medium)).lineLimit(2)
                    if a.deshacer != nil {
                        Button("Deshacer") { agenda.deshacer() }.buttonStyle(.plain).font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 34).background(.quaternary, in: .capsule).contentShape(.capsule)
                    }
                }
                .padding(.leading, 18).padding(.trailing, a.deshacer == nil ? 18 : 6).frame(minHeight: 46)
                .glassEffect(.regular, in: .capsule)
                .id(a.id)
                .transition(.offset(y: 24).combined(with: .scale(scale: 0.92)).combined(with: .opacity))
            }
        }
    }
}
