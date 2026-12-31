import Nucleo
import SwiftUI

/// Un campo normal con las marcas de lo entendido dibujadas detrás, con las mismas letras invisibles.
struct CampoFrase: View {
    @Binding var texto: String
    let frase: Frase
    let pista: String
    let letra: Double
    var dentro: FocusState<Bool>.Binding
    let alEnviar: () -> Void

    var body: some View {
        let letra = Font.system(size: letra, weight: .bold)
        TextField("Qué y cuándo", text: $texto, prompt: Text(pista).foregroundStyle(.tertiary), axis: .vertical)
            .textFieldStyle(.plain).font(letra).lineLimit(1...4).focused(dentro)
            .onSubmit(alEnviar)
            .background(alignment: .topLeading) {
                marcado.font(letra).textRenderer(Senalador()).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
            }
    }

    private var marcado: Text {
        let t = texto as NSString
        var salida = Text(verbatim: ""), p = 0
        for m in frase.marcas where m.upperBound <= t.length {
            salida = Text("\(salida)\(Text(verbatim: t.substring(with: NSRange(location: p, length: m.lowerBound - p))))\(Text(verbatim: t.substring(with: NSRange(m))).customAttribute(Senal()))")
            p = m.upperBound
        }
        return Text("\(salida)\(Text(verbatim: t.substring(from: p)))")
    }
}

extension Frase {
    /// «17:00» o, en un evento, «17:00 – 18:00».
    func horas(_ tipo: Elemento.Tipo) -> String {
        func reloj(_ m: Int) -> String { String(format: "%d:%02d", m / 60, m % 60) }
        guard let a = empieza else { return "" }
        return tipo == .evento ? "\(reloj(a)) – \(reloj(termina ?? min(a + 60, 1439)))" : reloj(a)
    }
}

/// Algo que se ha entendido.
struct FichaEntendida: View {
    let icono: String
    let texto: String
    /// Si al pulsarla se abre algo debajo, y si está abierto.
    var abierta: Bool?

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: icono).font(.system(size: 12, weight: .semibold)).contentTransition(.symbolEffect(.replace))
            Rueda(texto)
            if let abierta { Pico(abierta: abierta) }
        }
        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.fichaTexto).lineLimit(1)
        .padding(.leading, 10).padding(.trailing, 13).frame(height: 32)
        .background(Color.ficha, in: .capsule).contentShape(.capsule)
        .transition(.ficha)
    }
}

/// Algo que se supone.
struct FichaGris: View {
    var icono: String?
    let texto: String
    var cambia = false
    var abierta: Bool?

    var body: some View {
        HStack(spacing: 6) {
            if let icono { Image(systemName: icono).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary) }
            Rueda(texto)
            if let abierta { Pico(abierta: abierta).foregroundStyle(.secondary) }
            if cambia { Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .font(.system(size: 14, weight: .medium)).lineLimit(1)
        .padding(.horizontal, 13).frame(height: 32).background(Color.marca, in: .capsule).contentShape(.capsule)
    }
}

private struct Pico: View {
    let abierta: Bool
    var body: some View { Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).opacity(0.7).rotationEffect(.degrees(abierta ? 180 : 0)) }
}

/// Marca un trozo de texto como entendido.
private struct Senal: TextAttribute {}

/// No pinta las letras, solo el fondo de lo señalado.
private struct Senalador: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 4, leading: 5, bottom: 4, trailing: 5) }
    func draw(layout: Text.Layout, in c: inout GraphicsContext) {
        for linea in layout {
            var trozo: CGRect?
            func pintar() {
                if let r = trozo { c.fill(Path(roundedRect: r.insetBy(dx: -3, dy: 0), cornerRadius: 7), with: .color(.accentColor.opacity(0.17))) }
                trozo = nil
            }
            for run in linea {
                if run[Senal.self] == nil { pintar() } else { trozo = trozo.map { $0.union(run.typographicBounds.rect) } ?? run.typographicBounds.rect }
            }
            pintar()
        }
    }
}
