import Foundation

/// Color en sRGB, sin depender de ninguna interfaz.
public struct Tinte: Hashable, Sendable {
    public var rojo, verde, azul: Double
    public init(rojo: Double, verde: Double, azul: Double) {
        self.rojo = rojo; self.verde = verde; self.azul = azul
    }
}

/// Un calendario o una lista de recordatorios.
public struct Coleccion: Identifiable, Hashable, Sendable {
    public enum Tipo: Sendable { case calendario, lista }
    public let id: String
    public var nombre: String
    public var cuenta: String
    public var tipo: Tipo
    public var tinte: Tinte
    public var editable: Bool

    public init(id: String, nombre: String, cuenta: String, tipo: Tipo, tinte: Tinte, editable: Bool) {
        self.id = id; self.nombre = nombre; self.cuenta = cuenta
        self.tipo = tipo; self.tinte = tinte; self.editable = editable
    }
}

/// Un evento, un recordatorio o un bloque. El resto de la app no sabe de qué servicio viene.
public struct Elemento: Identifiable, Hashable, Sendable {
    public enum Tipo: Sendable { case evento, recordatorio, bloque }

    public var id: String
    public var tipo: Tipo
    public var titulo: String
    public var coleccion: Coleccion
    /// En un recordatorio con día pero sin hora, el comienzo de ese día.
    public var inicio: Date?
    public var fin: Date?
    /// Evento de día completo, o recordatorio con día y sin hora.
    public var sinHora: Bool
    public var hecho: Bool
    public var lugar: String?
    public var enlace: URL?
    /// Forma parte de una serie que se repite.
    public var repetido = false
    public var conInvitados = false
    /// Lo organiza otra persona: aquí solo se puede ver.
    public var ajeno = false
    public var repeticion = Repeticion()
    /// Minutos de antelación de cada aviso.
    public var avisos: [Int] = []
    /// Zona horaria propia. Los de día completo no tienen.
    public var zona: String?

    public var modificable: Bool { coleccion.editable && !ajeno }

    public init(id: String, tipo: Tipo, titulo: String, coleccion: Coleccion, inicio: Date? = nil, fin: Date? = nil,
                sinHora: Bool = false, hecho: Bool = false, lugar: String? = nil, enlace: URL? = nil) {
        self.id = id; self.tipo = tipo; self.titulo = titulo; self.coleccion = coleccion
        self.inicio = inicio; self.fin = fin; self.sinHora = sinHora
        self.hecho = hecho; self.lugar = lugar; self.enlace = enlace
    }
}

public enum Alcance: Sendable { case este, siguientes }

/// De dónde salen los datos. Hoy, del Mac; mañana podría ser otro servicio.
@MainActor
public protocol FuenteAgenda: AnyObject {
    func colecciones() -> [Coleccion]
    func elementos(del dia: Date) async -> [Elemento]
    func eventos(desde: Date, hasta: Date) -> [Elemento]
    /// El calendario en el que se crea si no se elige otro.
    var calendarioHabitual: Coleccion? { get }
    func crear(_ e: Elemento) throws -> Elemento
    /// Solo escribe lo que ha cambiado respecto a `original`.
    func guardar(_ e: Elemento, original: Elemento, alcance: Alcance) throws -> Elemento
    /// Devuelve cómo recuperarlo, si se puede.
    func borrar(_ e: Elemento, alcance: Alcance) throws -> (@MainActor () throws -> Void)?
    func colorear(_ c: Coleccion, _ tinte: Tinte) throws
}
