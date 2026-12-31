import Nucleo
import SwiftUI

/// Izquierda: fecha, «Ahora» y lo que no tiene hora. Derecha: la semana y la línea del día.
/// Al planificar, la línea se convierte en una rejilla de horas y la lista en fichas que se arrastran hasta ella.
struct HoyVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        TimelineView(.everyMinute) { reloj in
            let dia = modelo.dia, planificador = modelo.planificador, plan = planificador.plan
            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 24) {
                    FechaVista(fecha: modelo.fecha, sentido: modelo.sentidoDia, libre: plan?.libre(ahora: reloj.date)).escalon(0)
                    if plan == nil, let actual = dia.ahora(reloj.date) {
                        AhoraVista(elemento: actual, momento: reloj.date).detallable(modelo, actual, .ahora)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                            .escalon(1)
                    }
                    SinHoraVista(modelo: modelo, dia: dia, plan: plan)
                        .id(dia.fecha)
                        .transition(paso(26))
                        .escalon(2)
                    Rueda(dia.resumen(ahora: reloj.date), sentido: modelo.sentidoDia).foregroundStyle(.secondary)
                }
                // Debajo va la barra de buscar y crear.
                .padding(.bottom, 60)
                .frame(width: 336)
                VStack(alignment: .leading, spacing: 18) {
                    SemanaVista().frame(maxWidth: .infinity, alignment: .trailing).escalon(1)
                    LineaVista(modelo: modelo, dia: dia, plan: plan, momento: reloj.date)
                        .id(dia.fecha)
                        .transition(paso(44))
                }
                .overlay(alignment: .bottom) { BarraLapiz(planificador: planificador).padding(.bottom, 4) }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay { VuelosVista(planificador: modelo.planificador) }
        .coordinateSpace(Planificador.espacio)
        .overlayPreferenceValue(AnclaFicha.self) { ancla in
            GeometryReader { g in
                FichaCapa(ficha: { modelo.detalle }, origen: ancla.map { g[$0] }, sitio: g.size, radio: 17, izquierda: false, cerrarla: modelo.cerrarDetalle) { DetalleHoy(modelo: modelo, abierta: $0) }
            }
        }
        .animation(.suave, value: modelo.dia.conHora)
        .animation(.suave, value: modelo.dia.sinHora)
        .overlay(alignment: .bottom) { AvisoVista(aviso: modelo.recordatorios.aviso, deshacer: modelo.recordatorios.deshacer).padding(.bottom, 82) }
        .overlay(alignment: .bottom) { AvisoVista(aviso: modelo.agenda.aviso, deshacer: modelo.agenda.deshacer).padding(.bottom, 82) }
        .task(id: modelo.fecha) { await modelo.cargarDia() }
    }

    /// Lo que llega entra por el lado al que se va; lo que sale se aparta antes y menos.
    private func paso(_ x: Double) -> AnyTransition {
        let s = Double(modelo.sentidoDia)
        return quieto ? .opacity : .asymmetric(insertion: .offset(x: x * s).combined(with: .opacity).animation(.suave.delay(0.05)),
                                               removal: .offset(x: -34 * s).combined(with: .opacity).animation(.easeOut(duration: 0.15)))
    }
}

/// Los detalles de lo que se pulsa en Hoy: los mismos que en el calendario o en Recordatorios.
private struct DetalleHoy: View {
    let modelo: Modelo
    let abierta: Bool
    @State private var avisando = false

    var body: some View {
        if modelo.detalleDeRecordatorio {
            if let e = modelo.recordatorioEnDetalle { DetalleCampos(modelo: modelo, e: e, avisando: $avisando, enFicha: abierta).padding(16) }
        } else {
            let agenda = modelo.agenda
            FichaVista(agenda: agenda, abierta: abierta, tareas: (agenda.edicion ?? agenda.fantasma)?.bloque.flatMap { modelo.dia.tareas[$0] } ?? []) { modelo.completar($0) }
        }
    }
}

