import Foundation

public enum Prioridad: Int, Codable, CaseIterable, Sendable {
    case ninguna, baja, media, alta

    public var nombre: String {
        switch self { case .ninguna: "Ninguna"; case .baja: "Baja"; case .media: "Media"; case .alta: "Alta" }
    }
    /// Los recordatorios la guardan del 1 al 9, donde 1 es la más alta y 0 es ninguna.
    public init(escala n: Int) {
        self = switch n { case 1...4: .alta; case 5: .media; case 6...9: .baja; default: .ninguna }
    }
    public var escala: Int {
        switch self { case .ninguna: 0; case .baja: 9; case .media: 5; case .alta: 1 }
    }
}

public enum Agrupacion: String, CaseIterable, Sendable { case lista, fecha }

/// Unos cuantos recordatorios bajo un mismo título.
public struct GrupoRecordatorios: Identifiable, Hashable, Sendable {
    public var id: String
    public var titulo: String
    public var lista: Coleccion?
    public var elementos: [Elemento]

    /// Los grupos vacíos no salen.
    public static func agrupar(_ todos: [Elemento], por orden: Agrupacion, listas: [Coleccion], ahora: Date, calendario: Calendar = .current) -> [GrupoRecordatorios] {
        let e = todos.sorted(by: antes)
        switch orden {
        case .lista:
            let g = Dictionary(grouping: e, by: \.coleccion.id)
            return listas.compactMap { l in g[l.id].map { GrupoRecordatorios(id: "lista-\(l.id)", titulo: l.nombre, lista: l, elementos: $0) } }
        case .fecha:
            let g = Dictionary(grouping: e) { x in x.inicio.map { min(max(Cuando.dias(de: ahora, a: $0, calendario), -1), 2) } ?? 3 }
            return [(-1, "Atrasados"), (0, "Hoy"), (1, "Mañana"), (2, "Más adelante"), (3, "Sin fecha")].compactMap { n, t in
                g[n].map { GrupoRecordatorios(id: "fecha-\(n)", titulo: t, elementos: $0) }
            }
        }
    }

    /// Por fecha, con lo que no tiene al final; después por prioridad y por nombre.
    static func antes(_ a: Elemento, _ b: Elemento) -> Bool {
        let x = a.inicio ?? .distantFuture, y = b.inicio ?? .distantFuture
        if x != y { return x < y }
        if a.prioridad != b.prioridad { return a.prioridad.rawValue > b.prioridad.rawValue }
        let c = a.titulo.localizedStandardCompare(b.titulo)
        return c == .orderedSame ? a.id < b.id : c == .orderedAscending
    }
}

/// Fechas como se dicen: «Hoy, 8:00», «Lunes 4», «8 ene».
public enum Cuando {
    public static func dias(de a: Date, a b: Date, _ cal: Calendar) -> Int {
        cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day ?? 0
    }

    public static func texto(_ fecha: Date, conHora: Bool, ahora: Date, calendario cal: Calendar = .current, idioma: Locale = .current) -> String {
        let n = dias(de: ahora, a: fecha, cal)
        var f = Date.FormatStyle(locale: idioma, calendar: cal, timeZone: cal.timeZone)
        let dia: String
        switch n {
        case -1: dia = "Ayer"
        case 0: dia = "Hoy"
        case 1: dia = "Mañana"
        case 2...6:
            let nombre = fecha.formatted(f.weekday(.wide))
            dia = "\(nombre.prefix(1).uppercased())\(nombre.dropFirst()) \(cal.component(.day, from: fecha))"
        default:
            f = f.day().month(.abbreviated)
            if cal.component(.year, from: fecha) != cal.component(.year, from: ahora) { f = f.year() }
            dia = fecha.formatted(f)
        }
        guard conHora else { return dia }
        let c = cal.dateComponents([.hour, .minute], from: fecha)
        return String(format: "%@, %d:%02d", dia, c.hour!, c.minute!)
    }
}

public struct Subtarea: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var texto: String
    public var hecha: Bool
    public init(id: UUID = UUID(), texto: String, hecha: Bool = false) { self.id = id; self.texto = texto; self.hecha = hecha }
}

/// Lo que Agendia añade a un recordatorio y Recordatorios no deja guardar. Se enlaza por sus identificadores.
public struct Anexo: Propio {
    public var id: UUID
    public var local: String
    public var externo: String?
    public var subtareas: [Subtarea]
    public var etiquetas: [String]
    /// La sección de su lista en la que está.
    public var apartado: UUID?
    /// A la hora del aviso suena hasta que se para.
    public var alarma: Bool
    /// Lo que se calcula que ocupa. Recordatorios no lo guarda.
    public var minutos: Int?
    /// El bloque en el que se hará.
    public var bloque: UUID?

