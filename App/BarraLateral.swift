import Nucleo
import SwiftUI

/// La marca se desliza de una sección a otra y la parte de abajo cambia con ella.
struct BarraLateral: View {
    let modelo: Modelo
    private static let alto = 36.0, hueco = 2.0

    var body: some View {
        let i = Seccion.allCases.firstIndex(of: modelo.seccion)!, enCalendario = modelo.seccion == .calendario
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: Self.hueco) { ForEach(Seccion.allCases) { boton($0) } }
                    .background(alignment: .top) {
                        RoundedRectangle(cornerRadius: 12).fill(Color.marca).frame(height: Self.alto)
                            .gota(modelo.seccion, x: 0.985, y: 1.22)
                            .offset(y: Double(i) * (Self.alto + Self.hueco))
                            .animation(.vivo, value: modelo.seccion)
                    }
                if enCalendario {
                    CalendariosLista(agenda: modelo.agenda).transition(.identity)
                } else if !modelo.listas.isEmpty {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Listas").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 12).frame(height: 28).aparece(0)
                        ForEach(Array(modelo.listas.enumerated()), id: \.element.id) { j, lista in
                            HStack(spacing: 11) {
                                Circle().fill(Color(lista.tinte)).frame(width: 10, height: 10).frame(width: 17)
                                Text(lista.nombre).font(.system(size: 13, weight: .medium)).lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 12).frame(height: 29).aparece(j + 1)
                        }
                    }
                    .transition(.identity)
                }
            }
            .padding(.horizontal, 10).padding(.top, 6)
        }
        .scrollIndicators(.never)
        .safeAreaInset(edge: .bottom) {
            Menu(modelo.cuenta.sesion?.correo ?? "") {
                Button("Cerrar sesión") { modelo.cuenta.salir() }
            }
            .menuStyle(.borderlessButton).foregroundStyle(.secondary).padding(14)
        }
    }

    private func boton(_ s: Seccion) -> some View {
        let es = s == modelo.seccion
        return Button { modelo.ir(a: s) } label: {
            HStack(spacing: 11) {
                Image(systemName: s.icono).font(.system(size: 15, weight: .medium)).frame(width: 17)
                Text(s.rawValue).font(.system(size: 14, weight: es ? .semibold : .medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(height: Self.alto).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityAddTraits(es ? .isSelected : [])
    }
}
