import MapKit
import Nucleo
import SwiftUI

struct AvisoPanel: View {
    let recordatorios: Recordatorios
    let e: Elemento
    static let ancho = 400.0

    var body: some View {
        AvisoCuerpo(recordatorios: recordatorios, e: e, ancho: Self.ancho - 32).padding(16).frame(width: Self.ancho)
            .background(Color.tarjeta.opacity(0.55), in: .rect(cornerRadius: 26))
            .glassEffect(.regular, in: .rect(cornerRadius: 26))
            .shadow(color: .black.opacity(0.18), radius: 30, y: 16)
    }
}

/// Cuándo avisa un recordatorio: a una hora, al llegar a un sitio o al salir de él. Puede tener las dos cosas.
struct AvisoCuerpo: View {
    let recordatorios: Recordatorios
    let e: Elemento
    let ancho: Double
    @State private var porLugar: Bool
    @State private var texto = ""
    @State private var salen: [Sitio] = []
    @State private var buscando = false
    @State private var camara: MapCameraPosition
    @FocusState private var dentro: Bool
    private var estrecho: Bool { ancho < 340 }

    struct Sitio: Identifiable, Hashable { var id = UUID(); var lugar: AvisoLugar; var direccion: String }

    init(recordatorios: Recordatorios, e: Elemento, ancho: Double) {
        self.recordatorios = recordatorios; self.e = e; self.ancho = ancho
        _porLugar = State(initialValue: e.avisoLugar != nil)
        _camara = State(initialValue: Self.encuadre(e.avisoLugar))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Segmentos(opciones: [(false, "A una hora", (ancho - 6) / 2), (true, "En un lugar", (ancho - 6) / 2)], elegido: $porLugar.animation(.suave), plano: true, alto: 32)
            if porLugar { lugar.transition(.opacity) } else { hora.transition(.opacity) }
        }
        .frame(width: ancho)
    }

    // MARK: A una hora

    @ViewBuilder private var hora: some View {
        if e.sinHora {
            HStack {
                Text(e.inicio == nil ? "Aún no tiene día ni hora." : "Aún no tiene hora.").foregroundStyle(.secondary)
                Spacer()
                Button("Poner hora") { recordatorios.editar { if $0.inicio == nil { $0.pasar(al: .now) }; $0.poner(hora: true) } }.buttonStyle(.principal)
            }
            .font(.system(size: 13.5)).padding(.horizontal, 6)
        } else {
            // Se cambia el primero; si trae más de otra app, se conservan.
            let actual = e.avisos.first, lista = Antelacion.opciones(todoElDia: false)
            Flujo(hueco: 8) {
                Pildora(texto: "Ninguno", puesta: actual == nil, alto: 32) { poner(nil) }
                ForEach(actual.map { lista.contains($0) ? lista : (lista + [$0]).sorted() } ?? lista, id: \.self) { n in
                    Pildora(texto: Antelacion.texto(n, todoElDia: false), puesta: n == actual, alto: 32) { poner(n) }
                }
            }
        }
    }

    private func poner(_ n: Int?) { recordatorios.editar { $0.avisos = [n].compactMap { $0 } + $0.avisos.dropFirst().filter { $0 != n } } }

    // MARK: En un lugar

    @ViewBuilder private var lugar: some View {
        let actual = e.avisoLugar
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            TextField("Buscar un lugar", text: $texto, prompt: Text("Busca una dirección o un sitio").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 14)).focused($dentro)
                .onSubmit { if let s = salen.first { elegir(s) } }
            if buscando { ProgressView().controlSize(.small) }
        }
        .padding(.horizontal, 14).frame(height: 40).background(Color.marca, in: .rect(cornerRadius: 14))
        Map(position: $camara) {
            if let l = actual {
                let c = CLLocationCoordinate2D(latitude: l.latitud, longitude: l.longitud)
                MapCircle(center: c, radius: l.radio).foregroundStyle(.tint.opacity(0.16)).stroke(.tint, lineWidth: 1.5)
                Annotation(l.nombre, coordinate: c) { Circle().fill(.tint).strokeBorder(.white, lineWidth: 3).frame(width: 16, height: 16).shadow(color: .black.opacity(0.35), radius: 2, y: 1) }.annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .frame(minHeight: estrecho ? 120 : 110, maxHeight: estrecho ? 120 : 200).clipShape(.rect(cornerRadius: 16))
        VStack(spacing: 1) {
            ForEach(sitios) { s in fila(s, actual).transition(.offset(y: 6).combined(with: .opacity)) }
            if sitios.isEmpty {
                Text(texto.isEmpty ? "Escribe el sitio en el que quieres acordarte." : buscando ? "Buscando…" : "No encuentro ese sitio.").font(.system(size: 13)).foregroundStyle(.secondary).padding(.vertical, 8).frame(maxWidth: .infinity)
            }
        }
        .animation(.suave, value: sitios)
        .task(id: texto) { await buscar() }
        .onAppear { if actual == nil { trasPintar { dentro = true } } }
        .onChange(of: actual) { withAnimation(.amplio) { camara = Self.encuadre(actual) } }
        if let actual {
            // En la ficha de Hoy no caben al lado.
            let forma = estrecho ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 10))
            forma {
                Segmentos(opciones: [(true, "Al llegar", 78), (false, "Al salir", 72)], elegido: Binding(get: { actual.alLlegar }, set: { v in recordatorios.editar { $0.avisoLugar?.alLlegar = v } }), plano: true)
                if !estrecho { Spacer(minLength: 0) }
                Segmentos(opciones: AvisoLugar.radios.map { ($0, "\(Int($0)) m", 60) }, elegido: Binding(get: { AvisoLugar.radios.min { abs($0 - actual.radio) < abs($1 - actual.radio) }! }, set: { v in recordatorios.editar { $0.avisoLugar?.radio = v } }), plano: true)
            }
            .transition(.fila)
            Text("Te avisa el iPhone, que es el que sabe dónde estás.").font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 6)
        }
    }

    /// Lo encontrado o, sin buscar nada, lo elegido y lo que se ha usado antes.
    private var sitios: [Sitio] {
        guard texto.isEmpty else { return salen }
        var l = Self.usados
        if let a = e.avisoLugar, !l.contains(where: { $0.lugar.esMismoSitio(a) }) { l.insert(Sitio(lugar: a, direccion: ""), at: 0) }
        return Array(l.prefix(4))
    }

    private func fila(_ s: Sitio, _ actual: AvisoLugar?) -> some View {
        let es = actual.map { $0.esMismoSitio(s.lugar) } ?? false
        return HStack(spacing: 11) {
            Image(systemName: "mappin.and.ellipse").font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18)
            VStack(alignment: .leading, spacing: 0) {
                Text(s.lugar.nombre).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                if !s.direccion.isEmpty { Text(s.direccion).font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(1) }
            }
            Spacer(minLength: 6)
            if es { BotonQuitar("Quitar el aviso por lugar") { recordatorios.editar { $0.avisoLugar = nil } } }
        }
        .padding(.horizontal, 11).frame(height: 44)
        .background(Color.marca.opacity(es ? 1 : 0), in: .rect(cornerRadius: 13)).contentShape(.rect)
        .onTapGesture { elegir(s) }.accessibilityAddTraits(es ? [.isButton, .isSelected] : .isButton).accessibilityAction { elegir(s) }
    }

    private func elegir(_ s: Sitio) {
        var l = s.lugar
        if let a = e.avisoLugar { l.radio = a.radio; l.alLlegar = a.alLlegar }
        recordatorios.editar { $0.avisoLugar = l }
        Self.usados = [s] + Self.usados.filter { !$0.lugar.esMismoSitio(s.lugar) }
        dentro = false
        withAnimation(.suave) { texto = "" }
    }

    /// Espera a que se deje de escribir. Lo busca Apple Maps, cerca de donde está el Mac.
    private func buscar() async {
        let t = texto.trimmingCharacters(in: .whitespaces)
        guard t.count > 2 else { salen = []; buscando = false; return }
        buscando = true
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        let p = MKLocalSearch.Request()
        p.naturalLanguageQuery = t
        let r = try? await MKLocalSearch(request: p).start()
        guard !Task.isCancelled else { return }
        salen = (r?.mapItems ?? []).prefix(4).map { m in
            let c = m.location.coordinate, d = m.address?.shortAddress ?? m.address?.fullAddress ?? ""
            return Sitio(lugar: AvisoLugar(nombre: m.name ?? t, latitud: c.latitude, longitud: c.longitude), direccion: d == m.name ? "" : d)
        }
        buscando = false
    }

    private static func encuadre(_ l: AvisoLugar?) -> MapCameraPosition {
        guard let l else { return .automatic }
        return .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: l.latitud, longitude: l.longitud), latitudinalMeters: l.radio * 3, longitudinalMeters: l.radio * 3))
    }

    /// Los últimos sitios elegidos. Se quedan en este Mac.
    private static var usados: [Sitio] {
        get { (UserDefaults.standard.array(forKey: "sitios") as? [Data] ?? []).compactMap { try? JSONDecoder().decode(Guardado.self, from: $0) }.map { Sitio(lugar: $0.lugar, direccion: $0.direccion) } }
        set { UserDefaults.standard.set(newValue.prefix(4).compactMap { try? JSONEncoder().encode(Guardado(lugar: $0.lugar, direccion: $0.direccion)) }, forKey: "sitios") }
    }
    private struct Guardado: Codable { var lugar: AvisoLugar; var direccion: String }
}
