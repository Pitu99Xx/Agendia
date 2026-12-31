import Nucleo
import SwiftUI

/// Las listas de la barra lateral. Una nueva se escribe en un hueco que se abre al final; cambiar otra, en su propio sitio.
struct ListasBarra: View {
    let modelo: Modelo
    @Binding var edicion: EdicionLista?
    static let cabecera = 28.0, alto = 32.0, hueco = 1.0
    @State private var encima = false

    var body: some View {
        let r = modelo.recordatorios
        VStack(alignment: .leading, spacing: Self.hueco) {
            HStack(spacing: 0) {
                Text("Listas").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Menu {
                    Button("Lista nueva", systemImage: "list.bullet") { abrir(nil) }
                    Button("Lista inteligente nueva", systemImage: "line.3.horizontal.decrease") { modelo.ir(a: .recordatorios); r.editar(filtro: nil) }
                } label: {
                    Image(systemName: "plus").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(encima ? .primary : .secondary)
                        .frame(width: 26, height: 26).background(Color.marca.opacity(encima ? 1 : 0), in: .circle).contentShape(.circle)
                }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(Hundido()).fixedSize().onHover { encima = $0 }.help("Lista nueva").accessibilityLabel("Lista nueva")
            }
            .padding(.leading, 12).padding(.trailing, 5).frame(height: Self.cabecera).aparece(0)
            ForEach(r.filtros.lista) { f in
                ListaFila(id: f.id.uuidString, nombre: f.nombre, tinte: f.tinte, inteligente: true, pendientes: r.filtrados[f.id] ?? 0, elegida: modelo.seccion == .recordatorios && r.vista == .filtro(f.id)) {
                    r.ver(modelo.seccion == .recordatorios && r.vista == .filtro(f.id) && r.borrador == nil ? .todo : .filtro(f.id))
                    modelo.ir(a: .recordatorios)
                }
                .contextMenu {
                    Button("Cambiar") { modelo.ir(a: .recordatorios); r.editar(filtro: f) }
                    Divider()
                    Button("Eliminar lista inteligente", role: .destructive) { r.eliminar(f) }
                }
                .transition(.pliegue)
            }
            ForEach(Array(r.listas.enumerated()), id: \.element.id) { j, l in
                Group {
                    if let e = edicion, e.id == l.id {
                        FormularioLista(e: e, cierra: r.cierra, elegir: elegir, guardar: guardar, cerrar: cerrar)
                    } else {
                        ListaFila(id: l.id, nombre: l.nombre, tinte: l.tinte, pendientes: r.pendientes[l.id] ?? 0, elegida: modelo.seccion == .recordatorios && r.lista == l.id) { modelo.ir(aLista: l.id) }
                            .contextMenu {
                                Button("Cambiar nombre y color") { abrir(l) }.disabled(!l.editable)
                                Divider()
                                Button("Eliminar lista", role: .destructive) { r.eliminarLista(l) }.disabled(!l.editable)
                            }
                    }
                }
                .transition(.pliegue)
                .aparece(j + 1)
            }
            if let e = edicion, e.id == nil {
                FormularioLista(e: e, cierra: r.cierra, elegir: elegir, guardar: guardar, cerrar: cerrar).transition(.pliegue)
            }
        }
        .animation(.suave, value: r.listas.map(\.id))
        .animation(.suave, value: r.filtros.lista.map(\.id))
    }

    private func abrir(_ l: Coleccion?) {
        let usados = modelo.recordatorios.listas.map(\.tinte)
        withAnimation(.suave) {
            edicion = EdicionLista(id: l?.id, nombre: l?.nombre ?? "", tinte: l?.tinte ?? Periodo.paleta.first { t in !usados.contains { $0.parecido(a: t) } } ?? Periodo.paleta[usados.count % Periodo.paleta.count])
        }
    }

    private func elegir(_ t: Tinte) { withAnimation(.vivo) { edicion?.tinte = t } }
    private func cerrar() { withAnimation(.vivo) { edicion = nil } }

