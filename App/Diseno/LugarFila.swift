import MapKit
import Nucleo
import SwiftUI

/// El lugar de un evento. Al pulsarla se busca en Apple Maps; lo que se escriba sin elegir nada se queda como texto.
struct LugarFila: View {
    @Binding var lugar: Lugar?
    @Binding var abierta: Bool
    var puede = true
    @State private var busca = BuscaSitios()
    @State private var texto = ""
    /// El que había al abrirla: si se borra lo escrito, vuelve.
    @State private var antes: Lugar?
    @State private var marcado: Int?
    @State private var yendo = false
    @FocusState private var dentro: Bool

    var body: some View {
        let visto = abierta ? antes : lugar, enMapa = visto?.punto != nil
        Fila("mappin.and.ellipse", "Lugar", abierta: abierta, pulsar: puede || enMapa ? { alternar() } : nil) {
            HStack(spacing: 8) {
                if yendo { ProgressView().controlSize(.small) }
                if let visto {
                    if let u = visto.ruta, enMapa || visto.direccion != nil {
                        Button("Cómo llegar", systemImage: "arrow.triangle.turn.up.right.diamond.fill") { NSWorkspace.shared.open(u) }
                            .labelStyle(.iconOnly).buttonStyle(.plain).font(.system(size: 16)).foregroundStyle(.tint).help("Cómo llegar, en Mapas")
                    }
                    if puede { BotonQuitar("Quitar el lugar") { quitar() } }
                } else {
                    Text("Añadir").apagado(true)
                }
            }
        } debajo: {
            VStack(spacing: 6) {
                if let p = visto?.punto { mapa(p).transition(.opacity) }
                if puede { buscador }
            }
        }
        .con(visto.map { ($0.nombre, $0.direccion) })
    }

    private func alternar() {
        // Antes de abrirla: si se hace después, la fila se queda un instante vacía y sin su altura.
        if !abierta { empezar() }
        withAnimation(.suave) { abierta.toggle() }
    }

    private func empezar() {
        antes = lugar; texto = ""; marcado = nil
        busca.buscar("")
        if puede { trasPintar { dentro = true } }
    }

    private func quitar() { withAnimation(.suave) { lugar = nil; antes = nil; texto = "" } }

    private func mapa(_ p: Punto) -> some View {
        let c = CLLocationCoordinate2D(latitude: p.latitud, longitude: p.longitud)
        return Map(initialPosition: .region(MKCoordinateRegion(center: c, latitudinalMeters: 500, longitudinalMeters: 500))) {
            Annotation("", coordinate: c) { Circle().fill(.tint).strokeBorder(.white, lineWidth: 3).frame(width: 16, height: 16).shadow(color: .black.opacity(0.35), radius: 2, y: 1) }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll)).mapControlVisibility(.hidden)
        .frame(height: 116).clipShape(.rect(cornerRadius: 11)).id(p)
    }

    // MARK: Buscar

    private struct Opcion: Identifiable { var id: Int; var titulo: String; var detalle: String; var elegir: () -> Void }

    private var opciones: [Opcion] {
        guard texto.trimmingCharacters(in: .whitespaces).isEmpty else {
            return busca.salen.enumerated().map { i, s in Opcion(id: i, titulo: s.title, detalle: s.subtitle) { ir(a: s) } }
        }
        return Sitios.usados.filter { $0.texto != antes?.texto }.prefix(3).enumerated().map { i, l in Opcion(id: i, titulo: l.nombre, detalle: l.direccion ?? "") { poner(l); alternar() } }
    }

    @ViewBuilder private var buscador: some View {
        let lista = opciones
        HStack(spacing: 9) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
            TextField("Buscar un lugar", text: $texto, prompt: Text("Busca una dirección o un sitio").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 13.5)).focused($dentro)
                .onSubmit(enviar)
                .onKeyPress(.downArrow) { mover(1, lista.count) }
                .onKeyPress(.upArrow) { mover(-1, lista.count) }
        }
        .padding(.horizontal, 11).frame(height: 34).background(Color.marca, in: .rect(cornerRadius: 11))
        .onChange(of: texto) {
            let t = texto.trimmingCharacters(in: .whitespaces)
            marcado = nil
            lugar = t.isEmpty ? antes : Lugar(texto: t)
            busca.buscar(t)
        }
        if !lista.isEmpty {
            VStack(spacing: 1) { ForEach(lista) { o in OpcionLugar(titulo: o.titulo, detalle: o.detalle, marcada: marcado == o.id, elegir: o.elegir).transition(.opacity) } }.transition(.opacity)
        }
    }

    /// Se mira en el momento: el campo puede guardar la acción de cuando aún no había sugerencias.
    private func enviar() {
        let l = opciones
        if let i = marcado, l.indices.contains(i) { l[i].elegir() } else { alternar() }
    }

    private func mover(_ n: Int, _ cuantas: Int) -> KeyPress.Result {
        guard cuantas > 0 else { return .ignored }
        marcado = min(max((marcado ?? (n > 0 ? -1 : cuantas)) + n, 0), cuantas - 1)
        return .handled
    }

    private func poner(_ l: Lugar) { withAnimation(.suave) { lugar = l; antes = l; Sitios.usar(l) } }

    /// Queda escrito al momento y, en cuanto Mapas dice dónde está, también en el mapa.
    private func ir(a s: MKLocalSearchCompletion) {
        let provisional = Lugar(nombre: s.title, direccion: s.subtitle)
        withAnimation(.suave) { lugar = provisional; antes = provisional; yendo = true }
        Task {
            let l = await busca.resolver(s)
            withAnimation(.suave) { yendo = false }
            guard lugar == provisional else { return }
            if let l { poner(l) }
            if abierta { alternar() }
        }
    }
}

private struct OpcionLugar: View {
    let titulo: String
    let detalle: String
    let marcada: Bool
    let elegir: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: elegir) {
            VStack(alignment: .leading, spacing: 0) {
                Text(titulo).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if !detalle.isEmpty { Text(detalle).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 11).frame(height: 40)
            .background(Color.marca.opacity(marcada || encima ? 1 : 0), in: .rect(cornerRadius: 10)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.accessibilityAddTraits(marcada ? .isSelected : [])
    }
}