    public init(id: UUID = UUID(), local: String, externo: String?, subtareas: [Subtarea] = [], etiquetas: [String] = [], apartado: UUID? = nil, alarma: Bool = false,
                minutos: Int? = nil, bloque: UUID? = nil) {
        self.id = id; self.local = local; self.externo = externo; self.subtareas = subtareas
        self.etiquetas = etiquetas; self.apartado = apartado; self.alarma = alarma
        self.minutos = minutos; self.bloque = bloque
    }

    /// Lo guardado por versiones anteriores no tiene todos los campos.
    public init(from d: any Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        self.init(id: try c.decode(UUID.self, forKey: .id), local: try c.decode(String.self, forKey: .local), externo: try c.decodeIfPresent(String.self, forKey: .externo),
                  subtareas: try c.decodeIfPresent([Subtarea].self, forKey: .subtareas) ?? [], etiquetas: try c.decodeIfPresent([String].self, forKey: .etiquetas) ?? [],
                  apartado: try c.decodeIfPresent(UUID.self, forKey: .apartado), alarma: try c.decodeIfPresent(Bool.self, forKey: .alarma) ?? false,
                  minutos: try c.decodeIfPresent(Int.self, forKey: .minutos), bloque: try c.decodeIfPresent(UUID.self, forKey: .bloque))
    }

    /// No dice nada: no hace falta guardarlo.
    public var vacio: Bool { subtareas.isEmpty && etiquetas.isEmpty && apartado == nil && !alarma && minutos == nil && bloque == nil }

    /// El del servidor manda: es el único que sirve en otro equipo.
    public func es(de e: Elemento) -> Bool {
        if let externo, let otro = e.externo { return externo == otro }
        return local == e.id
    }

    public static let coleccion = "recordatorios"
    public static func antes(_ a: Anexo, _ b: Anexo) -> Bool { a.id.uuidString < b.id.uuidString }

    public var campos: [String: Any] {
        let s = subtareas.map { ["mapValue": ["fields": ["id": ["stringValue": $0.id.uuidString], "texto": ["stringValue": $0.texto], "hecha": ["booleanValue": $0.hecha]]]] }
        var c: [String: Any] = ["local": ["stringValue": local], "subtareas": ["arrayValue": ["values": s]]]
        if let externo { c["externo"] = ["stringValue": externo] }
        if !etiquetas.isEmpty { c["etiquetas"] = ["arrayValue": ["values": etiquetas.map { ["stringValue": $0] }]] }
        if let apartado { c["seccion"] = ["stringValue": apartado.uuidString] }
        if alarma { c["alarma"] = ["booleanValue": true] }
        if let minutos { c["minutos"] = ["integerValue": String(minutos)] }
        if let bloque { c["bloque"] = ["stringValue": bloque.uuidString] }
        return c
    }

    public init?(id: UUID, campos c: [String: Valor]) {
        guard let local = c["local"]?.stringValue else { return nil }
        let s = (c["subtareas"]?.arrayValue?.values ?? []).compactMap { v -> Subtarea? in
            guard let f = v.mapValue?.fields, let id = f["id"]?.stringValue.flatMap(UUID.init(uuidString:)), let t = f["texto"]?.stringValue else { return nil }
            return Subtarea(id: id, texto: t, hecha: f["hecha"]?.booleanValue ?? false)
        }
        self.init(id: id, local: local, externo: c["externo"]?.stringValue, subtareas: s, etiquetas: (c["etiquetas"]?.arrayValue?.values ?? []).compactMap(\.stringValue),
                  apartado: c["seccion"]?.stringValue.flatMap(UUID.init(uuidString:)), alarma: c["alarma"]?.booleanValue ?? false,
                  minutos: c["minutos"]?.integerValue.flatMap(Int.init), bloque: c["bloque"]?.stringValue.flatMap(UUID.init(uuidString:)))
    }
}

/// De dónde salen los recordatorios y dónde se escriben.
@MainActor
public protocol FuenteRecordatorios: AnyObject {
    func listas() -> [Coleccion]
    /// Todo lo pendiente y lo que se ha completado hoy.
    func recordatorios() async -> [Elemento]
    /// Lo completado antes de hoy, lo último primero.
    func completados(en lista: String?, limite: Int) async -> [Elemento]
    /// La lista en la que se crea si no se elige otra.
    var listaHabitual: Coleccion? { get }
    func crearRecordatorio(_ e: Elemento) throws -> Elemento
    /// Solo escribe lo que ha cambiado respecto a `original`.
    func guardarRecordatorio(_ e: Elemento, original: Elemento) throws -> Elemento
    func borrarRecordatorio(_ e: Elemento) throws
    func crearLista(nombre: String, tinte: Tinte) throws -> Coleccion
    func guardarLista(_ l: Coleccion) throws
    func borrarLista(_ l: Coleccion) throws
}
