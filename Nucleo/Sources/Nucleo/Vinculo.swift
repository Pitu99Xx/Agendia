import Foundation

/// Un bloque se guarda como evento. Esta marca, en el campo URL del evento, dice que es de Agendia
/// y permite reconocerlo aunque el Mac cambie su identificador al sincronizar.
public enum MarcaBloque {
    public static func url(_ id: UUID) -> URL { URL(string: "agendia://bloque/\(id.uuidString)")! }

    public static func id(en url: URL?) -> UUID? {
        guard let url, url.scheme == "agendia", url.host == "bloque" else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }
}

extension Elemento {
    /// El bloque que es, si lo es.
    public var bloque: UUID? { tipo == .bloque ? MarcaBloque.id(en: enlace) : nil }
}

/// Lo que se recuerda de un evento o recordatorio para volver a encontrarlo.
public struct Huella: Codable, Hashable, Sendable {
    public var idLocal: String
    /// El que asigna el servidor. Los eventos repetidos lo comparten, así que hace falta también la fecha.
    public var idExterno: String?
    public var titulo: String
    public var inicio: Date?
    public var coleccion: String
    public var bloque: UUID?

    public init(idLocal: String, idExterno: String?, titulo: String, inicio: Date?, coleccion: String, bloque: UUID? = nil) {
        self.idLocal = idLocal; self.idExterno = idExterno; self.titulo = titulo
        self.inicio = inicio; self.coleccion = coleccion; self.bloque = bloque
    }

    public enum Resultado: Equatable, Sendable {
        case seguro(Huella)
        /// Parece el mismo, pero hay que preguntar antes de enlazar.
        case probable(Huella)
        case perdido
    }

    /// Nunca elige al azar: si hay varios candidatos iguales, no da ninguno por seguro.
    public func buscar(en candidatos: [Huella]) -> Resultado {
        if let bloque {
            let c = candidatos.filter { $0.bloque == bloque }
            if c.count == 1 { return .seguro(c[0]) }
        }
        let locales = candidatos.filter { $0.idLocal == idLocal }
        if let u = unico(locales) { return .seguro(u) }
        if let idExterno {
            let c = candidatos.filter { $0.idExterno == idExterno }
            if let u = unico(c) { return .seguro(u) }
        }
        let parecidos = candidatos.filter { $0.titulo == titulo && $0.inicio == inicio && $0.coleccion == coleccion }
        return parecidos.count == 1 ? .probable(parecidos[0]) : .perdido
    }

    private func unico(_ c: [Huella]) -> Huella? {
        if c.count == 1 { return c[0] }
        let mismos = c.filter { $0.inicio == inicio }
        return mismos.count == 1 ? mismos[0] : nil
    }
}
