import AppKit
import Nucleo
import SwiftUI

/// Notas y enlaces en un solo sitio. Crece con lo que se escribe, y los enlaces que lleva salen debajo para abrirlos.
struct NotasCaja: View {
    @Binding var texto: String
    var enlaces: [URL] = []
    var editable = true
    @State private var alto = 0.0
    private static let lineas = 10

    var body: some View {
        Caja(titulo: "Notas o URL") {
            // Un campo normal no deja pasar de línea con Intro: es un editor, con la altura del mismo texto invisible.
            Text(texto.isEmpty ? "Añadir" : texto.last == "\n" ? texto + " " : texto).lineLimit(1...Self.lineas)
                .frame(maxWidth: .infinity, alignment: .leading)
                .foregroundStyle(.secondary).opacity(texto.isEmpty ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
                .onGeometryChange(for: Double.self) { $0.size.height } action: { alto = $0 }
                .overlay {
                    TextEditor(text: editable ? $texto : .constant(texto)).scrollContentBackground(.hidden).scrollIndicators(.never)
                        .scrollDisabled(alto < 16 * Double(Self.lineas - 1)).padding(.horizontal, -5)
                        .accessibilityLabel("Notas o URL")
                }
                .font(.system(size: 13.5)).padding(.vertical, 2)
            ForEach(enlaces.prefix(3), id: \.self) { u in EnlaceBoton(u: u).transition(.fila) }
        }
        .animation(.suave, value: enlaces)
    }
}

/// Abre la página, o la videollamada.
private struct EnlaceBoton: View {
    let u: URL
    @State private var encima = false

    var body: some View {
        let video = Videollamada.es(u)
        Button { NSWorkspace.shared.open(u) } label: {
            HStack(spacing: 7) {
                Image(systemName: video ? "video.fill" : "arrow.up.right").font(.system(size: 11, weight: .semibold))
                Text(video ? "Unirse" : (u.host ?? "") + (u.path.count > 1 ? u.path : "")).font(.system(size: 13, weight: .semibold)).lineLimit(1).truncationMode(.middle)
            }
            .foregroundStyle(.tint).padding(.horizontal, 11).frame(height: 28)
            .background(Color.ficha.opacity(encima ? 1 : 0.75), in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(.plain).padding(.top, 4).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        .help(u.absoluteString)
    }
}

/// «Unirse», en la línea del día.
struct BotonUnirse: View {
    let u: URL
    var color = Color.primary

    var body: some View {
        Button { NSWorkspace.shared.open(u) } label: {
            Label("Unirse", systemImage: "video.fill").font(.system(size: 13, weight: .semibold)).labelIconToTitleSpacing(6)
                .foregroundStyle(color).padding(.horizontal, 12).frame(height: 30).background(color.opacity(0.13), in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(.plain).help(u.absoluteString)
    }
}
