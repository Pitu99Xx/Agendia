import Foundation

/// Un valor tal como lo escribe Firestore.
public struct Valor: Decodable, Sendable {
    public struct Lista: Decodable, Sendable { public var values: [Valor]? }
    public struct Mapa: Decodable, Sendable { public var fields: [String: Valor]? }
    public var stringValue: String?
    public var integerValue: String?
    public var doubleValue: Double?
    public var booleanValue: Bool?
    public var arrayValue: Lista?
    public var mapValue: Mapa?
}

/// Lo que es solo de Agendia y se guarda en Firebase, un documento por cada cosa.
public protocol Propio: Codable, Hashable, Identifiable, Sendable where ID == UUID {
    /// Dónde se guarda, dentro de lo de cada persona.
    static var coleccion: String { get }
    /// En el Mac se guarda en un archivo propio, y no con las preferencias de la app.
    static var enArchivo: Bool { get }
    static func antes(_ a: Self, _ b: Self) -> Bool
    var campos: [String: Any] { get }
    init?(id: UUID, campos: [String: Valor])
}

private struct Pagina: Decodable {
    struct Documento: Decodable { var name: String; var fields: [String: Valor]? }
    var documents: [Documento]?
    var nextPageToken: String?
}

extension Propio {
    public static var enArchivo: Bool { false }

    /// Lo que no se entiende se salta: un documento estropeado no debe esconder los demás.
    public static func leer(_ cuerpo: Data) throws -> (lista: [Self], siguiente: String?) {
        let p = try JSONDecoder().decode(Pagina.self, from: cuerpo)
        let lista = (p.documents ?? []).compactMap { d -> Self? in
            guard let id = d.name.split(separator: "/").last.flatMap({ UUID(uuidString: String($0)) }), let c = d.fields else { return nil }
            return Self(id: id, campos: c)
        }
        return (lista, p.nextPageToken)
    }
}
