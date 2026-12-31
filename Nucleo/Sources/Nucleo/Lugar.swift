import Foundation

/// Un punto del mapa.
public struct Punto: Hashable, Sendable {
    public var latitud, longitud: Double
    public init(latitud: Double, longitud: Double) { self.latitud = latitud; self.longitud = longitud }
}

/// Dónde es un evento. Se guarda como lo hace Calendario: el nombre en la primera línea y la dirección debajo.
/// Con el punto, Mapas sabe llegar; sin él, es solo texto.
public struct Lugar: Hashable, Sendable {
    public var texto: String
    public var punto: Punto?

    public init(texto: String, punto: Punto? = nil) { self.texto = texto; self.punto = punto }
    public init(nombre: String, direccion: String, punto: Punto? = nil) {
        // Una calle no necesita decir dos veces lo mismo.
        let d = direccion.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: ", ")
        self.init(texto: d.isEmpty || d == nombre ? nombre : d.hasPrefix(nombre) ? d : nombre + "\n" + d, punto: punto)
    }

    private var lineas: [String] { texto.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }
    public var nombre: String { lineas.first ?? "" }
    public var direccion: String? { lineas.count > 1 ? lineas.dropFirst().joined(separator: ", ") : nil }

    /// Abre Mapas con la ruta hasta aquí.
    public var ruta: URL? {
        var c = URLComponents(string: "maps://")!
        guard punto != nil || !texto.isEmpty else { return nil }
        let destino = punto.map { "\($0.latitud),\($0.longitud)" } ?? lineas.joined(separator: ", ")
        c.queryItems = [URLQueryItem(name: "daddr", value: destino)]
        return c.url
    }
}

extension Elemento {
    public var sitio: Lugar? {
        get { lugar.map { Lugar(texto: $0, punto: punto) } }
        set { lugar = newValue?.texto; punto = newValue?.punto }
    }
}
