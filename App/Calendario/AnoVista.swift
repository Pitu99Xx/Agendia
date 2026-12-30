import Nucleo
import SwiftUI

extension Almanaque {
    func fechaInicial(_ ano: Int) -> Int { numero(calendario.date(from: DateComponents(year: ano, month: 1, day: 1))!) }
    func fechaFinal(_ ano: Int) -> Int { fechaInicial(ano + 1) - 1 }
}

/// Dónde está cada mes en la vista de año.
struct MedidasAno {
    static let panel = 220.0
    let tamano: CGSize
    var conPanel: Bool { tamano.width > 860 }
    private var ancho: Double { conPanel ? tamano.width - Self.panel - 32 : tamano.width }
    var celda: CGSize { CGSize(width: (ancho - 3 * 28) / 4, height: (tamano.height - 2 * 14) / 3) }

    func marco(_ mes: Int) -> CGRect {
        CGRect(x: Double((mes - 1) % 4) * (celda.width + 28), y: Double((mes - 1) / 4) * (celda.height + 14), width: celda.width, height: celda.height)
    }
    static let titulo = 30.0
    var fila: Double { min(27, (celda.height - Self.titulo) / 6) }

    func dia(_ p: CGPoint, ano: Int) -> Int? {
        let alm = Almanaque.actual
        guard let m = (1...12).first(where: { marco($0).contains(p) }) else { return nil }
        let r = marco(m), y = p.y - r.minY - Self.titulo
        guard y >= 0 else { return nil }
        let mes = alm.mes(de: alm.numero(alm.calendario.date(from: DateComponents(year: ano, month: m, day: 1))!))
        let d = mes.inicio + Int(y / fila) * 7 + min(6, Int((p.x - r.minX) / (r.width / 7)))
        return mes.dias.contains(d) ? d : nil
    }
}

/// El mes se encoge hasta su sitio entre los doce y, al salir, crece desde ahí.
struct TrasElAno: ViewModifier {
    let agenda: Agenda
    let tamano: CGSize
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        let si = agenda.camara.modo == .ano, r = MedidasAno(tamano: tamano).marco(agenda.camara.mes.mes)
        content
            .scaleEffect(si && !quieto ? CGSize(width: r.width / max(tamano.width, 1), height: r.height / max(tamano.height, 1)) : CGSize(width: 1, height: 1), anchor: .topLeading)
            .offset(si && !quieto ? CGSize(width: r.minX, height: r.minY) : .zero)
            .animation(.easeOut(duration: si ? 0.2 : 0.26)) { $0.opacity(si ? 0 : 1) }
            .allowsHitTesting(!si).accessibilityHidden(si)
    }
}

