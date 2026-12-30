import Nucleo
import SwiftUI

/// Izquierda: fecha, «Ahora» y lo que no tiene hora. Derecha: la semana y la línea del día.
struct HoyVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.accessibilityReduceMotion) private var quieto

    var body: some View {
        TimelineView(.everyMinute) { reloj in
            let dia = modelo.dia
            HStack(alignment: .top, spacing: 36) {
                VStack(alignment: .leading, spacing: 24) {
                    FechaVista(fecha: modelo.fecha, sentido: modelo.sentidoDia).escalon(0)
                    if let actual = dia.ahora(reloj.date) {
                        AhoraVista(elemento: actual, momento: reloj.date)
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                            .escalon(1)
                    }
                    SinHoraVista(elementos: dia.sinHora, comienzo: dia.fecha)
                        .id(dia.fecha)
                        .transition(paso(26))
                        .escalon(2)
                    Rueda(dia.resumen(ahora: reloj.date), sentido: modelo.sentidoDia).foregroundStyle(.secondary)
                }
                .frame(width: 336)
                VStack(alignment: .leading, spacing: 18) {
                    SemanaVista().frame(maxWidth: .infinity, alignment: .trailing).escalon(1)
                    LineaVista(dia: dia, momento: reloj.date)
                        .id(dia.fecha)
                        .transition(paso(44))
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(.suave, value: modelo.dia.conHora)
        .animation(.suave, value: modelo.dia.sinHora)
        .task(id: modelo.fecha) { await modelo.cargarDia() }
    }

    /// Lo que llega entra por el lado al que se va; lo que sale se aparta antes y menos.
    private func paso(_ x: Double) -> AnyTransition {
        let s = Double(modelo.sentidoDia)
        return quieto ? .opacity : .asymmetric(insertion: .offset(x: x * s).combined(with: .opacity).animation(.suave.delay(0.05)),
                                               removal: .offset(x: -34 * s).combined(with: .opacity).animation(.easeOut(duration: 0.15)))
    }
}

struct FechaVista: View {
    let fecha: Date
    let sentido: Int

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
                Rueda(fecha.formatted(.dateTime.month(.wide).year()).primeraMayuscula, sentido: sentido).font(.system(size: 15)).foregroundStyle(.secondary)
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
            Text([elemento.lugar, elemento.coleccion.nombre].compactMap { $0 }.joined(separator: " · "))
                .font(.system(size: 13)).opacity(0.7).lineLimit(1)
            Capsule().fill(Color.ahoraTexto.opacity(0.22)).frame(height: 5)
                .overlay {
                    Capsule().fill(Color.ahoraTexto)
                        .scaleEffect(x: min(1, max(0, momento.timeIntervalSince(inicio) / total)), anchor: .leading)
                }
                .clipShape(.capsule)
                .padding(.vertical, 10)
                .accessibilityHidden(true)
            Text("Quedan \(Texto.duracion(max(0, Int((fin.timeIntervalSince(momento) / 60).rounded(.up)))))")
                .font(.system(size: 15, weight: .semibold))
        }
        .padding(.horizontal, 20).padding(.vertical, 17)
        .foregroundStyle(Color.ahoraTexto)
        .background(Color.ahora, in: .rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
    }
}

struct SinHoraVista: View {
    let elementos: [Elemento]
    let comienzo: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sin hora").font(.system(size: 17, weight: .semibold))
            if elementos.isEmpty {
                Text("Nada pendiente sin hora.").foregroundStyle(.secondary).padding(.vertical, 8)
            }
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(elementos) { e in
                        HStack(spacing: 11) {
                            MarcaVista(elemento: e)
                            Text(e.titulo).font(.system(size: 15, weight: .medium)).strikethrough(e.hecho)
                                .foregroundStyle(e.hecho ? .secondary : .primary).lineLimit(1)
                            Spacer(minLength: 8)
                            Text(detalle(e)).font(.system(size: 13)).foregroundStyle(.secondary)
                        }
                        .frame(height: 44)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .scrollIndicators(.never)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func detalle(_ e: Elemento) -> String {
        guard let i = e.inicio, i < comienzo else { return e.coleccion.nombre }
        return i.formatted(.dateTime.day().month(.abbreviated))
    }
}

/// La casilla solo informa: completar llega en la fase 3.
struct MarcaVista: View {
    let elemento: Elemento

    var body: some View {
        let color = Color(elemento.coleccion.tinte)
        RoundedRectangle(cornerRadius: 7)
            .fill(elemento.hecho ? color : .clear)
            .strokeBorder(color, lineWidth: 1.5)
            .overlay {
                if elemento.hecho { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white) }
            }
            .frame(width: 21, height: 21)
            .accessibilityLabel(elemento.hecho ? "Completado" : "Pendiente")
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

struct LineaVista: View {
    let dia: Dia
    let momento: Date

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(dia.todoElDia) { e in
                    HStack(spacing: 8) {
                        Circle().fill(Color(e.coleccion.tinte)).frame(width: 8, height: 8)
                        Text(e.titulo).font(.system(size: 14, weight: .medium))
                        Text("Todo el día").font(.system(size: 13)).foregroundStyle(.secondary)
                    }
                    .padding(.leading, 104)
                }
                if dia.conHora.isEmpty {
                    Text("Nada con hora. Un día entero para ti.").foregroundStyle(.secondary).padding(.vertical, 20)
                }
                ForEach(Array(dia.tramos(ahora: momento).enumerated()), id: \.element.id) { i, tramo in
                    Group { switch tramo {
                    case .parte(let p):
                        HStack(spacing: 0) {
                            Text(p.nombre).font(.system(size: 14, weight: .semibold)).frame(width: 104, alignment: .leading)
                            Rectangle().fill(.quaternary).frame(height: 1)
                        }
                        .frame(height: 28)
                    case .hueco(_, let minutos):
                        Text(Texto.libre(minutos)).font(.system(size: 13)).foregroundStyle(.secondary).padding(.leading, 116)
                    case .elemento(let e):
                        FilaVista(elemento: e, enCurso: dia.ahora(momento)?.id == e.id)
                    } }
                    .escalon(i + 2)
                }
            }
            .backgroundPreferenceValue(PuntosClave.self) { puntos in
                GeometryReader { g in
                    let y = puntos.map { g[$0].y }
                    if let a = y.min(), let b = y.max(), b > a {
                        Capsule().fill(.quaternary).frame(width: 2, height: b - a).offset(x: 79, y: a)
                    }
                }
                .accessibilityHidden(true)
            }
            .padding(.vertical, 6).padding(.horizontal, 2)
        }
        .scrollIndicators(.never)
    }
}

