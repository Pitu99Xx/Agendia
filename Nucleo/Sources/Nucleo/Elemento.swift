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

    /// El calendario principal de muchas cuentas se llama como la dirección de correo, que no cabe ni dice nada.
    public var nombreVisible: String {
        guard nombre.contains("@") else { return nombre }
        return nombre == cuenta ? "Principal" : String(nombre.prefix { $0 != "@" })
    }
}

/// Los calendarios de una cuenta, juntos.
public struct Cuentas: Identifiable, Hashable, Sendable {
    public var nombre: String
    public var colecciones: [Coleccion]
    public var id: String { nombre }

    /// Se busca por el nombre o por la cuenta, sin mirar tildes ni mayúsculas.
    public static func agrupar(_ c: [Coleccion], buscando texto: String = "") -> [Cuentas] {
        let t = texto.trimmingCharacters(in: .whitespaces)
        let salen = t.isEmpty ? c : c.filter { x in [x.nombre, x.nombreVisible, x.cuenta].contains { $0.range(of: t, options: [.caseInsensitive, .diacriticInsensitive]) != nil } }
        return Dictionary(grouping: salen, by: \.cuenta).map { k, v in
            Cuentas(nombre: k, colecciones: v.sorted { a, b in
                // El principal, primero.
                let pa = a.nombreVisible == "Principal", pb = b.nombreVisible == "Principal"
                return pa != pb ? pa : a.nombreVisible.localizedStandardCompare(b.nombreVisible) == .orderedAscending
            })
        }.sorted { $0.nombre.localizedStandardCompare($1.nombre) == .orderedAscending }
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
    /// Dónde está el lugar en el mapa, si se sabe.
    public var punto: Punto?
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
    /// Solo en los recordatorios.
    public var prioridad = Prioridad.ninguna
    public var notas: String?
    /// Avisa al llegar a un sitio o al salir.
    public var avisoLugar: AvisoLugar?
    /// Cuándo se completó.
    public var completado: Date?
    /// El identificador que le da el servidor, igual en todos los equipos.
    public var externo: String?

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
    /// La cuenta en la que se puede crear un calendario, si hay alguna. Google y Exchange no dejan.
    var cuentaPropia: String? { get }
    func crearCalendario(nombre: String, tinte: Tinte) throws -> Coleccion
    /// Vuelve a encontrar lo que está vinculado a una nota, aunque haya cambiado de identificador.
    func encontrar(_ v: Vinculo) -> Elemento?
    /// El identificador que le da el servidor.
    func externo(de e: Elemento) -> String?
}

extension FuenteAgenda {
    public func encontrar(_ v: Vinculo) -> Elemento? {
        guard v.tipo == .evento, let d = v.inicio else { return nil }
        let cerca = eventos(desde: d.addingTimeInterval(-86400), hasta: d.addingTimeInterval(86400))
        return cerca.first { v.es($0) } ?? v.parecido(en: cerca)
    }
    public func externo(de e: Elemento) -> String? { e.externo }
}