struct AnoVista: View {
    let agenda: Agenda
    let periodos: Periodos
    let tamano: CGSize
    @State private var pintado: ClosedRange<Int>?
    @State private var puntero = CGPoint.zero
    @State private var senalado: Int?
    @State private var enLista: UUID?
    @State private var ficha: Periodo?
    @State private var lugar = CGRect.zero
    @State private var esNuevo = false
    /// Nace encogido y se abre en la siguiente vuelta.
    @State private var puesto = false
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        let m = MedidasAno(tamano: tamano), si = puesto && agenda.camara.modo == .ano, ano = agenda.camara.mes.ano, s = quieto ? 0 : Double(agenda.sentido)
        ZStack(alignment: .topLeading) {
            meses(m, si, ano)
                .id(ano)
                .transition(.asymmetric(insertion: .offset(x: 60 * s).combined(with: .opacity),
                                        removal: .offset(x: -50 * s).combined(with: .opacity).animation(.easeOut(duration: 0.17))))
            if m.conPanel {
                PeriodosPanel(lista: delAno(ano), senalado: hot, enLista: $enLista) { p in editar(p, junto: marco(p, m, ano)) }
                    .frame(width: MedidasAno.panel, height: tamano.height, alignment: .top)
                    .offset(x: tamano.width - MedidasAno.panel + (si || quieto ? 0 : 40))
                    .opacity(si ? 1 : 0)
            }
            if let r = pintado { rotulo(r) }
            if let p = ficha { capaFicha(p) }
        }
        .frame(width: tamano.width, height: tamano.height, alignment: .topLeading)
        .allowsHitTesting(si).accessibilityHidden(!si)
        .onAppear { puesto = true }
        .onChange(of: si) { if !si { cerrar() } }
        .onChange(of: ano) { cerrar() }
        .onChange(of: agenda.cierra) { cerrar() }
    }

    private func delAno(_ ano: Int) -> [Periodo] {
        let alm = Almanaque.actual, dias = alm.fechaInicial(ano)...alm.fechaFinal(ano)
        return periodos.lista.filter { $0.dias.overlaps(dias) }
    }

    private var hot: UUID? { enLista ?? senalado.flatMap { d in periodo(en: d)?.id } }
    /// El que se pinta encima es el último.
    private func periodo(en d: Int) -> Periodo? { periodos.lista.last { $0.dias.contains(d) } }

    // MARK: Meses

    private func meses(_ m: MedidasAno, _ si: Bool, _ ano: Int) -> some View {
        let origen = agenda.camara.mes.mes, o = m.marco(origen), alm = Almanaque.actual, hoy = Almanaque.hoy
        var lista = delAno(ano).map { $0.id == ficha?.id ? ficha! : $0 }
        if let ficha, esNuevo { lista.append(ficha) }
        if let pintado { lista.append(Periodo(desde: pintado.lowerBound, hasta: pintado.upperBound, color: colorNuevo)) }
        return ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect)
                .gesture(pintar(m, ano))
                .onContinuousHover { f in
                    let d = if case .active(let p) = f { m.dia(p, ano: ano) } else { Int?.none }
                    if d != senalado { senalado = d }
                }
            ForEach(1...12, id: \.self) { n in
                let r = m.marco(n), mes = alm.mes(de: alm.numero(alm.calendario.date(from: DateComponents(year: ano, month: n, day: 1))!))
                let dx = r.minX - o.minX, dy = r.minY - o.minY, lejos = (dx * dx + dy * dy).squareRoot()
                MesPequeno(mes: mes, periodos: lista, hot: hot, senalado: senalado.flatMap { mes.dias.contains($0) ? $0 : nil }, hoy: mes.dias.contains(hoy) ? hoy : nil, fila: m.fila) { agenda.abrir(mes.dias.contains(hoy) ? hoy : mes.primero, en: .mes) }
                    .frame(width: r.width, height: r.height, alignment: .top)
                    // El elegido crece desde el tamaño del calendario; los demás se abren a su alrededor, sin escala: redibujarla en cada fotograma se nota.
                    .scaleEffect(si || quieto ? CGSize(width: 1, height: 1) : n == origen ? CGSize(width: tamano.width / max(r.width, 1), height: tamano.height / max(r.height, 1)) : CGSize(width: 1, height: 1), anchor: .topLeading)
                    .offset(x: r.minX + (si || quieto ? 0 : n == origen ? -r.minX : dx * 0.35), y: r.minY + (si || quieto ? 0 : n == origen ? -r.minY : dy * 0.35))
                    .opacity(si ? 1 : 0)
                    .animation(quieto ? .easeOut(duration: 0.14) : .amplio.delay(si && n != origen ? 0.04 + lejos * 0.00005 : 0), value: si)
            }
        }
        .coordinateSpace(.named("ano"))
    }

    private func rotulo(_ r: ClosedRange<Int>) -> some View {
        Text(Self.texto(r)).font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(Color.ahoraTexto)
            .padding(.horizontal, 14).frame(height: 30).background(Color.ahora, in: .capsule).fixedSize()
            .offset(x: min(puntero.x + 14, tamano.width - 170), y: max(0, puntero.y - 42))
            .animation(.vivo, value: puntero)
            .transition(.scale(scale: 0.9).combined(with: .opacity))
            .allowsHitTesting(false)
    }

    static func texto(_ r: ClosedRange<Int>) -> String {
        let f = { (d: Int) in Almanaque.actual.fecha(d).formatted(.dateTime.day().month(.abbreviated)) }
        return r.count == 1 ? f(r.lowerBound) : "\(f(r.lowerBound)) – \(f(r.upperBound)) · \(r.count) días"
    }

    // MARK: Pintar

    private var colorNuevo: Int { ((periodos.lista.map(\.color).last ?? -1) + 1) % Periodo.paleta.count }

    private func pintar(_ m: MedidasAno, _ ano: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("ano"))
            .onChanged { v in
                guard ficha == nil, let a = m.dia(v.startLocation, ano: ano) else { return }
                guard pintado != nil || hypot(v.translation.width, v.translation.height) > 6 else { return }
                puntero = v.location
                guard let b = m.dia(v.location, ano: ano) else { return }
                let r = min(a, b)...max(a, b)
                if r != pintado { withAnimation(.vivo) { pintado = r } }
            }
            .onEnded { v in
                if let r = pintado {
                    withAnimation(.vivo) { pintado = nil }
                    esNuevo = true
                    abrir(Periodo(desde: r.lowerBound, hasta: r.upperBound, color: colorNuevo), junto: CGRect(origin: v.location, size: .zero))
                } else if let d = m.dia(v.location, ano: ano), hypot(v.translation.width, v.translation.height) < 5 {
                    if let p = periodo(en: d) { editar(p, junto: CGRect(origin: v.location, size: .zero)) } else { agenda.abrir(d, en: .dia) }
                }
            }
    }

    // MARK: Ficha del periodo

    private func marco(_ p: Periodo, _ m: MedidasAno, _ ano: Int) -> CGRect {
        let alm = Almanaque.actual, d = min(max(p.hasta, alm.fechaInicial(ano)), alm.fechaFinal(ano))
        return m.marco(alm.mes(de: d).mes)
    }

    private func editar(_ p: Periodo, junto r: CGRect) { esNuevo = false; abrir(p, junto: r) }
    private func abrir(_ p: Periodo, junto r: CGRect) {
        lugar = r
        withAnimation(.suave) { ficha = p }
    }

    /// Cerrar guarda.
    private func cerrar() {
        guard var p = ficha else { return }
        p.nombre = p.nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        if p.nombre.isEmpty { p.nombre = "Sin nombre" }
        withAnimation(.suave) {
            if esNuevo || periodos.lista.contains(where: { $0.id == p.id && $0 != p }) { periodos.guardar(p) }
            ficha = nil; esNuevo = false
        }
    }

    private func capaFicha(_ p: Periodo) -> some View {
        let ancho = 264.0, alto = 176.0
        let x = lugar.maxX + 14 + ancho < tamano.width ? lugar.maxX + 14 : max(0, lugar.minX - 14 - ancho), y = min(max(0, lugar.minY - 20), tamano.height - alto - 8)
        return ZStack(alignment: .topLeading) {
            Color.clear.contentShape(.rect).onTapGesture { cerrar() }
            PeriodoFicha(periodo: Binding(get: { ficha ?? p }, set: { if ficha != nil { ficha = $0 } }), nuevo: esNuevo, cerrar: cerrar) {
                let era = p, nuevo = esNuevo
                withAnimation(.suave) {
                    if !nuevo { periodos.borrar(era) }
                    ficha = nil; esNuevo = false
                }
                if !nuevo { agenda.avisar("Periodo eliminado") { [periodos] in periodos.guardar(era) } }
            }
            .frame(width: ancho)
            .offset(x: x, y: y)
        }
        .transition(.scale(scale: 0.92, anchor: UnitPoint(x: lugar.midX / max(tamano.width, 1), y: lugar.midY / max(tamano.height, 1))).combined(with: .opacity))
    }
}