private extension View {
    /// Solo lo lleva el que tiene la ficha abierta.
    func ancla(_ m: Modelo, _ e: Elemento, _ s: Modelo.Sitio) -> some View {
        background { if m.detalle == Modelo.clave(e, s) { Color.clear.anchorPreference(key: AnclaFicha.self, value: .bounds) { $0 } } }
    }
    func detallable(_ m: Modelo, _ e: Elemento, _ s: Modelo.Sitio) -> some View {
        contentShape(.rect).onTapGesture { m.detallar(e, s) }.ancla(m, e, s)
            .accessibilityAddTraits(.isButton).accessibilityAction { m.detallar(e, s) }
    }
}

struct FechaVista: View {
    let fecha: Date
    let sentido: Int
    /// Al planificar, lo que queda libre en lugar del mes.
    var libre: String?

    var body: some View {
        HStack(spacing: 15) {
            Rueda("\(Calendar.current.component(.day, from: fecha))", sentido: sentido)
                .font(.system(size: 60, weight: .bold)).tracking(-3).monospacedDigit()
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 7) {
                    Rueda(fecha.formatted(.dateTime.weekday(.wide)).primeraMayuscula, sentido: sentido).font(.system(size: 23, weight: .bold))
                    if Calendar.current.isDateInToday(fecha) {
                        Circle().fill(.tint).frame(width: 9, height: 9).accessibilityHidden(true).transition(.scale.combined(with: .opacity))
                    }
                }
                Rueda(libre ?? fecha.formatted(.dateTime.month(.wide).year()).primeraMayuscula, sentido: sentido).font(.system(size: 15)).foregroundStyle(.secondary)
            }
        }
        .frame(height: 58)
        .animation(.vivo, value: fecha)
    }
}

struct AhoraVista: View {
    let elemento: Elemento
    let momento: Date

    var body: some View {
        let inicio = elemento.inicio ?? momento, fin = elemento.fin ?? momento
        let total = max(1, fin.timeIntervalSince(inicio))
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Ahora")
                Spacer()
                Text("\(inicio.hora) – \(fin.hora)").monospacedDigit()
            }
            .font(.system(size: 13)).opacity(0.7)
            Text(elemento.titulo).font(.system(size: 22, weight: .semibold)).lineLimit(2)
            Text([elemento.sitio?.nombre, elemento.coleccion.nombreVisible].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 13)).opacity(0.7).lineLimit(1)
            Capsule().fill(Color.ahoraTexto.opacity(0.22)).frame(height: 5)
                .overlay {
                    Capsule().fill(Color.ahoraTexto)
                        .scaleEffect(x: min(1, max(0, momento.timeIntervalSince(inicio) / total)), anchor: .leading)
                }
                .clipShape(.capsule)
                .padding(.vertical, 10)
                .accessibilityHidden(true)
            HStack {
                Text("Quedan \(Texto.duracion(max(0, Int((fin.timeIntervalSince(momento) / 60).rounded(.up)))))").font(.system(size: 15, weight: .semibold))
                Spacer()
                if let u = elemento.videollamada { BotonUnirse(u: u, color: .ahoraTexto) }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 17)
        .foregroundStyle(Color.ahoraTexto)
        .background(Color.ahora, in: .rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
    }
}

struct SinHoraVista: View {
    let modelo: Modelo
    let dia: Dia
    let plan: Plan?