/// Dónde queda cada punto de color, para unirlos con una línea.
struct PuntosClave: PreferenceKey {
    static var defaultValue: [Anchor<CGPoint>] { [] }
    static func reduce(value: inout [Anchor<CGPoint>], nextValue: () -> [Anchor<CGPoint>]) { value += nextValue() }
}

struct FilaVista: View {
    let elemento: Elemento
    let enCurso: Bool

    var body: some View {
        let color = Color(elemento.coleccion.tinte)
        HStack(spacing: 0) {
            VStack(alignment: .trailing, spacing: 0) {
                Text(elemento.inicio?.hora ?? "").font(.system(size: 14, weight: .semibold))
                if let fin = elemento.fin { Text(fin.hora).font(.system(size: 12)).foregroundStyle(.secondary) }
            }
            .monospacedDigit().frame(width: 64, alignment: .trailing)
            Circle().fill(Color.fondo).strokeBorder(color, lineWidth: 3).frame(width: 12, height: 12)
                .anchorPreference(key: PuntosClave.self, value: .center) { [$0] }
                .frame(width: 32)
                .accessibilityHidden(true)
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(elemento.titulo).font(.system(size: 15.5, weight: .semibold)).strikethrough(elemento.hecho).lineLimit(1)
                    Text([elemento.coleccion.nombre, elemento.lugar].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 13)).opacity(0.65).lineLimit(1)
                }
                Spacer(minLength: 8)
                if elemento.tipo == .recordatorio {
                    MarcaVista(elemento: elemento)
                } else if let i = elemento.inicio, let f = elemento.fin {
                    Text(Texto.duracion(Int(f.timeIntervalSince(i) / 60)))
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10).frame(height: 24)
                        .background(enCurso ? Color.ahoraTexto.opacity(0.17) : color.opacity(0.15), in: .capsule)
                }
            }
            .padding(.leading, 18).padding(.trailing, 14)
            .frame(height: 56)
            .foregroundStyle(enCurso ? Color.ahoraTexto : .primary)
            .background(enCurso ? Color.ahora : Color.tarjeta, in: .rect(cornerRadius: 17))
            .shadow(color: .black.opacity(0.08), radius: 1.5, y: 1)
            .padding(.leading, 8)
        }
        .accessibilityElement(children: .combine)
    }
}