    /// Con Intro, además, se entra en la lista.
    private func guardar(_ nombre: String, entra: Bool) -> String? {
        guard let e = edicion else { return nil }
        let r = modelo.recordatorios
        if r.listas.contains(where: { $0.id != e.id && $0.nombre.compare(nombre, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }) { return "Ya tienes una lista con ese nombre." }
        withAnimation(.suave) {
            var id = e.id
            if var l = r.listas.first(where: { $0.id == e.id }) {
                l.nombre = nombre; l.tinte = e.tinte
                r.guardarLista(l)
            } else {
                id = r.crearLista(nombre, e.tinte)?.id
            }
            edicion = nil
            if entra, let id, r.lista != id || modelo.seccion != .recordatorios { modelo.ir(aLista: id) }
        }
        return nil
    }
}

struct EdicionLista: Equatable {
    /// Sin identificador, es una lista nueva.
    var id: String?
    var nombre: String
    var tinte: Tinte
    static let colores = 34.0
}

private struct ListaFila: View {
    let id: String
    let nombre: String
    let tinte: Tinte
    var inteligente = false
    let pendientes: Int
    let elegida: Bool
    let ir: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: ir) {
            HStack(spacing: 11) {
                if inteligente {
                    Image.inteligente.font(.system(size: 13, weight: .bold)).foregroundStyle(Color(tinte)).frame(width: 17)
                } else {
                    Circle().fill(Color(tinte)).frame(width: 9, height: 9).gota(tinte, x: 1.9, y: 1.9).frame(width: 17)
                }
                Text(nombre).font(.system(size: 13.5, weight: elegida ? .semibold : .medium)).lineLimit(1)
                Spacer(minLength: 4)
                Rueda(pendientes == 0 ? "" : "\(pendientes)").font(.system(size: 12.5)).monospacedDigit().foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).frame(height: ListasBarra.alto)
            .background(Color.marca.opacity(encima && !elegida ? 0.6 : 0), in: .rect(cornerRadius: 10)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        .help(nombre).accessibilityAddTraits(elegida ? .isSelected : [])
    }
}

private struct FormularioLista: View {
    let e: EdicionLista
    let cierra: Int
    let elegir: (Tinte) -> Void
    /// Devuelve qué falla, si falla algo.
    let guardar: (String, _ entra: Bool) -> String?
    let cerrar: () -> Void
    @State private var nombre: String
    @State private var fallo: String?
    @State private var temblor = 0
    @State private var hecho = false
    @FocusState private var dentro: Bool

    init(e: EdicionLista, cierra: Int, elegir: @escaping (Tinte) -> Void, guardar: @escaping (String, Bool) -> String?, cerrar: @escaping () -> Void) {
        self.e = e; self.cierra = cierra; self.elegir = elegir; self.guardar = guardar; self.cerrar = cerrar
        _nombre = State(initialValue: e.nombre)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 11) {
                Circle().fill(Color(e.tinte)).frame(width: 9, height: 9).gota(e.tinte, x: 1.7, y: 1.7).frame(width: 17)
                TextField("Nombre de la lista", text: $nombre).textFieldStyle(.plain).font(.system(size: 13.5, weight: .medium)).focused($dentro)
                    .onSubmit { intentar(entra: true) }.onExitCommand(perform: soltar)
                    .modifier(Temblor(veces: temblor))
            }
            .padding(.horizontal, 12).frame(height: ListasBarra.alto)
            HStack(spacing: 8) {
                ForEach(Array(Periodo.paleta.enumerated()), id: \.offset) { i, t in
                    let es = t.parecido(a: e.tinte)
                    Button { elegir(t) } label: {
                        Circle().fill(Color(t)).frame(width: 17, height: 17)
                            .overlay { Circle().strokeBorder(Color(t), lineWidth: 1.5).padding(-3.5).scaleEffect(es ? 1 : 0.7).opacity(es ? 1 : 0) }
                            .contentShape(.circle)
                    }
                    .buttonStyle(Hundido()).accessibilityLabel("Color \(i + 1)").accessibilityAddTraits(es ? .isSelected : [])
                    .aparece(i, espera: 0.07, escalon: 0.022)
                }
            }
            .padding(.leading, 14).frame(height: EdicionLista.colores)
            if let fallo { Text(fallo).font(.system(size: 12)).foregroundStyle(.red).padding(.horizontal, 12).padding(.bottom, 8).transition(.fila) }
        }
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: nombre) { if fallo != nil { withAnimation(.vivo) { fallo = nil } } }
        .onChange(of: cierra) { soltar() }
        .onChange(of: dentro) {
            // Al salir del campo, con nombre se guarda y vacío se descarta.
            guard !dentro else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(120))
                guard !dentro, !hecho else { return }
                nombre.trimmingCharacters(in: .whitespaces).isEmpty || fallo != nil ? soltar() : intentar(entra: false)
            }
        }
    }

    private func soltar() { hecho = true; cerrar() }

    private func intentar(entra: Bool) {
        let n = nombre.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { temblor += 1; dentro = true; return }
        guard let f = guardar(n, entra) else { hecho = true; return }
        withAnimation(.vivo) { fallo = f }
        temblor += 1
        trasPintar { dentro = true }
    }
}

/// Ocupa solo una parte de su altura.
private struct Doblez: Layout {
    var k: Double
    var animatableData: Double { get { k } set { k = newValue } }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let t = subviews.first?.sizeThatFits(proposal) ?? .zero
        return CGSize(width: t.width, height: t.height * max(0, k))
    }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: r.origin, proposal: ProposedViewSize(width: r.width, height: nil))
    }
}

private struct Pliegue: ViewModifier {
    let k: Double
    func body(content: Content) -> some View { Doblez(k: k) { content }.clipped().opacity(k) }
}

private extension AnyTransition {
    /// Se abre desde nada hasta su altura.
    static var pliegue: AnyTransition { .modifier(active: Pliegue(k: 0), identity: Pliegue(k: 1)) }
}

private extension Tinte {
    /// Los colores pueden volver del servidor con un redondeo distinto.
    func parecido(a t: Tinte) -> Bool { abs(rojo - t.rojo) + abs(verde - t.verde) + abs(azul - t.azul) < 0.02 }
}
