import SwiftUI

/// Coloca una cosa detrás de otra y salta de línea cuando no caben.
struct Flujo: Layout {
    var hueco = 6.0

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let r = colocar(proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? r.map(\.maxX).max() ?? 0, height: r.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (s, r) in zip(subviews, colocar(b.width, subviews)) { s.place(at: CGPoint(x: b.minX + r.minX, y: b.minY + r.minY), proposal: ProposedViewSize(r.size)) }
    }

    private func colocar(_ ancho: Double, _ subviews: Subviews) -> [CGRect] {
        var x = 0.0, y = 0.0, linea = 0.0
        return subviews.map { s in
            var t = s.sizeThatFits(.unspecified)
            if t.width > ancho { t = s.sizeThatFits(ProposedViewSize(width: ancho, height: nil)) }
            if x > 0, x + t.width > ancho { x = 0; y += linea + hueco; linea = 0 }
            defer { x += t.width + hueco; linea = max(linea, t.height) }
            return CGRect(origin: CGPoint(x: x, y: y), size: t)
        }
    }
}

/// Una opción que se enciende y se apaga.
struct Pildora: View {
    let texto: String
    let puesta: Bool
    var alto = 30.0
    let pulsar: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: pulsar) {
            Text(texto).font(.system(size: 13, weight: .medium)).lineLimit(1)
                .foregroundStyle(puesta ? Color.ahoraTexto : .primary)
                .padding(.horizontal, 12).frame(height: alto)
                .background { Capsule().fill(Color.marca.opacity(encima ? 1 : 0.75)); Capsule().fill(Color.ahora).opacity(puesta ? 1 : 0).scaleEffect(puesta ? 1 : 0.86) }
                .contentShape(.capsule)
        }
        .buttonStyle(Hundido()).onHover { encima = $0 }
        .animation(.vivo, value: puesta).animation(.easeOut(duration: 0.15), value: encima)
        .accessibilityAddTraits(puesta ? .isSelected : [])
    }
}

/// Una caja de la ficha con título.
struct Caja<C: View>: View {
    var icono: String?
    let titulo: String
    @ViewBuilder let contenido: C

    var body: some View {
        VStack(alignment: .leading, spacing: icono == nil ? 4 : 10) {
            if let icono {
                HStack(spacing: 11) {
                    Image(systemName: icono).font(.system(size: 14)).frame(width: 18)
                    Text(titulo).font(.system(size: 13.5))
                }
                .foregroundStyle(.secondary)
            } else {
                Text(titulo).font(.system(size: 13.5, weight: .semibold))
            }
            contenido
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, icono == nil ? 14 : 13).padding(.vertical, 12)
        .background(Color.filaFicha, in: .rect(cornerRadius: icono == nil ? 16 : 14))
    }
}
