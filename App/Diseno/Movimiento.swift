import SwiftUI

/// Primero se pinta el punto de partida y, en la siguiente vuelta, se anima desde ahí.
@MainActor func trasPintar(_ accion: @escaping @MainActor () -> Void) {
    Task { await Task.yield(); accion() }
}

/// Un texto que cambia: el antiguo sale por un lado y el nuevo entra por el otro.
struct Rueda: View {
    let texto: String
    var sentido = 1
    @State private var antes = ""
    @State private var ahora = ""
    @State private var paso = 1.0
    @Environment(\.accessibilityReduceMotion) private var quieto

    init(_ texto: String, sentido: Int = 1) {
        self.texto = texto; self.sentido = sentido
        _ahora = State(initialValue: texto)
    }

    var body: some View {
        let s = quieto ? 0 : Double(sentido)
        Text(ahora).opacity(paso)
            .visualEffect { [paso] v, g in v.offset(y: g.size.height * 0.55 * s * (1 - paso)) }
            .overlay(alignment: .leading) {
                if paso < 1 {
                    Text(antes).fixedSize().opacity(1 - paso)
                        .visualEffect { [paso] v, g in v.offset(y: g.size.height * -0.45 * s * paso) }
                }
            }
            .accessibilityElement(children: .ignore).accessibilityLabel(texto)
            .onChange(of: texto) {
                antes = ahora; paso = 0
                // Lo que tiene al lado se recoloca a la vez, sin montarse encima.
                withAnimation(quieto ? nil : .vivo) { ahora = texto }
                trasPintar { withAnimation(quieto ? .easeOut(duration: 0.14) : .vivo) { paso = 1 } }
            }
    }
}

/// Las secciones no se crean ni se destruyen al cambiar: la que sale se aparta y la que llega ocupa su sitio.
struct Escena: ViewModifier {
    let activa: Bool
    let sentido: Int
    @State private var y = 0.0
    @State private var opacidad: Double
    @Environment(\.accessibilityReduceMotion) private var quieto

    init(activa: Bool, sentido: Int) {
        self.activa = activa; self.sentido = sentido
        _opacidad = State(initialValue: activa ? 1 : 0)
    }

    func body(content: Content) -> some View {
        content
            .offset(y: y).opacity(opacidad)
            .allowsHitTesting(activa).accessibilityHidden(!activa)
            .onChange(of: activa) {
                let s = Double(sentido)
                if quieto { return withAnimation(.easeOut(duration: 0.14)) { opacidad = activa ? 1 : 0 } }
                if activa {
                    y = 22 * s
                    trasPintar {
                        withAnimation(.suave.delay(0.06)) { y = 0 }
                        withAnimation(.easeOut(duration: 0.2).delay(0.06)) { opacidad = 1 }
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.13)) { opacidad = 0; y = -12 * s }
                }
            }
    }
}

/// Las filas llegan una detrás de otra cada vez que se entra en su sección.
struct Escalon: ViewModifier {
    let turno: Int
    @Environment(\.llegada) private var llegada
    @Environment(\.accessibilityReduceMotion) private var quieto
    @State private var y = 0.0

    func body(content: Content) -> some View {
        content.offset(y: y).onChange(of: llegada) {
            guard !quieto, turno < 14, llegada != 0 else { return }
            y = 14 * Double(llegada.signum())
            trasPintar { withAnimation(.suave.delay(0.07 + Double(turno) * 0.018)) { y = 0 } }
        }
    }
}

/// Aparece desde abajo, o desde donde se diga, por turnos: la primera vez que se ve y cada vez que cambia `vez`.
struct Aparece: ViewModifier {
    let turno: Int
    var espera = 0.0
    var escalon = 0.016
    var desde = CGSize(width: 0, height: 8)
    var vez = ""
    @State private var dentro = false
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        content.opacity(dentro ? 1 : 0).offset(dentro || quieto ? .zero : desde)
            .onAppear(perform: entrar)
            .onChange(of: vez) {
                var seco = Transaction()
                seco.disablesAnimations = true
                withTransaction(seco) { dentro = false }
                entrar()
            }
    }

    private func entrar() {
        trasPintar { withAnimation(quieto ? .easeOut(duration: 0.14) : .suave.delay(espera + Double(min(turno, 20)) * escalon)) { dentro = true } }
    }
}

extension EnvironmentValues {
    /// Cambia cada vez que se entra en la sección. El signo dice desde dónde.
    @Entry var llegada = 0
}

extension View {
    func escalon(_ turno: Int) -> some View { modifier(Escalon(turno: turno)) }
    func aparece(_ turno: Int, espera: Double = 0, escalon: Double = 0.016, desde: CGSize = CGSize(width: 0, height: 8), vez: String = "") -> some View {
        modifier(Aparece(turno: turno, espera: espera, escalon: escalon, desde: desde, vez: vez))
    }
    /// Se aplasta un instante al viajar, como una gota.
    func gota<V: Equatable>(_ valor: V, x: Double, y: Double) -> some View { modifier(Gota(valor: valor, pico: CGSize(width: x, height: y))) }
}

private struct Gota<V: Equatable>: ViewModifier {
    let valor: V
    let pico: CGSize
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGSize(width: 1, height: 1), trigger: valor) { [quieto] v, e in
            v.scaleEffect(quieto ? CGSize(width: 1, height: 1) : e)
        } keyframes: { _ in
            CubicKeyframe(pico, duration: 0.09)
            SpringKeyframe(CGSize(width: 1, height: 1), duration: 0.36, spring: Spring(response: 0.32, dampingRatio: 0.78))
        }
    }
}

/// Un «no» con la cabeza.
struct Temblor: ViewModifier {
    let veces: Int
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: veces) { [quieto] v, x in v.offset(x: quieto ? 0 : x) } keyframes: { _ in
            CubicKeyframe(-6, duration: 0.075)
            CubicKeyframe(5, duration: 0.075)
            CubicKeyframe(-3, duration: 0.075)
            CubicKeyframe(0, duration: 0.075)
        }
    }
}

/// El control de vistas: la marca se desliza hasta la opción elegida.
struct Segmentos<V: Hashable>: View {
    let opciones: [(valor: V, texto: String, ancho: Double)]
    @Binding var elegido: V
    /// Dentro de un panel no lleva cristal propio.
    var plano = false
    var alto = 30.0

    var body: some View {
        let i = opciones.firstIndex { $0.valor == elegido } ?? 0
        HStack(spacing: 0) {
            ForEach(opciones, id: \.valor) { o in
                Button { elegido = o.valor } label: {
                    Text(o.texto).font(.system(size: 13, weight: .semibold)).frame(width: o.ancho, height: alto)
                        .foregroundStyle(o.valor == elegido ? .primary : .secondary).contentShape(.capsule)
                }
                .buttonStyle(.plain).accessibilityAddTraits(o.valor == elegido ? .isSelected : [])
            }
        }
        .background(alignment: .leading) {
            Capsule().fill(Color.pulgar).shadow(color: .black.opacity(0.12), radius: 3, y: 1)
                .gota(elegido, x: 1.06, y: 0.9)
                .frame(width: opciones[i].ancho, height: alto)
                .offset(x: opciones[..<i].reduce(0) { $0 + $1.ancho })
                .animation(.vivo, value: elegido)
        }
        .padding(3)
        .background { if plano { Capsule().fill(Color.marca) } }
        .glassEffect(plano ? .identity : .regular, in: .capsule)
    }
}
