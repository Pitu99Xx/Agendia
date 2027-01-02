import Nucleo
import SwiftUI

/// Las páginas en la barra lateral, con las suyas debajo.
struct NotasBarra: View {
    let modelo: Modelo
    @State private var encima = false

    var body: some View {
        let k = modelo.cuaderno
        VStack(alignment: .leading, spacing: ListasBarra.hueco) {
            HStack(spacing: 0) {
                Text("Páginas").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Button { k.crear() } label: {
                    Image(systemName: "plus").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(encima ? .primary : .secondary)
                        .frame(width: 26, height: 26).background(Color.marca.opacity(encima ? 1 : 0), in: .circle).contentShape(.circle)
                }
                .buttonStyle(Hundido()).onHover { encima = $0 }.help("Página nueva").accessibilityLabel("Página nueva")
                .contextMenu { Button("Página nueva", systemImage: "doc.badge.plus") { k.crear() }; Button("Base de datos nueva", systemImage: "rectangle.split.3x1") { k.crear(base: Base()) } }
            }
            .padding(.leading, 12).padding(.trailing, 5).frame(height: ListasBarra.cabecera).aparece(0)
            ForEach(Array(k.ramas.enumerated()), id: \.element.id) { i, r in
                RamaFila(cuaderno: k, r: r, elegida: k.enBarra == r.nota).transition(.offset(y: -6).combined(with: .opacity)).aparece(i + 1)
            }
        }
    }
}

private struct RamaFila: View {
    let cuaderno: Cuaderno
    let r: Rama
    let elegida: Bool
    @State private var encima = false

    var body: some View {
        HStack(spacing: 0) {
            Button { cuaderno.plegar(r.nota) } label: {
                Image(systemName: "chevron.right").font(.system(size: 9.5, weight: .bold)).foregroundStyle(.secondary)
                    .rotationEffect(.degrees(r.plegada ? 0 : 90)).animation(.vivo, value: r.plegada)
                    .frame(width: 20, height: ListasBarra.alto).contentShape(.rect)
            }
            .buttonStyle(.plain).opacity(r.conHijas ? 1 : 0).disabled(!r.conHijas).accessibilityLabel(r.plegada ? "Desplegar" : "Recoger").accessibilityHidden(!r.conHijas)
            Button { cuaderno.abrir(r.nota) } label: {
                HStack(spacing: 9) {
                    Image(systemName: r.base ? "rectangle.split.3x1" : "doc.text").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                    Text(r.nombre).font(.system(size: 13.5, weight: elegida ? .semibold : .medium)).lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(height: ListasBarra.alto).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityAddTraits(elegida ? .isSelected : [])
        }
        .padding(.leading, 4 + Double(min(r.nivel, 6)) * 16).padding(.trailing, 10)
        .background(Color.marca.opacity(encima && !elegida ? 0.6 : 0), in: .rect(cornerRadius: 10))
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        .help(r.nombre)
        .contextMenu { if let n = cuaderno.nota(r.nota) { AccionesNota(cuaderno: cuaderno, n: n) } }
    }
}
