import Nucleo
import SwiftUI

/// Todos los calendarios o las listas en los que se puede escribir, por cuenta, con su color. Los más usados, arriba.
struct EligeCalendario: View {
    let todos: [Coleccion]
    let recientes: [Coleccion]
    let pista: String
    let elegido: Coleccion
    let elegir: (Coleccion) -> Void
    @State private var texto = ""
    @FocusState private var buscando: Bool

    init(todos: [Coleccion], recientes: [Coleccion], pista: String = "Buscar calendario o cuenta", elegido: Coleccion, elegir: @escaping (Coleccion) -> Void) {
        self.todos = todos; self.recientes = recientes; self.pista = pista; self.elegido = elegido; self.elegir = elegir
    }

    var body: some View {
        let cuentas = Cuentas.agrupar(todos, buscando: texto)
        VStack(spacing: 8) {
            if todos.count > 7 {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
                    TextField(pista, text: $texto).textFieldStyle(.plain).font(.system(size: 13)).focused($buscando)
                        .onSubmit { if let c = cuentas.first?.colecciones.first { elegir(c) } }
                }
                .padding(.horizontal, 10).frame(height: 30).background(.quaternary.opacity(0.6), in: .capsule)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 1) {
                    if texto.isEmpty, todos.count > 7, recientes.count > 1 {
                        titulo("Recientes")
                        ForEach(recientes) { fila($0, conCuenta: true) }
                    }
                    ForEach(cuentas) { c in
                        titulo(c.nombre.isEmpty ? "Otros" : c.nombre)
                        ForEach(c.colecciones) { fila($0) }
                    }
                    if cuentas.isEmpty { Text("Ninguno se llama así.").font(.system(size: 13)).foregroundStyle(.secondary).padding(8) }
                }
            }
            .scrollIndicators(.never)
            .frame(height: min(Double(todos.count) * 31 + Double(Cuentas.agrupar(todos).count) * 26, 250))
        }
        .onAppear { if todos.count > 7 { buscando = true } }
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.system(size: 11.5, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle).padding(.horizontal, 8).padding(.top, 8).padding(.bottom, 2)
    }

    private func fila(_ c: Coleccion, conCuenta: Bool = false) -> some View {
        FilaCalendario(calendario: c, detalle: conCuenta ? c.cuenta : nil, marcado: c.id == elegido.id) { elegir(c) }
    }
}

extension EligeCalendario {
    init(agenda: Agenda, elegido: Coleccion, elegir: @escaping (Coleccion) -> Void) {
        self.init(todos: agenda.editables, recientes: agenda.recientes, elegido: elegido, elegir: elegir)
    }
    /// Las listas de recordatorios se eligen igual que los calendarios.
    init(recordatorios r: Recordatorios, elegido: Coleccion, elegir: @escaping (Coleccion) -> Void) {
        self.init(todos: r.listas.filter(\.editable), recientes: r.recientes, pista: "Buscar lista o cuenta", elegido: elegido, elegir: elegir)
    }
}

private struct FilaCalendario: View {
    let calendario: Coleccion
    let detalle: String?
    let marcado: Bool
    let elegir: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: elegir) {
            HStack(spacing: 9) {
                Circle().fill(Color(calendario.tinte)).frame(width: 10, height: 10)
                Text(calendario.nombreVisible).font(.system(size: 13, weight: marcado ? .semibold : .medium)).lineLimit(1)
                if let detalle { Text(detalle).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                Spacer(minLength: 4)
                if marcado { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)) }
            }
            .padding(.horizontal, 8).frame(height: 30)
            .background(Color.marca.opacity(encima || marcado ? 1 : 0), in: .rect(cornerRadius: 9)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.help(calendario.nombre)
        .accessibilityAddTraits(marcado ? .isSelected : [])
    }
}
