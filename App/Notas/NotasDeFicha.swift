import Nucleo
import SwiftUI

/// Las páginas vinculadas a un evento o a un recordatorio, en su ficha.
struct NotasDeFicha: View {
    @Environment(Modelo.self) private var modelo
    let e: Elemento
    @State private var eligiendo = false
    /// Lo que se ha elegido, a la espera de saber si es para ese día o para toda la serie.
    @State private var pendiente: Pendiente?
    private enum Pendiente { case pagina(UUID), nueva(String) }

    var body: some View {
        let k = modelo.cuaderno, notas = k.notas(de: e)
        VStack(spacing: 7) {
            ForEach(notas) { n in CajaNota(n: n, abrir: { modelo.abrirNota(n.id) }, quitar: { withAnimation(.suave) { k.desvincular(n.id, de: e) } }).transition(.fila) }
            Fila("link", notas.isEmpty ? "Vincular una nota" : "Vincular otra nota", abierta: eligiendo, pulsar: { withAnimation(.suave) { eligiendo.toggle(); pendiente = nil } }) {
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(eligiendo ? 180 : 0))
            } debajo: {
                ZStack(alignment: .top) {
                    if let p = pendiente {
                        SoloOSiempre(e: e) { vincular(p, serie: $0) }.transition(.offset(x: 20).combined(with: .opacity))
                    } else {
                        EligeNota(cuaderno: k, menos: Set(notas.map(\.id)), nueva: { elegir(.nueva($0)) }) { elegir(.pagina($0)) }.transition(.opacity)
                    }
                }
            }
        }
        .onChange(of: e.id) { eligiendo = false; pendiente = nil }
    }

    private func elegir(_ p: Pendiente) {
        if e.tipo != .recordatorio, e.repetido { withAnimation(.suave) { pendiente = p } } else { vincular(p, serie: false) }
    }

    private func vincular(_ p: Pendiente, serie: Bool) {
        let k = modelo.cuaderno, v = k.vinculo(e, serie: serie)
        withAnimation(.suave) {
            eligiendo = false
            switch p {
            case .pagina(let id): k.vincular(id, con: v)
            // Una nueva se abre: es para escribir en ella.
            case .nueva(let t): modelo.abrirNota(k.crear(titulo: t.isEmpty ? e.titulo : t, vinculo: v, abriendo: false))
            }
            pendiente = nil
        }
    }
}

private struct CajaNota: View {
    let n: Nota
    let abrir: () -> Void
    let quitar: () -> Void
    @State private var encima = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(systemName: "doc.text").font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
                Text(n.nombre).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                BotonQuitar("Quitar el vínculo", accion: quitar).opacity(encima ? 1 : 0)
            }
            if !n.extracto.isEmpty { Text(n.extracto).font(.system(size: 13)).lineSpacing(2).foregroundStyle(.secondary).lineLimit(4) }
            Button(action: abrir) {
                Text("Abrir nota").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Color.ahoraTexto).frame(maxWidth: .infinity).frame(height: 40)
                    .background(Color.ahora, in: .capsule).contentShape(.capsule)
            }
            .buttonStyle(Hundido()).padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(14)
        .background(Color.filaFicha, in: .rect(cornerRadius: 16))
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
    }
}