    var body: some View {
        let planificador = modelo.planificador, si = plan != nil, elementos = plan?.sueltos ?? dia.sinHora
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Sin hora").font(.system(size: 17, weight: .semibold))
                Spacer()
                if planificador.puede(dia.fecha) { BotonPlanificar(planificador: planificador) }
            }
            .frame(height: 32)
            if elementos.isEmpty {
                Text(si ? "Todo tiene su hueco." : "Nada pendiente sin hora.").foregroundStyle(.secondary).padding(.vertical, 8).transition(.opacity)
            }
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(elementos) { e in
                        HStack(spacing: 5) {
                            Casilla(e, color: Color(e.coleccion.tinte)) { modelo.completar(e) }.padding(.leading, -5)
                            Text(e.titulo).font(.system(size: 15, weight: .medium)).lineLimit(1).tachado(e.hecho)
                            Spacer(minLength: 8)
                            ZStack(alignment: .trailing) {
                                if si, !e.hecho {
                                    DuracionBoton(minutos: plan?.duracion(e) ?? 30) { planificador.alargar(e) }.transition(.opacity)
                                } else {
                                    Text(detalle(e)).font(.system(size: 13)).foregroundStyle(.secondary).fixedSize().transition(.opacity)
                                }
                            }
                        }
                        .modifier(FichaSuelta(planificador: planificador, e: e) { modelo.detallar(e, .suelto) })
                        .ancla(modelo, e, .suelto)
                        .contextMenu { if !si { MenuElemento(modelo: modelo, e: e) } }
                        .nace(e.id)
                        .transition(.opacity)
                    }
                    if si {
                        Button { planificador.nuevoBloque() } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "square.stack").font(.system(size: 14, weight: .semibold)).frame(width: 21)
                                Text("Nuevo bloque").font(.system(size: 14, weight: .semibold))
                                Spacer()
                            }
                            .padding(.horizontal, 12).frame(height: 40).contentShape(.rect)
                        }
                        .buttonStyle(.plain).padding(.top, 4).transition(.opacity)
                    }
                }
            }
            .scrollIndicators(.never).scrollDisabled(modelo.detalle != nil)
            // Las fichas asoman por los lados para que el texto no se mueva de su sitio.
            .padding(.horizontal, -12)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func detalle(_ e: Elemento) -> String {
        guard let i = e.inicio, i < dia.fecha else { return e.coleccion.nombreVisible }
        return i.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// Las flechas traen otra semana, que entra por su lado; pulsar un día desliza la marca.
struct SemanaVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        let cal = Calendar.current, esHoy = cal.isDateInToday(modelo.fecha), s = quieto ? 0 : Double(modelo.sentidoDia)
        let lunes = cal.dateInterval(of: .weekOfYear, for: modelo.fecha)?.start ?? modelo.fecha
        HStack(spacing: 4) {
            Button { modelo.ir(aDia: .now) } label: {
                Text("Hoy").font(.system(size: 13, weight: .semibold)).padding(.horizontal, 14).frame(height: 32).background(Color.marca, in: .capsule).contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .opacity(esHoy ? 0 : 1).scaleEffect(esHoy ? 0.9 : 1).disabled(esHoy).accessibilityHidden(esHoy)
            .animation(.vivo, value: esHoy)
            .padding(.trailing, 6)
            flecha("chevron.left", "Semana anterior", -7)
            ZStack {
                DiasDeSemana(lunes: lunes, fecha: modelo.fecha) { modelo.ir(aDia: $0) }
                    .id(lunes)
                    .transition(.asymmetric(insertion: .offset(x: 48 * s).combined(with: .opacity).animation(.suave.delay(0.03)),
                                            removal: .offset(x: -40 * s).combined(with: .opacity).animation(.easeOut(duration: 0.16))))
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { modelo.deslizDias.zona = $0 }
            flecha("chevron.right", "Semana siguiente", 7)
        }
    }

    private func flecha(_ icono: String, _ nombre: String, _ dias: Int) -> some View {
        Button { modelo.pasarDia(dias) } label: {
            Image(systemName: icono).frame(width: 32, height: 44).contentShape(.rect)
        }
        .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel(nombre)
    }
}

private struct DiasDeSemana: View {
    let lunes: Date
    let fecha: Date
    let ir: (Date) -> Void
    private static let ancho = 50.0, hueco = 4.0

    var body: some View {
        let cal = Calendar.current, elegido = cal.dateComponents([.day], from: lunes, to: fecha).day ?? 0
        HStack(spacing: Self.hueco) {
            ForEach(0..<7, id: \.self) { i in
                let d = cal.date(byAdding: .day, value: i, to: lunes)!, es = i == elegido
                Button { ir(d) } label: {
                    VStack(spacing: 1) {
                        Text(d.formatted(.dateTime.weekday(.abbreviated)).lowercased()).font(.system(size: 12)).opacity(0.65)
                        Text(d, format: .dateTime.day()).font(.system(size: 17, weight: .semibold)).monospacedDigit()
                    }
                    .frame(width: Self.ancho, height: 58)
                    .foregroundStyle(es ? Color.ahoraTexto : cal.isDateInToday(d) ? Color.accentColor : .primary)
                    .contentShape(.rect(cornerRadius: 17))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(d, format: .dateTime.weekday(.wide).day().month(.wide)))
                .accessibilityAddTraits(es ? .isSelected : [])
            }
        }
        .background(alignment: .leading) {
            RoundedRectangle(cornerRadius: 17).fill(Color.ahora).frame(width: Self.ancho)
                .offset(x: Double(elegido) * (Self.ancho + Self.hueco)).animation(.vivo, value: elegido)
        }
    }
}

/// Cada cosa sabe su sitio en la línea y en la rejilla: al planificar, las mismas fichas viajan de uno a otro.
struct LineaVista: View {
    static let altoEntero = 24.0
    private struct Renglon: Identifiable {
        enum Cosa { case entero(Elemento), parte(ParteDelDia), hueco(Int), ficha(Plan.Puesto) }
        var id: String
        var cosa: Cosa
        var y: Double
        var alto: Double
    }

    let modelo: Modelo
    let dia: Dia
    let plan: Plan?
    let momento: Date
    @State private var ancho = 0.0
    /// El bloque que enseña sus tareas.
    @State private var abierto: UUID?
    @State private var posicion = ScrollPosition(edge: .top)

    var body: some View {
        let filas = plan.map(enRejilla) ?? enLinea(), planificador = modelo.planificador
        let horas = plan?.horas(ahora: momento), base = plan.map(Planificador.base) ?? 0
        let alto = altura(filas, horas, base)
        ScrollView {
            ZStack(alignment: .topLeading) {
                if plan == nil { hilo(filas) }
                if let horas { HorasVista(horas: horas, minuto: plan?.minuto(momento)).offset(y: base).transition(.opacity) }
                if dia.conHora.isEmpty, plan == nil {
                    Text("Nada con hora. Un día entero para ti.").foregroundStyle(.secondary).padding(.vertical, 20).offset(y: Double(dia.todoElDia.count) * Self.altoEntero).transition(.opacity)
                }
                ForEach(Array(filas.enumerated()), id: \.element.id) { i, r in
                    renglon(r).escalon(i + 2).offset(y: r.y).transition(.opacity)
                }
                if let plan { HuecoMarcado(planificador: planificador, plan: plan) }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: alto, alignment: .top)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: Planificador.espacio) } action: { planificador.rejilla = $0; if ancho != $0.width { ancho = $0.width } }
            .padding(.vertical, 6).padding(.horizontal, 2)
        }
        .scrollIndicators(.never).scrollDisabled(modelo.detalle != nil)
        .scrollPosition($posicion)
        .onChange(of: plan == nil) {
            // Con un día muy largo, la rejilla empieza cerca de la hora que es o, si no es hoy, a primera hora.
            var y = 0.0
            if let horas, horas.count > 16, case let m = plan?.minuto(momento) ?? 600 { y = max(0, base + (Double(m) / 60 - Double(horas.lowerBound) - 2) * Planificador.Medida.hora) }
            withAnimation(.amplio) { posicion.scrollTo(y: y) }
        }
    }

    private func altura(_ filas: [Renglon], _ horas: ClosedRange<Int>?, _ base: Double) -> Double {
        if let horas { return base + Double(horas.count - 1) * Planificador.Medida.hora + 80 }
        guard let u = filas.last else { return 60 }
        return u.y + u.alto + 14
    }

    /// Une los puntos de color.
    @ViewBuilder private func hilo(_ filas: [Renglon]) -> some View {
        let fichas = filas.filter { if case .ficha = $0.cosa { true } else { false } }
        if fichas.count > 1, let a = fichas.first?.y, let b = fichas.last?.y {
            Capsule().fill(.quaternary).frame(width: 2, height: b - a).offset(x: 79, y: a + 28).accessibilityHidden(true).transition(.opacity)
        }
    }

    /// Un bloque recién aceptado cambia de identificador: su marca, no.
    private func clave(_ e: Elemento) -> String { e.bloque.map { "bloque-\($0.uuidString)" } ?? e.id }

    private func enteros() -> [Renglon] { dia.todoElDia.enumerated().map { Renglon(id: $1.id, cosa: .entero($1), y: Double($0) * Self.altoEntero, alto: Self.altoEntero) } }

    private func enLinea() -> [Renglon] {
        var salida = enteros(), y = Double(salida.count) * Self.altoEntero
        func anadir(_ id: String, _ c: Renglon.Cosa, _ alto: Double, _ aire: Double) { salida.append(Renglon(id: id, cosa: c, y: y, alto: alto)); y += alto + aire }
        for t in dia.tramos(ahora: momento) {
            switch t {
            case .parte(let p): anadir(t.id, .parte(p), 28, 6)
            case .hueco(_, let n): anadir(t.id, .hueco(n), 18, 6)
            case .elemento(let e):
                let tareas = e.bloque.flatMap { dia.tareas[$0] } ?? []
                let abre = abierto != nil && abierto == e.bloque && !tareas.isEmpty
                anadir(clave(e), .ficha(Plan.Puesto(elemento: e, rato: .init(0, 0), lapiz: false, tareas: tareas)), 56 + (abre ? Double(tareas.count) * 34 + 8 : 0), 6)
            }
        }
        return salida
    }

    private func enRejilla(_ p: Plan) -> [Renglon] {
        enteros() + p.puestos.map { let m = Planificador.marco($0, p, ancho: ancho); return Renglon(id: clave($0.elemento), cosa: .ficha($0), y: m.minY, alto: m.height) }
    }

    @ViewBuilder private func renglon(_ r: Renglon) -> some View {
        switch r.cosa {
        case .entero(let e):
            HStack(spacing: 8) {
                Circle().fill(Color(e.coleccion.tinte)).frame(width: 8, height: 8)
                Text(e.titulo).font(.system(size: 14, weight: .medium)).lineLimit(1)
                Text("Todo el día").font(.system(size: 13)).foregroundStyle(.secondary)
            }
            .frame(height: 18).detallable(modelo, e, .linea).padding(.leading, plan == nil ? 104 : Planificador.Medida.izquierda)
        case .parte(let p):
            HStack(spacing: 0) {
                Text(p.nombre).font(.system(size: 14, weight: .semibold)).frame(width: 104, alignment: .leading)
                Rectangle().fill(.quaternary).frame(height: 1)
                if let t = modelo.meteo.tiempo?.parte(p, de: dia.fecha) { TiempoParte(t: t, noche: p == .noche).padding(.leading, 12).transition(.opacity) }
            }
            .frame(height: r.alto)
        case .hueco(let n):
            Button { modelo.planificador.abrir() } label: { Text(Texto.libre(n)).font(.system(size: 13)).foregroundStyle(.secondary).frame(height: r.alto).contentShape(.rect) }
                .buttonStyle(.plain).padding(.leading, 116).help("Planificar el día")
        case .ficha(let p):
            FilaVista(modelo: modelo, p: p, plan: plan, ancho: ancho, alto: r.alto, enCurso: dia.ahora(momento)?.id == p.elemento.id,
                      abierta: plan == nil && abierto != nil && abierto == p.elemento.bloque) {
                guard let b = p.elemento.bloque else { return }
                withAnimation(.suave) { abierto = abierto == b ? nil : b }
            }
        }
    }
}

