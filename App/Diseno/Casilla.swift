import Nucleo
import SwiftUI

/// La casilla se llena, la marca se dibuja y todo da un latido.
struct Casilla: View {
    let nombre: String
    let hecho: Bool
    let color: Color
    let tinta: Color
    let lado: Double
    let accion: () -> Void
    @State private var encima = false
    @Environment(\.accessibilityReduceMotion) private var quieto

    /// Con color, el de su lista; sin él, neutra.
    init(_ e: Elemento, color: Color? = nil, accion: @escaping () -> Void) {
        self.init(e.titulo, hecho: e.hecho, color: color, accion: accion)
    }

    init(_ nombre: String, hecho: Bool, color: Color? = nil, lado: Double = 21, accion: @escaping () -> Void) {
        self.nombre = nombre; self.hecho = hecho; self.lado = lado; self.accion = accion
        self.color = color ?? .ahora; tinta = color == nil ? .ahoraTexto : .white
        conColor = color != nil
    }
    private let conColor: Bool

    var body: some View {
        Button(action: accion) {
            let forma = RoundedRectangle(cornerRadius: lado * 0.35, style: .continuous)
            forma.fill(hecho ? color : .clear)
                .overlay { forma.strokeBorder(hecho || conColor || encima ? AnyShapeStyle(color) : AnyShapeStyle(.tertiary), lineWidth: 1.7) }
                .animation(.easeOut(duration: 0.18), value: hecho)
                .overlay {
                    Marca().trim(from: 0, to: hecho ? 1 : 0)
                        .stroke(tinta, style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round))
                        .frame(width: lado * 0.46, height: lado * 0.36)
                        .opacity(hecho ? 1 : 0)
                        .animation(hecho && !quieto ? .easeOut(duration: 0.26).delay(0.08) : .easeOut(duration: 0.1), value: hecho)
                }
                .frame(width: lado, height: lado)
                .keyframeAnimator(initialValue: 1.0, trigger: hecho) { [quieto, hecho] v, e in v.scaleEffect(quieto || !hecho ? 1 : e) } keyframes: { _ in
                    CubicKeyframe(1.2, duration: 0.1)
                    SpringKeyframe(1, duration: 0.36, spring: Spring(response: 0.32, dampingRatio: 0.78))
                }
                .frame(width: lado + 11, height: lado + 11).contentShape(.rect)
        }
        .buttonStyle(Hundido()).onHover { encima = $0 }
        .accessibilityLabel((hecho ? "Desmarcar: " : "Completar: ") + nombre)
    }

    private struct Marca: Shape {
        func path(in r: CGRect) -> Path {
            Path { p in
                p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.55))
                p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
                p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            }
        }
    }
}

/// Al pulsarlo se encoge un poco.
struct Hundido: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.scaleEffect(c.isPressed ? 0.86 : 1).animation(.vivo, value: c.isPressed)
    }
}

extension View {
    /// Se tacha de izquierda a derecha y se apaga.
    func tachado(_ si: Bool) -> some View { modifier(Tachado(si: si)) }
}

private struct Tachado: ViewModifier {
    let si: Bool
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        content.opacity(si ? 0.5 : 1)
            .overlay {
                Rectangle().frame(height: 1.5).scaleEffect(x: si ? 1 : 0, anchor: .leading).opacity(si ? 0.5 : 0).offset(y: 1)
                    .animation(quieto ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.34), value: si)
                    .accessibilityHidden(true)
            }
            .animation(.easeOut(duration: 0.3), value: si)
    }
}
