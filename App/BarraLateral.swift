import Nucleo
import SwiftUI

/// La marca se desliza de una sección a otra y la parte de abajo cambia con ella.
struct BarraLateral: View {
    let modelo: Modelo
    @State private var edicion: EdicionLista?
    private static let alto = 36.0, hueco = 2.0, separacion = 20.0

    var body: some View {
        let enCalendario = modelo.seccion == .calendario
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Self.separacion) {
                    VStack(spacing: Self.hueco) { ForEach(Seccion.allCases) { boton($0) } }
                    if enCalendario {
                        CalendariosLista(agenda: modelo.agenda).transition(.identity)
                    } else if modelo.seccion == .notas {
                        NotasBarra(modelo: modelo).transition(.identity)
                    } else {
                        ListasBarra(modelo: modelo, edicion: $edicion).transition(.identity)
                        EtiquetasBarra(modelo: modelo)
                    }
                }
                .background(alignment: .top) {
                    let m = marca
                    RoundedRectangle(cornerRadius: 12).fill(Color.marca).frame(height: m.alto)
                        .gota(m.quien, x: 0.985, y: 1.22)
                        .offset(y: m.y)
                        .animation(.vivo, value: m.quien)
                }
                .padding(.horizontal, 10).padding(.top, 6)
            }
            .scrollIndicators(.never)
            // Lo que no cabe se desvanece antes de llegar a la cuenta.
            .mask { VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 18) }.ignoresSafeArea() }
            Menu(modelo.cuenta.sesion?.correo ?? "") {
                Button(modelo.cuaderno.carpeta.url == nil ? "Elegir la carpeta de archivos…" : "Carpeta de archivos: \(modelo.cuaderno.carpeta.nombre)…") { modelo.cuaderno.cambiarCarpeta() }
                Divider()
                Button("Cerrar sesión") { modelo.cuenta.salir() }
            }
            .menuStyle(.borderlessButton).foregroundStyle(.secondary).padding(.horizontal, 14).padding(.top, 8).padding(.bottom, 14)
        }
    }

    /// La marca está en la sección o, si se está viendo una sola lista, en ella.
    private var marca: (quien: String, y: Double, alto: Double) {
        let r = modelo.recordatorios, n = Double(Seccion.allCases.count)
        let paso = ListasBarra.alto + ListasBarra.hueco, cima = n * (Self.alto + Self.hueco) - Self.hueco + Self.separacion + ListasBarra.cabecera + ListasBarra.hueco
        if modelo.seccion == .notas, let p = modelo.cuaderno.enBarra, let i = modelo.cuaderno.ramas.firstIndex(where: { $0.nota == p }) {
            return (p.uuidString, cima + Double(i) * paso, ListasBarra.alto)
        }
        if modelo.seccion == .recordatorios, case .filtro(let id) = r.vista, let i = r.filtros.lista.firstIndex(where: { $0.id == id }) {
            return (id.uuidString, cima + Double(i) * paso, ListasBarra.alto)
        }
        if modelo.seccion == .recordatorios, let i = r.listas.firstIndex(where: { $0.id == r.lista }) {
            let abierta = r.listas[..<i].contains { $0.id == edicion?.id } ? EdicionLista.colores : 0
            return (r.listas[i].id, cima + Double(i + r.filtros.lista.count) * paso + abierta, ListasBarra.alto)
        }
        return (modelo.seccion.rawValue, Double(Seccion.allCases.firstIndex(of: modelo.seccion)!) * (Self.alto + Self.hueco), Self.alto)
    }

    private func boton(_ s: Seccion) -> some View {
        let es = s == modelo.seccion && (s != .recordatorios || modelo.recordatorios.vista == .todo) && (s != .notas || modelo.cuaderno.pagina == nil)
        return Button {
            if s == .recordatorios { modelo.recordatorios.ver(.todo) }
            if s == .notas, modelo.seccion == .notas { modelo.cuaderno.cerrar() }
            modelo.ir(a: s)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: s.icono).font(.system(size: 15, weight: .medium)).frame(width: 17)
                Text(s.rawValue).font(.system(size: 14, weight: es ? .semibold : .medium))
                Spacer(minLength: 0)
                if s == .hoy { Rueda(modelo.quedan == 0 ? "" : "\(modelo.quedan)").font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 12).frame(height: Self.alto).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityAddTraits(es ? .isSelected : [])
    }
}
