import Nucleo
import SwiftUI

/// Busca en eventos, recordatorios y notas. Vacío, enseña lo siguiente que viene.
struct BuscarVista: View {
    let modelo: Modelo
    @State private var texto = ""
    @State private var eventos: [Elemento] = []
    @State private var indice = 0
    @FocusState private var dentro: Bool
    private static let fila = 44.0, titulo = 32.0

    private struct Resultado: Identifiable { var id: String; var icono: String; var texto: String; var detalle: String; var tinte: Tinte?; var elemento: Elemento?; var nota: UUID? }
    private struct Grupo: Identifiable { var id: String; var filas: [Resultado] }

    var body: some View {
        let g = grupos, todos = g.flatMap(\.filas), i = min(indice, max(0, todos.count - 1))
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 13) {
                Image(systemName: "magnifyingglass").font(.system(size: 19, weight: .medium)).foregroundStyle(.secondary)
                TextField("Buscar", text: $texto, prompt: Text("Busca eventos, recordatorios y notas").foregroundStyle(.tertiary)).textFieldStyle(.plain).font(.system(size: 20, weight: .medium))
                    .focused($dentro).onSubmit { abrir(todos, i) }
            }
            .padding(.horizontal, 8).frame(height: 40).aparece(0, espera: 0.08, escalon: 0.032, desde: CGSize(width: 0, height: 12))
            // Cada fila sabe su sitio: al escribir, las que siguen se deslizan y las demás entran o salen.
            ZStack(alignment: .topLeading) {
                if !todos.isEmpty {
                    RoundedRectangle(cornerRadius: 14).fill(Color.ficha).frame(height: Self.fila).offset(y: y(i, g)).animation(.vivo, value: i).transition(.opacity)
                }
                ForEach(g) { x in
                    Text(x.id).font(.system(size: 13, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 12).frame(height: Self.titulo, alignment: .bottomLeading).padding(.bottom, 4)
                        .offset(y: arriba(x, g)).transition(.opacity)
                }
                ForEach(Array(todos.enumerated()), id: \.element.id) { j, x in
                    Button { abrir(todos, j) } label: { linea(x) }.buttonStyle(.plain)
                        .onHover { if $0 { indice = j } }
                        .offset(y: y(j, g)).transition(.offset(y: 8).combined(with: .opacity))
                        .accessibilityAddTraits(i == j ? .isSelected : [])
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: g.reduce(0) { $0 + Self.titulo + 4 + Double($1.filas.count) * Self.fila }, alignment: .topLeading)
            .aparece(1, espera: 0.08, escalon: 0.032, desde: CGSize(width: 0, height: 12))
        }
        .padding(20)
        .animation(.suave, value: texto)
        .task { eventos = modelo.agenda.paraBuscar() }
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: texto) { indice = 0 }
        .onChange(of: modelo.flecha.veces) { mover(modelo.flecha.paso, todos.count) }
    }

    private var grupos: [Grupo] {
        let t = texto.trimmingCharacters(in: .whitespaces).sencillo, ahora = Date.now
        func fila(_ e: Elemento) -> Resultado {
            Resultado(id: e.id, icono: e.tipo == .recordatorio ? (e.hecho ? "checkmark.square" : "square") : "calendar", texto: e.titulo,
                      detalle: e.inicio.map { Cuando.texto($0, conHora: !e.sinHora, ahora: ahora) } ?? "", tinte: e.coleccion.tinte, elemento: e)
        }
        guard !t.isEmpty else {
            let vienen = (eventos.filter { !$0.sinHora && $0.inicio! > ahora } + modelo.recordatorios.proximos).sorted { $0.inicio! < $1.inicio! }.prefix(4)
            return vienen.isEmpty ? [] : [Grupo(id: "Lo siguiente", filas: vienen.map(fila))]
        }
        let ev = eventos.filter { $0.titulo.sencillo.contains(t) || $0.lugar?.sencillo.contains(t) == true || $0.notas?.sencillo.contains(t) == true }.prefix(3)
        let re = modelo.recordatorios.buscar(t).prefix(3)
        // Las que lo llevan en el título, antes que las que solo lo dicen dentro.
        let k = modelo.cuaderno, conTexto = k.lista.filter { $0.contiene(t) }, enTitulo = conTexto.filter { $0.titulo.sencillo.contains(t) }
        let no = (enTitulo + conTexto.filter { !enTitulo.contains($0) }).prefix(3).map { n in
            Resultado(id: n.id.uuidString, icono: "doc.text", texto: n.nombre, detalle: k.nota(n.madre)?.nombre ?? "", nota: n.id)
        }
        return [Grupo(id: "Eventos", filas: ev.map(fila)), Grupo(id: "Recordatorios", filas: re.map(fila)), Grupo(id: "Notas", filas: Array(no)),
                Grupo(id: "Crear", filas: [Resultado(id: "nuevo", icono: "plus", texto: "Nuevo: «\(texto.trimmingCharacters(in: .whitespaces))»", detalle: "")])].filter { !$0.filas.isEmpty }
    }

    private func arriba(_ x: Grupo, _ g: [Grupo]) -> Double { g.prefix { $0.id != x.id }.reduce(0) { $0 + Self.titulo + 4 + Double($1.filas.count) * Self.fila } }

    private func y(_ i: Int, _ g: [Grupo]) -> Double {
        var y = 0.0, k = i
        for x in g {
            y += Self.titulo + 4
            if k < x.filas.count { return y + Double(k) * Self.fila }
            k -= x.filas.count; y += Double(x.filas.count) * Self.fila
        }
        return y
    }

    private func linea(_ x: Resultado) -> some View {
        HStack(spacing: 12) {
            Image(systemName: x.icono).font(.system(size: 15, weight: .medium)).foregroundStyle(x.tinte.map { AnyShapeStyle(Color($0)) } ?? AnyShapeStyle(.tint)).frame(width: 20)
            Text(x.texto).font(.system(size: 15, weight: .medium)).lineLimit(1)
            Spacer(minLength: 12)
            Text(x.detalle).font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 12).frame(height: Self.fila).contentShape(.rect)
    }

    private func mover(_ n: Int, _ total: Int) { if total > 0 { indice = (min(indice, total - 1) + n + total) % total } }

    private func abrir(_ todos: [Resultado], _ i: Int) {
        guard todos.indices.contains(i) else { return }
        if let n = todos[i].nota { modelo.cerrarComando(); return modelo.abrirNota(n) }
        guard let e = todos[i].elemento else { return modelo.abrir(.crear(texto.trimmingCharacters(in: .whitespaces))) }
        modelo.cerrarComando()
        modelo.ensenar(e)
    }
}
