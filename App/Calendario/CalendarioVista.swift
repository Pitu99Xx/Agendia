import Nucleo
import SwiftUI

struct CalendarioVista: View {
    @Bindable var agenda: Agenda
    let periodos: Periodos
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        VStack(spacing: 14) {
            cabecera.escalon(0)
            GeometryReader { g in
                ZStack(alignment: .topLeading) {
                    let m = Medidas(tamano: g.size, camara: agenda.ancla, altura: agenda.alturaMes)
                    LienzoVista(agenda: agenda, medidas: m).equatable()
                        // Al saltar lejos entra una hoja nueva por el lado al que se va.
                        .id(agenda.hoja)
                        .transition(quieto ? .opacity : .asymmetric(insertion: .offset(x: 70 * Double(agenda.sentido)).combined(with: .opacity),
                                                                    removal: .offset(x: -70 * Double(agenda.sentido)).combined(with: .opacity)))
                        .modifier(TrasElAno(agenda: agenda, tamano: g.size))
                    if agenda.conAno { AnoVista(agenda: agenda, periodos: periodos, tamano: g.size).transition(.identity) }
                }
                .onChange(of: m0(g.size), initial: true) { _, nuevo in agenda.desliz.columna = nuevo }
                .onChange(of: agenda.camara.modo, initial: true) { _, nuevo in agenda.desliz.modo = nuevo }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { agenda.desliz.zona = $0 }
            .escalon(2)
        }
        .padding(.horizontal, 28).padding(.top, 10)
        .overlayPreferenceValue(AnclaFicha.self) { ancla in
            GeometryReader { g in FichaCapa(agenda: agenda, origen: ancla.map { g[$0] }, sitio: g.size) }
        }
        .overlay(alignment: .bottom) { AvisoVista(agenda: agenda).padding(.bottom, 24) }
        .confirmationDialog(agenda.pregunta?.titulo ?? "", isPresented: Binding(get: { agenda.pregunta != nil }, set: { if !$0 { agenda.pregunta = nil } }),
                            presenting: agenda.pregunta) { p in
            ForEach(p.opciones) { o in Button(o.texto, role: o.destruye ? .destructive : nil, action: o.accion) }
            Button("Cancelar", role: .cancel) { agenda.cancelarPregunta() }
        } message: { Text($0.detalle) }
        .onAppear { agenda.recargar(); agenda.desliz.quieto = quieto }
        .onChange(of: quieto) { agenda.desliz.quieto = quieto }
    }

    private func m0(_ t: CGSize) -> Double { Medidas(tamano: t, camara: agenda.ancla, altura: 0).columna }

    private var cabecera: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Rueda(titulo, sentido: agenda.sentido).font(.system(size: 28, weight: .bold)).tracking(-0.7)
                Rueda(subtitulo, sentido: agenda.sentido).font(.system(size: 14)).foregroundStyle(.secondary)
            }
            Spacer()
            Segmentos(opciones: [(.dia, "Día", 54), (.semana, "Semana", 78), (.mes, "Mes", 54), (.ano, "Año", 54)],
                      elegido: Binding(get: { agenda.camara.modo }, set: { agenda.ver($0) }))
            HStack(spacing: 0) {
                flecha("chevron.left", "Anterior", -1)
                Button { agenda.ir(a: Almanaque.hoy) } label: {
                    Text("Hoy").font(.system(size: 13, weight: .semibold)).padding(.horizontal, 8).frame(height: 30).contentShape(.rect)
                }
                .buttonStyle(.plain).help("⌘T")
                flecha("chevron.right", "Siguiente", 1)
            }
            .padding(3).glassEffect(.regular, in: .capsule)
        }
        .frame(height: 52)
    }

    private func flecha(_ icono: String, _ nombre: String, _ n: Int) -> some View {
        Button { agenda.avanzar(n) } label: {
            Image(systemName: icono).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).frame(width: 34, height: 30).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(nombre)
    }

    // MARK: Título

    private var titulo: String {
        let c = agenda.camara, alm = Almanaque.actual
        switch c.modo {
        case .dia: return alm.fecha(c.elegido + agenda.asomo).formatted(.dateTime.weekday(.wide).day()).primeraMayuscula
        // Una semana entre dos meses es del que tiene más días.
        case .semana: return alm.fecha(c.primero + agenda.asomo + 3).formatted(.dateTime.month(.wide).year()).primeraMayuscula
        case .mes: return alm.fecha(c.elegido).formatted(.dateTime.month(.wide)).primeraMayuscula
        case .ano: return String(c.mes.ano)
        }
    }

    private var subtitulo: String {
        let c = agenda.camara, alm = Almanaque.actual
        switch c.modo {
        case .dia: return alm.fecha(c.elegido + agenda.asomo).formatted(.dateTime.month(.wide).year()).primeraMayuscula
        case .semana:
            let a = c.primero + agenda.asomo
            if alm.comienzoSemana(a) == a { return "Semana \(alm.calendario.component(.weekOfYear, from: alm.fecha(a)))" }
            return [a, a + 6].map { alm.fecha($0).formatted(.dateTime.day().month(.abbreviated)) }.joined(separator: " – ")
        case .mes: return String(c.mes.ano)
        case .ano:
            let n = periodos.lista.count { $0.desde <= alm.fechaFinal(c.mes.ano) && $0.hasta >= alm.fechaInicial(c.mes.ano) }
            return n == 0 ? "Arrastra sobre los días para pintar un periodo" : n == 1 ? "1 periodo" : "\(n) periodos"
        }
    }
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