/// Un mes de los doce. Se dibuja de una vez para que crecer y encoger no cueste.
private struct MesPequeno: View {
    let mes: Mes
    let periodos: [Periodo]
    let hot: UUID?
    let senalado: Int?
    let hoy: Int?
    let fila: Double
    let abrir: () -> Void
    @State private var encima = false
    @Environment(\.colorScheme) private var tema

    var body: some View {
        let alm = Almanaque.actual, nombre = alm.fecha(mes.primero).formatted(.dateTime.month(.wide)).primeraMayuscula
        VStack(alignment: .leading, spacing: 0) {
            Button(action: abrir) {
                Text(nombre).font(.system(size: 15, weight: .bold)).foregroundStyle(encima || hoy != nil ? Color.accentColor : .primary)
                    .padding(.horizontal, 6).frame(height: MedidasAno.titulo - 4).contentShape(.rect)
            }
            .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
            .padding(.bottom, 4)
            Canvas { c, t in
                let w = t.width / 7
                let caja = { (d: Int) in CGRect(x: Double((d - mes.inicio) % 7) * w, y: Double((d - mes.inicio) / 7) * fila, width: w, height: fila) }
                for p in periodos where p.dias.overlaps(mes.dias) {
                    let a = max(p.desde, mes.primero), b = min(p.hasta, mes.ultimo)
                    for s in stride(from: mes.inicio, through: mes.ultimo, by: 7) where s <= b && s + 6 >= a {
                        let i = max(a, s), f = min(b, s + 6)
                        let r = caja(i).union(caja(f)).insetBy(dx: 0, dy: 1)
                        // Solo se redondea donde de verdad empieza y termina.
                        let izq = i == p.desde ? 8.0 : 0, der = f == p.hasta ? 8.0 : 0
                        let forma = UnevenRoundedRectangle(topLeadingRadius: izq, bottomLeadingRadius: izq, bottomTrailingRadius: der, topTrailingRadius: der).path(in: r)
                        c.fill(forma, with: .color(Color(p.tinte).opacity(p.id == hot ? 0.58 : tema == .dark ? 0.5 : 0.26)))
                    }
                }
                if let s = senalado, s != hoy, !periodos.contains(where: { $0.dias.contains(s) }) {
                    c.fill(RoundedRectangle(cornerRadius: 8).path(in: caja(s).insetBy(dx: 1, dy: 1)), with: .color(.marca))
                }
                for d in mes.dias {
                    let r = caja(d), es = d == hoy, dentro = periodos.contains { $0.dias.contains(d) }
                    if es { c.fill(Path(ellipseIn: CGRect(x: r.midX - 12, y: r.midY - 12, width: 24, height: 24)), with: .color(.accentColor)) }
                    let finde = Almanaque.diaDeSemana(d) > 4
                    c.draw(Text("\(d - mes.primero + 1)").font(.system(size: 12, weight: es ? .bold : dentro ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(es ? .white : finde && !dentro ? .secondary : .primary), at: CGPoint(x: r.midX, y: r.midY))
                }
            }
            .allowsHitTesting(false)
            .accessibilityLabel(resumen(nombre))
        }
    }

    private func resumen(_ nombre: String) -> String {
        let n = periodos.filter { $0.dias.overlaps(mes.dias) }.map(\.nombre)
        return n.isEmpty ? nombre : "\(nombre): \(n.joined(separator: ", "))"
    }
}

private struct PeriodosPanel: View {
    let lista: [Periodo]
    let senalado: UUID?
    @Binding var enLista: UUID?
    let abrir: (Periodo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Periodos").font(.system(size: 15, weight: .bold)).padding(.horizontal, 10).frame(height: 26).padding(.bottom, 4)
            if lista.isEmpty {
                Text("Pinta vacaciones, exámenes o viajes arrastrando sobre los días. Solo se ven aquí, no en tus calendarios.")
                    .font(.system(size: 13)).foregroundStyle(.secondary).padding(.horizontal, 10).fixedSize(horizontal: false, vertical: true)
            }
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(lista) { p in
                        Button { abrir(p) } label: {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Circle().fill(Color(p.tinte)).frame(width: 9, height: 9)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(p.nombre).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                                    Text(AnoVista.texto(p.dias)).font(.system(size: 12)).foregroundStyle(.secondary).monospacedDigit()
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(Color.marca.opacity(senalado == p.id ? 1 : 0), in: .rect(cornerRadius: 12)).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .onHover { dentro in if dentro { enLista = p.id } else if enLista == p.id { enLista = nil } }
                        .transition(.offset(y: 8).combined(with: .opacity))
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .animation(.easeOut(duration: 0.15), value: senalado)
    }
}

private struct PeriodoFicha: View {
    @Binding var periodo: Periodo
    let nuevo: Bool
    let cerrar: () -> Void
    let eliminar: () -> Void
    @FocusState private var enNombre: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TextField("Nombre del periodo", text: $periodo.nombre).textFieldStyle(.plain).font(.system(size: 17, weight: .bold)).focused($enNombre).onSubmit(cerrar)
            Text(AnoVista.texto(periodo.dias)).font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 3)
            HStack(spacing: 10) {
                ForEach(Periodo.paleta.indices, id: \.self) { i in
                    let c = Color(Periodo.paleta[i])
                    Button { withAnimation(.vivo) { periodo.color = i } } label: {
                        Circle().fill(c).frame(width: 21, height: 21).overlay { Circle().strokeBorder(c, lineWidth: 2).padding(-4).opacity(periodo.color == i ? 1 : 0).scaleEffect(periodo.color == i ? 1 : 0.7) }
                    }
                    .buttonStyle(.plain).accessibilityLabel("Color \(i + 1)").accessibilityAddTraits(periodo.color == i ? .isSelected : [])
                }
            }
            .padding(.top, 16).padding(.horizontal, 4)
            HStack {
                Button(nuevo ? "Descartar" : "Eliminar", action: eliminar).buttonStyle(nuevo ? .accion : .peligro)
                Spacer()
                Button("Listo", action: cerrar).buttonStyle(.principal)
            }
            .padding(.top, 16)
        }
        .padding(16)
        .background(Color.tarjeta.opacity(0.55), in: .rect(cornerRadius: 22))
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
        .shadow(color: .black.opacity(0.16), radius: 26, y: 14)
        .onAppear { enNombre = nuevo }
    }
}