/// Las horas y la raya de ahora.
private struct HorasVista: View {
    let horas: ClosedRange<Int>
    let minuto: Int?

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(horas), id: \.self) { h in
                HStack(spacing: 0) {
                    Text("\(h % 24):00").font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary).frame(width: 52, alignment: .leading)
                    Rectangle().fill(.quaternary).frame(height: 1)
                }
                .frame(height: 16).offset(y: Double(h - horas.lowerBound) * Planificador.Medida.hora - 8)
            }
            if let minuto {
                HStack(spacing: 0) {
                    Text(String(format: "%d:%02d", minuto / 60, minuto % 60)).font(.system(size: 12, weight: .semibold)).monospacedDigit().foregroundStyle(.white)
                        .padding(.horizontal, 7).frame(height: 20).background(.tint, in: .capsule).frame(width: 52, alignment: .leading)
                    Rectangle().fill(.tint).frame(height: 2)
                }
                .offset(y: (Double(minuto) / 60 - Double(horas.lowerBound)) * Planificador.Medida.hora - 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Un evento, un recordatorio o un bloque. La misma ficha sirve para la línea del día y para la rejilla de planificar.
struct FilaVista: View {
    let modelo: Modelo
    let p: Plan.Puesto
    let plan: Plan?
    let ancho: Double
    let alto: Double
    let enCurso: Bool
    let abierta: Bool
    let abrir: () -> Void
    @State private var titulo = ""
    @FocusState private var dentro: Bool

    var body: some View {
        let planificador = modelo.planificador, e = p.elemento, color = Color(e.coleccion.tinte), en = plan != nil
        let lapiz = p.lapiz && !planificador.aceptando
        let m = plan.map { Planificador.marco(p, $0, ancho: ancho) } ?? CGRect(x: 104, y: 0, width: max(0, ancho - 104), height: alto)
        let baja = en && alto < 44, encima = planificador.destino == .sobre(p.id)
        ZStack(alignment: .topLeading) {
            reloj(e).opacity(en ? 0 : 1).accessibilityHidden(en)
            ficha(e, color, en, baja, planificador).frame(width: m.width, height: alto, alignment: .topLeading)
                .foregroundStyle(enCurso ? Color.ahoraTexto : .primary)
                .background { fondo(en, lapiz, encima) }
                .clipShape(.rect(cornerRadius: en ? 11 : 17))
                .contentShape(.rect)
                .nace(e.id, radio: 17)
                .overlay(alignment: .bottom) { if lapiz { asa(planificador) } }
                .scaleEffect(encima ? 1.012 : 1)
                .gota(planificador.latidos[p.id] ?? 0, x: 1.02, y: 1.02)
                .pointerStyle(lapiz ? .grabIdle : nil)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: Planificador.espacio) } action: { planificador.marcos[p.id] = $0 }
                .gesture(DragGesture(minimumDistance: 4, coordinateSpace: Planificador.espacio)
                    .onChanged { planificador.arrastrar(e, $0, desde: planificador.marcos[p.id] ?? .zero, enRejilla: true) }
                    .onEnded { _ in planificador.soltar() }, isEnabled: lapiz)
                .onTapGesture { if en { planificador.escribir(p.id) } else { modelo.detallar(e, .linea) } }
                .ancla(modelo, e, .linea)
                .contextMenu { if en { menu(planificador) } else { MenuElemento(modelo: modelo, e: e) } }
                .offset(x: m.minX)
            // El punto de color de la línea se estira y pasa a ser la barra de la ficha.
            punto(color, en, m.minX).opacity(lapiz ? 0 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading).frame(height: alto, alignment: .topLeading)
        .opacity(planificador.ocultos.contains(p.id) ? 0 : planificador.arrastre?.id == p.id ? 0.25 : 1)
        .accessibilityElement(children: e.tipo == .evento && e.videollamada == nil ? .combine : .contain)
        .accessibilityAction(named: "Ver detalles") { if !en { modelo.detallar(e, .linea) } }
    }

    private func reloj(_ e: Elemento) -> some View {
        VStack(alignment: .trailing, spacing: 0) {
            Text(e.inicio?.hora ?? "").font(.system(size: 14, weight: .semibold))
            if let fin = e.fin { Text(fin.hora).font(.system(size: 12)).foregroundStyle(.secondary) }
        }
        .monospacedDigit().frame(width: 64, height: 56, alignment: .trailing)
    }

    private func punto(_ color: Color, _ en: Bool, _ x: Double) -> some View {
        RoundedRectangle(cornerRadius: 6).fill(en ? color : Color.fondo).strokeBorder(color, lineWidth: en ? 2 : 3)
            .frame(width: en ? 4 : 12, height: en ? max(4, alto - 10) : 12)
            .offset(x: en ? x + 6 : 74, y: en ? 5 : 22)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func fondo(_ en: Bool, _ lapiz: Bool, _ encima: Bool) -> some View {
        let forma = RoundedRectangle(cornerRadius: en ? 11 : 17)
        return forma.fill(enCurso ? Color.ahora : en ? Color.fondo : Color.tarjeta)
            .overlay { forma.fill(Color.accentColor.opacity(encima ? 0.22 : lapiz ? 0.08 : 0)) }
            .overlay { forma.fill(Color.marca).opacity(en && !lapiz && !enCurso ? 1 : 0) }
            .overlay { forma.strokeBorder(.tint, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])).opacity(lapiz ? 1 : 0) }
            .shadow(color: .black.opacity(en ? 0 : 0.08), radius: 1.5, y: 1)
    }

    private func ficha(_ e: Elemento, _ color: Color, _ en: Bool, _ baja: Bool, _ planificador: Planificador) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 7) {
                        nombre(e, planificador).font(.system(size: en ? (alto < 26 ? 12.5 : 14) : 15.5, weight: .semibold)).layoutPriority(1)
                        // En una hora no cabe otra línea: lo que lleva dentro va al lado.
                        if baja, !p.tareas.isEmpty { Text(debajo(e, en)).font(.system(size: 12)).opacity(0.65).lineLimit(1).transition(.opacity) }
                    }
                    Text(debajo(e, en)).font(.system(size: en ? 12 : 13)).opacity(baja ? 0 : 0.65).lineLimit(1)
                }
                .padding(.top, en ? (baja ? max(0, (alto - (alto < 26 ? 16 : 18)) / 2) : 5) : 9)
                Spacer(minLength: 0)
                cola(e, color, en).frame(height: en ? (baja ? alto : 28) : 56).fixedSize(horizontal: true, vertical: false)
            }
            .padding(.leading, 18).padding(.trailing, 14)
            if abierta { lista.padding(.horizontal, 18).transition(.opacity) }
        }
    }

    private func nombre(_ e: Elemento, _ planificador: Planificador) -> some View {
        HStack(spacing: 7) {
            if e.tipo == .bloque { Image(systemName: "square.stack").font(.system(size: 12, weight: .semibold)).opacity(0.6).accessibilityLabel("Bloque") }
            if planificador.escribiendo == p.id {
                TextField("Nombre del bloque", text: $titulo).textFieldStyle(.plain).focused($dentro)
                    .onSubmit { planificador.renombrar(p.id, titulo) }
                    .onChange(of: dentro) { if !dentro { planificador.renombrar(p.id, titulo) } }
                    .onAppear { titulo = e.titulo; trasPintar { dentro = true } }
            } else {
                Text(e.titulo).lineLimit(1).tachado(e.hecho)
            }
        }
    }

    /// Lo de la derecha: unirse, la casilla o lo que dura.
    private func cola(_ e: Elemento, _ color: Color, _ en: Bool) -> some View {
        HStack(spacing: 10) {
            if !en, let u = e.videollamada { BotonUnirse(u: u, color: enCurso ? .ahoraTexto : .primary).transition(.opacity) }
            if !en, e.tipo == .recordatorio {
                Casilla(e, color: color) { modelo.completar(e) }.padding(.trailing, -5).transition(.opacity)
            } else if let n = minutos(e) {
                let tono = enCurso ? Color.ahoraTexto.opacity(0.17) : color.opacity(0.15)
                Rueda(Texto.duracion(n)).font(.system(size: 12, weight: .semibold))
                    .padding(.horizontal, en ? 0 : 10).frame(height: 24).background(tono.opacity(en ? 0 : 1), in: .capsule)
            }
            if !en, !p.tareas.isEmpty {
                Button(action: abrir) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).opacity(0.5).rotationEffect(.degrees(abierta ? 180 : 0)).frame(width: 26, height: 30).contentShape(.rect)
                }
                .buttonStyle(.plain).padding(.horizontal, -7).accessibilityLabel(abierta ? "Ocultar tareas" : "Ver tareas").transition(.opacity)
            }
        }
    }

    private var lista: some View {
        VStack(spacing: 0) {
            ForEach(p.tareas) { t in
                HStack(spacing: 5) {
                    Casilla(t, color: enCurso ? .ahoraTexto : Color(t.coleccion.tinte)) { modelo.completar(t) }.padding(.leading, -5)
                    Text(t.titulo).font(.system(size: 14, weight: .medium)).lineLimit(1).tachado(t.hecho)
                    Spacer(minLength: 0)
                }
                .frame(height: 34)
            }
        }
    }

    private func minutos(_ e: Elemento) -> Int? {
        if plan != nil { return p.rato.minutos }
        guard let a = e.inicio, let b = e.fin else { return nil }
        return Int(b.timeIntervalSince(a) / 60)
    }

    private func debajo(_ e: Elemento, _ en: Bool) -> String {
        if !p.tareas.isEmpty { return p.tareas.map(\.titulo).joined(separator: ", ") }
        if e.tipo == .bloque, en { return "Arrastra aquí varias tareas" }
        return [e.coleccion.nombreVisible, e.sitio?.nombre].compactMap { $0 }.joined(separator: " · ")
    }

    /// Para cambiar lo que dura.
    private func asa(_ planificador: Planificador) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3).fill(.tint).frame(width: 28, height: 5)
            .frame(maxWidth: .infinity).frame(height: 8, alignment: .bottom).contentShape(.rect)
            .pointerStyle(.frameResize(position: .bottom))
            .modifier(Estira(planificador: planificador, p: p))
            .accessibilityHidden(true)
    }

    private struct Estira: ViewModifier {
        let planificador: Planificador
        let p: Plan.Puesto
        @State private var antes: Plan.Rato?
        func body(content: Content) -> some View {
            content.gesture(DragGesture(minimumDistance: 1, coordinateSpace: Planificador.espacio)
                .onChanged { v in
                    let r = antes ?? p.rato
                    antes = r
                    planificador.estirar(p.id, desde: r, v.translation.height)
                }
                .onEnded { _ in antes = nil; planificador.dejarDeEstirar() })
        }
    }

    @ViewBuilder private func menu(_ planificador: Planificador) -> some View {
        if planificador.plan?.nuevos.contains(where: { $0.clave == p.id }) == true { Button("Cambiar el nombre") { planificador.escribir(p.id) } }
        ForEach(p.tareas.filter { planificador.plan?.dentro[$0.id] != nil }) { t in Button("Sacar «\(t.titulo)»") { planificador.sacar(t.id) } }
        if p.lapiz { Button(p.elemento.tipo == .bloque ? "Deshacer el bloque" : "Quitar la hora", role: .destructive) { planificador.sacar(p.id) } }
    }
}
