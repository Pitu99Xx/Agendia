import Foundation

/// Avisar al llegar a un sitio o al salir de él.
public struct AvisoLugar: Codable, Hashable, Sendable {
    public var nombre: String
    public var latitud, longitud: Double
    /// En metros.
    public var radio: Double
    public var alLlegar: Bool

    public init(nombre: String, latitud: Double, longitud: Double, radio: Double = 250, alLlegar: Bool = true) {
        self.nombre = nombre; self.latitud = latitud; self.longitud = longitud; self.radio = radio; self.alLlegar = alLlegar
    }

    public static let radios = [100.0, 250, 500]
    public var texto: String { (alLlegar ? "Al llegar a " : "Al salir de ") + nombre }
    public func esMismoSitio(_ o: AvisoLugar) -> Bool { abs(latitud - o.latitud) < 0.0002 && abs(longitud - o.longitud) < 0.0002 }
}

/// Una sección dentro de una lista. Es de Agendia: Recordatorios no deja ver las suyas a otras apps.
public struct Apartado: Propio {
    public var id: UUID
    public var lista: String
    /// Por si la lista cambia de identificador al sincronizar.
    public var nombreLista: String
    public var nombre: String
    public var orden: Int
    public var plegado: Bool

    public init(id: UUID = UUID(), lista: String, nombreLista: String, nombre: String, orden: Int, plegado: Bool = false) {
        self.id = id; self.lista = lista; self.nombreLista = nombreLista; self.nombre = nombre; self.orden = orden; self.plegado = plegado
    }

    /// El identificador manda. El nombre solo vale si ya no hay ninguna lista con ese identificador.
    public func es(de l: Coleccion, entre todas: [Coleccion]) -> Bool {
        lista == l.id || nombreLista == l.nombre && !todas.contains { $0.id == lista }
    }

    public static let coleccion = "secciones"
    public static func antes(_ a: Self, _ b: Self) -> Bool { (a.orden, a.id.uuidString) < (b.orden, b.id.uuidString) }

    public var campos: [String: Any] {
        ["lista": ["stringValue": lista], "nombreLista": ["stringValue": nombreLista], "nombre": ["stringValue": nombre],
         "orden": ["integerValue": String(orden)], "plegado": ["booleanValue": plegado]]
    }
    public init?(id: UUID, campos c: [String: Valor]) {
        guard let l = c["lista"]?.stringValue, let n = c["nombre"]?.stringValue else { return nil }
        self.init(id: id, lista: l, nombreLista: c["nombreLista"]?.stringValue ?? "", nombre: n, orden: c["orden"]?.integerValue.flatMap(Int.init) ?? 0, plegado: c["plegado"]?.booleanValue ?? false)
    }
}

public enum Plazo: String, Codable, CaseIterable, Sendable {
    case atrasados, hoy, semana, mes, conFecha, sinFecha

    public var nombre: String {
        switch self {
        case .atrasados: "Atrasados"
        case .hoy: "Hoy"
        case .semana: "Próximos 7 días"
        case .mes: "Próximos 30 días"
        case .conFecha: "Con fecha"
        case .sinFecha: "Sin fecha"
        }
    }

    func entra(_ e: Elemento, _ ahora: Date, _ cal: Calendar) -> Bool {
        guard let i = e.inicio else { return self == .sinFecha }
        let n = Cuando.dias(de: ahora, a: i, cal)
        switch self {
        case .atrasados: return n < 0
        case .hoy: return n == 0
        case .semana: return (0..<7).contains(n)
        case .mes: return (0..<30).contains(n)
        case .conFecha: return true
        case .sinFecha: return false
        }
    }
}

/// Una lista inteligente: no guarda recordatorios, enseña los que cumplen sus condiciones.
public struct Filtro: Propio {
    public var id: UUID
    public var nombre: String
    public var color: Int
    /// Hay que cumplir todas las condiciones, o basta con una.
    public var todas: Bool
    /// Cada condición, o nada si está apagada.
    public var plazo: Plazo?
    public var etiqueta: String?
    public var prioridad: Prioridad?
    public var lista: String?

    public init(id: UUID = UUID(), nombre: String = "", color: Int = 0, todas: Bool = true, plazo: Plazo? = nil, etiqueta: String? = nil, prioridad: Prioridad? = nil, lista: String? = nil) {
        self.id = id; self.nombre = nombre; self.color = color; self.todas = todas
        self.plazo = plazo; self.etiqueta = etiqueta; self.prioridad = prioridad; self.lista = lista
    }

    public var tinte: Tinte { Periodo.paleta[min(max(color, 0), Periodo.paleta.count - 1)] }
    public var vacio: Bool { plazo == nil && etiqueta == nil && prioridad == nil && lista == nil }

    public func entra(_ e: Elemento, etiquetas: [String], ahora: Date, calendario: Calendar = .current) -> Bool {
        var r: [Bool] = []
        if let plazo { r.append(plazo.entra(e, ahora, calendario)) }
        if let etiqueta { r.append(etiquetas.contains(etiqueta)) }
        if let prioridad { r.append(e.prioridad == prioridad) }
        if let lista { r.append(e.coleccion.id == lista) }
        return !r.isEmpty && (todas ? !r.contains(false) : r.contains(true))
    }

    public static let coleccion = "listasInteligentes"
    public static func antes(_ a: Self, _ b: Self) -> Bool {
        let c = a.nombre.localizedStandardCompare(b.nombre)
        return c == .orderedSame ? a.id.uuidString < b.id.uuidString : c == .orderedAscending
    }

    public var campos: [String: Any] {
        var c: [String: Any] = ["nombre": ["stringValue": nombre], "color": ["integerValue": String(color)], "todas": ["booleanValue": todas]]
        if let plazo { c["plazo"] = ["stringValue": plazo.rawValue] }
        if let etiqueta { c["etiqueta"] = ["stringValue": etiqueta] }
        if let prioridad { c["prioridad"] = ["integerValue": String(prioridad.rawValue)] }
        if let lista { c["lista"] = ["stringValue": lista] }
        return c
    }
    public init?(id: UUID, campos c: [String: Valor]) {
        guard let n = c["nombre"]?.stringValue else { return nil }
        self.init(id: id, nombre: n, color: c["color"]?.integerValue.flatMap(Int.init) ?? 0, todas: c["todas"]?.booleanValue ?? true,
                  plazo: c["plazo"]?.stringValue.flatMap(Plazo.init), etiqueta: c["etiqueta"]?.stringValue,
                  prioridad: c["prioridad"]?.integerValue.flatMap(Int.init).flatMap(Prioridad.init), lista: c["lista"]?.stringValue)
    }
}
