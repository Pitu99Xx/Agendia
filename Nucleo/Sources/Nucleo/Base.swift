import Foundation

/// Un dato que tienen todas las fichas de una base: cómo se llama y qué cabe en él.
public struct Propiedad: Codable, Hashable, Identifiable, Sendable {
    public enum Tipo: String, Codable, CaseIterable, Sendable {
        case texto, numero, seleccion, etiquetas, fecha, casilla, enlace, archivo
        public var nombre: String {
            switch self { case .texto: "Texto"; case .numero: "Número"; case .seleccion: "Selección"; case .etiquetas: "Etiquetas"; case .fecha: "Fecha"; case .casilla: "Casilla"; case .enlace: "Enlace web"; case .archivo: "Archivo" }
        }
        public var conOpciones: Bool { self == .seleccion || self == .etiquetas }
        public var filtra: Bool { conOpciones || self == .casilla }
    }
    public struct Opcion: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var nombre: String
        /// El lugar en la paleta.
        public var color: Int
        public init(id: UUID = UUID(), _ nombre: String, _ color: Int = 0) { self.id = id; self.nombre = nombre; self.color = color }
        public var tinte: Tinte { Periodo.paleta[min(max(color, 0), Periodo.paleta.count - 1)] }
    }
    public var id: UUID
    public var nombre: String
    public var tipo: Tipo
    public var opciones: [Opcion]
    /// Las opciones van una detrás de otra, de lo que no ha empezado a lo terminado.
    public var pasos: Bool
    /// No se ve en la tabla ni en las tarjetas; en la ficha, sí.
    public var oculta: Bool

    public init(id: UUID = UUID(), _ nombre: String, _ tipo: Tipo, _ opciones: [Opcion] = [], pasos: Bool = false, oculta: Bool = false) {
        self.id = id; self.nombre = nombre; self.tipo = tipo; self.opciones = opciones; self.pasos = pasos; self.oculta = oculta
    }

    /// Las que tiene puestas una ficha, sin las que ya no existen.
    public func elegidas(_ d: Dato?) -> [Opcion] {
        guard tipo.conOpciones, let d else { return [] }
        let r = d.opciones.compactMap { id in opciones.first { $0.id == id } }
        return tipo == .seleccion ? Array(r.prefix(1)) : r
    }
    /// Cuánto lleva un paso: nada, en ello o terminado.
    public func avance(_ o: Opcion) -> Int { opciones.first?.id == o.id ? 0 : opciones.last?.id == o.id ? 2 : 1 }

    public func vacia(_ d: Dato?) -> Bool {
        guard let d else { return true }
        return switch tipo {
        case .texto, .enlace: d.escrito.isEmpty
        case .numero: d.valor == nil
        case .seleccion, .etiquetas: elegidas(d).isEmpty
        case .fecha: d.dia == nil
        case .casilla: !d.hecha
        case .archivo: d.adjunto == nil
        }
    }

    var campos: [String: Any] {
        var c: [String: Any] = ["id": ["stringValue": id.uuidString], "nombre": ["stringValue": nombre], "tipo": ["stringValue": tipo.rawValue]]
        if !opciones.isEmpty { c["opciones"] = Valor.mapas(opciones.map { ["id": ["stringValue": $0.id.uuidString], "nombre": ["stringValue": $0.nombre], "color": ["integerValue": String($0.color)]] }) }
        if pasos { c["pasos"] = ["booleanValue": true] }
        if oculta { c["oculta"] = ["booleanValue": true] }
        return c
    }
    init?(_ c: [String: Valor]) {
        guard let id = c["id"]?.uuid else { return nil }
        // Un tipo de una versión posterior se enseña como texto.
        self.init(id: id, c["nombre"]?.stringValue ?? "", c["tipo"]?.stringValue.flatMap(Tipo.init) ?? .texto,
                  (c["opciones"]?.mapas ?? []).compactMap { o in o["id"]?.uuid.map { Opcion(id: $0, o["nombre"]?.stringValue ?? "", o["color"]?.integerValue.flatMap(Int.init) ?? 0) } },
                  pasos: c["pasos"]?.booleanValue ?? false, oculta: c["oculta"]?.booleanValue ?? false)
    }
}

/// Lo que una ficha tiene en una propiedad. Cada tipo usa lo suyo: al cambiar de tipo y volver, no se ha perdido nada.
public struct Dato: Codable, Hashable, Sendable {
    public var texto: String?
    public var numero: Double?
    public var opciones: [UUID]
    /// El número de día de `Almanaque`: no depende de la zona horaria.
    public var dia: Int?
    public var hecha: Bool
    public var adjunto: Adjunto?

    public init(texto: String? = nil, numero: Double? = nil, opciones: [UUID] = [], dia: Int? = nil, hecha: Bool = false, adjunto: Adjunto? = nil) {
        self.texto = texto; self.numero = numero; self.opciones = opciones; self.dia = dia; self.hecha = hecha; self.adjunto = adjunto
    }

    public var escrito: String { texto.flatMap { $0.isEmpty ? nil : $0 } ?? numero.map(Self.escribir) ?? "" }
    public var valor: Double? { numero ?? texto.flatMap(Self.leer) }

    /// «1.234,5», «12.5», «30 €»…
    public static func leer(_ t: String) -> Double? {
        var s = t.filter { !$0.isWhitespace && $0 != "€" && $0 != "$" && $0 != "%" }
        if s.contains(",") { s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
        else if s.range(of: #"^-?\d{1,3}(\.\d{3})+$"#, options: .regularExpression) != nil { s = s.replacingOccurrences(of: ".", with: "") }
        guard s.range(of: #"^-?\d*\.?\d+$|^-?\d+\.$"#, options: .regularExpression) != nil, let n = Double(s), n.isFinite else { return nil }
        return n
    }
    /// Sin puntos en los miles de cuatro cifras, que casi siempre son años.
    public static func escribir(_ n: Double) -> String {
        n.formatted(.number.precision(.fractionLength(0...4)).grouping(abs(n) < 10_000 ? .never : .automatic).locale(Locale(identifier: "es_ES")))
    }
    /// Se puede escribir sin «https», y un DOI vale tal cual.
    public static func enlace(_ t: String) -> URL? {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, !s.contains(where: \.isWhitespace) else { return nil }
        if let r = s.range(of: #"^(doi:)?10\.\d{4,9}/"#, options: [.regularExpression, .caseInsensitive]) {
            let d = s[r].lowercased().hasPrefix("doi:") ? String(s.dropFirst(4)) : s
            return URL(string: "https://doi.org/" + d)
        }
        if s.contains("://") { return URL(string: s).flatMap { ["http", "https"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil } }
        return s.contains(".") ? URL(string: "https://" + s) : nil
    }
    /// Lo que se enseña de un enlace: el sitio, o el DOI entero.
    public static func corto(_ t: String) -> String {
        guard let u = enlace(t), let h = u.host() else { return t }
        if h == "doi.org" { return String(u.path(percentEncoded: false).drop { $0 == "/" }) }
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }

    public var vacio: Bool { self == Dato() }

    var campos: [String: Any] {
        var c: [String: Any] = [:]
        if let texto { c["texto"] = ["stringValue": texto] }
        if let numero { c["numero"] = ["doubleValue": numero] }
        if !opciones.isEmpty { c["opciones"] = Valor.ids(opciones) }
        if let dia { c["dia"] = ["integerValue": String(dia)] }
        if hecha { c["hecha"] = ["booleanValue": true] }
        if let adjunto { c["adjunto"] = ["mapValue": ["fields": adjunto.campos]] }
        return c
    }
    init(_ c: [String: Valor]) {
        self.init(texto: c["texto"]?.stringValue, numero: c["numero"]?.doubleValue ?? c["numero"]?.integerValue.flatMap(Double.init), opciones: c["opciones"]?.ids ?? [], dia: c["dia"]?.integerValue.flatMap(Int.init),
                  hecha: c["hecha"]?.booleanValue ?? false, adjunto: c["adjunto"]?.mapValue?.fields.flatMap(Adjunto.init))
    }
}

extension Valor {
    static func mapas(_ x: [[String: Any]]) -> [String: Any] { ["arrayValue": ["values": x.map { ["mapValue": ["fields": $0]] }]] }
    static func ids(_ x: [UUID]) -> [String: Any] { ["arrayValue": ["values": x.map { ["stringValue": $0.uuidString] }]] }
    var mapas: [[String: Valor]] { (arrayValue?.values ?? []).compactMap { $0.mapValue?.fields } }
    var ids: [UUID] { (arrayValue?.values ?? []).compactMap(\.uuid) }
}

/// Una página que en vez de texto tiene fichas. Cada ficha es una página suya, con los datos de estas propiedades.
public struct Base: Codable, Hashable, Sendable {
    public enum Vista: String, Codable, CaseIterable, Sendable {
        case tablero, tabla, lista, calendario
        public var nombre: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    }
    public enum Orden: Codable, Hashable, Sendable { case mano, nombre, propiedad(UUID) }

    public var propiedades: [Propiedad]
    public var vista: Vista
    public var orden: Orden
    public var alReves: Bool
    /// La propiedad de la que salen las columnas del tablero.
    public var grupo: UUID?
    /// La fecha por la que se colocan en el calendario.
    public var dia: UUID?
    public var filtros: [UUID: [UUID]]
    /// El orden puesto a mano.
    public var puestos: [UUID]
    /// Ya se ha elegido con qué empieza.
    public var empezada: Bool

    public init(_ propiedades: [Propiedad] = [], vista: Vista = .tabla, orden: Orden = .mano, alReves: Bool = false, grupo: UUID? = nil, dia: UUID? = nil, filtros: [UUID: [UUID]] = [:], puestos: [UUID] = [], empezada: Bool = false) {
        self.propiedades = propiedades; self.vista = vista; self.orden = orden; self.alReves = alReves; self.grupo = grupo; self.dia = dia; self.filtros = filtros; self.puestos = puestos; self.empezada = empezada
    }

    /// Para filtrar casillas, que no tienen opciones.
    public static let si = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, no = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!

    public func propiedad(_ id: UUID?) -> Propiedad? { id.flatMap { x in propiedades.first { $0.id == x } } }
    public var visibles: [Propiedad] { propiedades.filter { !$0.oculta } }
    public var agrupables: [Propiedad] { propiedades.filter(\.tipo.conOpciones) }
    public var fechas: [Propiedad] { propiedades.filter { $0.tipo == .fecha } }
    /// La elegida o, si no, la primera que son pasos.
    public var columnas: Propiedad? { propiedad(grupo).flatMap { $0.tipo.conOpciones ? $0 : nil } ?? agrupables.first(where: \.pasos) ?? agrupables.first }
    public var calendario: Propiedad? { propiedad(dia).flatMap { $0.tipo == .fecha ? $0 : nil } ?? fechas.first }

    // MARK: Filtrar y ordenar

    /// Los filtros que de verdad quitan algo, en el orden de las propiedades.
    public var activos: [(propiedad: Propiedad, opciones: [UUID])] {
        propiedades.compactMap { p in
            let o = (filtros[p.id] ?? []).filter { id in p.tipo == .casilla ? id == Self.si || id == Self.no : p.tipo.conOpciones && p.opciones.contains { $0.id == id } }
            return o.isEmpty ? nil : (p, o)
        }
    }
    public func cumple(_ n: Nota) -> Bool {
        activos.allSatisfy { p, o in
            let d = n.datos[p.id]
            return p.tipo == .casilla ? o.contains(d?.hecha == true ? Self.si : Self.no) : p.elegidas(d).contains { o.contains($0.id) }
        }
    }
    public mutating func alternar(_ o: UUID, en p: UUID) {
        if let i = filtros[p]?.firstIndex(of: o) { filtros[p]!.remove(at: i) } else { filtros[p, default: []].append(o) }
        if filtros[p]?.isEmpty == true { filtros[p] = nil }
    }

    /// Las que no tienen sitio van al final, la más nueva la última.
    public func aMano(_ f: [Nota]) -> [Nota] {
        let sitio = Dictionary(puestos.enumerated().map { ($1, $0) }) { a, _ in a }
        return f.sorted { a, b in
            switch (sitio[a.id], sitio[b.id]) {
            case let (x?, y?): x < y
            case (_?, nil): true
            case (nil, _?): false
            default: (a.creada, a.id.uuidString) < (b.creada, b.id.uuidString)
            }
        }
    }

    private enum Clave { case numero(Double), texto(String) }
    private func clave(_ n: Nota) -> Clave? {
        switch orden {
        case .mano: return nil
        case .nombre: return n.titulo.isEmpty ? nil : .texto(n.titulo)
        case .propiedad(let id):
            guard let p = propiedad(id), let d = n.datos[id] ?? (p.tipo == .casilla ? Dato() : nil) else { return nil }
            switch p.tipo {
            case .texto, .enlace: return d.escrito.isEmpty ? nil : .texto(d.escrito)
            case .numero: return d.valor.map { .numero($0) }
            case .fecha: return d.dia.map { .numero(Double($0)) }
            case .casilla: return .numero(d.hecha ? 1 : 0)
            case .archivo: return d.adjunto.map { .texto($0.archivo) }
            case .seleccion, .etiquetas: return p.elegidas(d).first.flatMap { o in p.opciones.firstIndex(of: o) }.map { .numero(Double($0)) }
            }
        }
    }
    /// Las fichas que se ven, en su orden. Las que no tienen el dato van al final, se ordene como se ordene.
    public func ver(_ f: [Nota]) -> [Nota] {
        let m = aMano(f.filter(cumple))
        guard orden != .mano else { return m }
        return m.enumerated().map { ($0, $1, clave($1)) }.sorted { a, b in
            switch (a.2, b.2) {
            case (nil, nil): return a.0 < b.0
            case (_?, nil): return true
            case (nil, _?): return false
            case let (.numero(x)?, .numero(y)?): return x == y ? a.0 < b.0 : (x < y) != alReves
            case let (.texto(x)?, .texto(y)?):
                let c = x.localizedStandardCompare(y)
                return c == .orderedSame ? a.0 < b.0 : (c == .orderedAscending) != alReves
            default: return a.0 < b.0
            }
        }.map(\.1)
    }
    /// Por la misma otra vez, al revés.
    public mutating func ordenar(_ o: Orden) { if orden == o, o != .mano { alReves.toggle() } else { orden = o; alReves = false } }

    // MARK: Tablero

    public struct Grupo: Identifiable, Hashable, Sendable {
        /// Sin opción, las que no tienen ninguna.
        public var opcion: Propiedad.Opcion?
        public var fichas: [Nota]
        public var id: UUID { opcion?.id ?? Base.no }
    }
    /// Una ficha con varias etiquetas sale en la columna de cada una.
    public func grupos(_ f: [Nota]) -> [Grupo] {
        guard let p = columnas else { return [] }
        let v = ver(f), solo = filtros[p.id].map { s in s.filter { id in p.opciones.contains { $0.id == id } } } ?? []
        let sin = v.filter { p.elegidas($0.datos[p.id]).isEmpty }
        return p.opciones.filter { solo.isEmpty || solo.contains($0.id) }.map { o in Grupo(opcion: o, fichas: v.filter { p.elegidas($0.datos[p.id]).contains(o) }) } + (sin.isEmpty ? [] : [Grupo(opcion: nil, fichas: sin)])
    }
    /// Lo que queda en la ficha al pasarla de una columna a otra.
    public func pasar(_ d: Dato?, _ p: Propiedad, de a: UUID?, a b: UUID?) -> Dato {
        var d = d ?? Dato()
        guard a != b else { return d }
        if p.tipo == .seleccion { d.opciones = b.map { [$0] } ?? []; return d }
        let i = a.flatMap { d.opciones.firstIndex(of: $0) }
        if let i { d.opciones.remove(at: i) }
        if let b { if !d.opciones.contains(b) { d.opciones.insert(b, at: min(i ?? d.opciones.count, d.opciones.count)) } } else { d.opciones = [] }
        return d
    }
    /// Delante de una o, si no, detrás de otra.
    public mutating func colocar(_ id: UUID, antesDe a: UUID?, detrasDe b: UUID?, todas: [Nota]) {
        var o = aMano(todas).map(\.id)
        o.removeAll { $0 == id }
        if let i = a.flatMap(o.firstIndex) { o.insert(id, at: i) } else if let i = b.flatMap(o.firstIndex) { o.insert(id, at: i + 1) } else { o.append(id) }
        puestos = o
    }

    /// Con qué nace una ficha: lo de su columna o su día, lo que se está filtrando y, si hay pasos, el primero.
    public func datosNuevos(opcion: UUID? = nil, dia: Int? = nil) -> [UUID: Dato] {
        var d: [UUID: Dato] = [:]
        for p in propiedades where p.pasos && p.tipo == .seleccion { if let o = p.opciones.first { d[p.id] = Dato(opciones: [o.id]) } }
        for (p, o) in activos { d[p.id] = p.tipo == .casilla ? (o == [Self.si] ? Dato(hecha: true) : nil) : Dato(opciones: [o[0]]) }
        if let p = columnas, let opcion { d[p.id] = opcion == Self.no ? nil : Dato(opciones: [opcion]) }
        if let p = calendario, let dia { d[p.id] = Dato(dia: dia) }
        return d
    }

    // MARK: Propiedades

    private func libre(_ n: String) -> String {
        let hay = Set(propiedades.map(\.nombre))
        var i = 2, s = n
        while hay.contains(s) { s = "\(n) \(i)"; i += 1 }
        return s
    }
    @discardableResult public mutating func anadir(_ t: Propiedad.Tipo) -> Propiedad {
        let p = Propiedad(libre(t.nombre), t)
        propiedades.append(p)
        return p
    }
    public mutating func cambiar(_ id: UUID, _ f: (inout Propiedad) -> Void) {
        guard let i = propiedades.firstIndex(where: { $0.id == id }) else { return }
        f(&propiedades[i])
        if let q = filtros[id] {
            let p = propiedades[i], r = q.filter { o in p.tipo == .casilla ? o == Self.si || o == Self.no : p.tipo.conOpciones && p.opciones.contains { $0.id == o } }
            filtros[id] = r.isEmpty ? nil : r
        }
    }
    public mutating func quitar(_ id: UUID) {
        propiedades.removeAll { $0.id == id }
        filtros[id] = nil
        if orden == .propiedad(id) { orden = .mano; alReves = false }
        if grupo == id { grupo = nil }
        if dia == id { dia = nil }
    }
    /// Si ya hay una que se llama así, es esa.
    public mutating func opcion(_ nombre: String, en id: UUID) -> Propiedad.Opcion? {
        let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty, let i = propiedades.firstIndex(where: { $0.id == id }) else { return nil }
        if let o = propiedades[i].opciones.first(where: { $0.nombre.sencillo == n.sencillo }) { return o }
        let usados = propiedades[i].opciones.map(\.color), c = Periodo.paleta.indices.min { a, b in usados.filter { $0 == a }.count < usados.filter { $0 == b }.count }!
        let o = Propiedad.Opcion(n, c)
        propiedades[i].opciones.append(o)
        return o
    }

    // MARK: Guardar

    var campos: [String: Any] {
        var c: [String: Any] = ["propiedades": Valor.mapas(propiedades.map(\.campos)), "vista": ["stringValue": vista.rawValue]]
        switch orden { case .mano: break; case .nombre: c["orden"] = ["stringValue": "nombre"]; case .propiedad(let id): c["orden"] = ["stringValue": id.uuidString] }
        if alReves { c["alReves"] = ["booleanValue": true] }
        if let grupo { c["grupo"] = ["stringValue": grupo.uuidString] }
        if let dia { c["dia"] = ["stringValue": dia.uuidString] }
        if !filtros.isEmpty { c["filtros"] = ["mapValue": ["fields": Dictionary(uniqueKeysWithValues: filtros.map { ($0.key.uuidString, Valor.ids($0.value)) })]] }
        if !puestos.isEmpty { c["puestos"] = Valor.ids(puestos) }
        if empezada { c["empezada"] = ["booleanValue": true] }
        return c
    }
    init(_ c: [String: Valor]) {
        let o = c["orden"]?.stringValue
        self.init((c["propiedades"]?.mapas ?? []).compactMap(Propiedad.init), vista: c["vista"]?.stringValue.flatMap(Vista.init) ?? .tabla,
                  orden: o == "nombre" ? .nombre : o.flatMap(UUID.init(uuidString:)).map { .propiedad($0) } ?? .mano, alReves: c["alReves"]?.booleanValue ?? false, grupo: c["grupo"]?.uuid, dia: c["dia"]?.uuid,
                  filtros: Dictionary((c["filtros"]?.mapValue?.fields ?? [:]).compactMap { k, v in UUID(uuidString: k).map { ($0, v.ids) } }) { a, _ in a }, puestos: c["puestos"]?.ids ?? [], empezada: c["empezada"]?.booleanValue ?? false)
    }

    // MARK: Con qué empezar

    public struct Inicio: Identifiable, Sendable {
        public var nombre: String, icono: String, detalle: String, base: Base
        public var id: String { nombre }
    }
    public static var inicios: [Inicio] {
        func pasos(_ n: [String]) -> Propiedad { Propiedad("Estado", .seleccion, n.map { Propiedad.Opcion($0) }, pasos: true) }
        func nueva(_ p: [Propiedad], _ v: Vista) -> Base { Base(p, vista: v, empezada: true) }
        return [
            Inicio(nombre: "Proyectos", icono: "rectangle.split.3x1", detalle: "Estado, ámbito y fecha", base: nueva([
                pasos(["Por empezar", "En curso", "Terminado"]),
                Propiedad("Ámbito", .etiquetas, [Propiedad.Opcion("Universidad", 1), Propiedad.Opcion("Trabajo", 2), Propiedad.Opcion("Personal", 0), Propiedad.Opcion("Viajes", 3), Propiedad.Opcion("Casa", 4)]), Propiedad("Fecha", .fecha)], .tablero)),
            Inicio(nombre: "Bibliografía", icono: "doc", detalle: "Autores, año, tema y enlace", base: nueva([
                Propiedad("Autores", .texto), Propiedad("Año", .numero), Propiedad("Tema", .etiquetas), Propiedad("Enlace", .enlace), Propiedad("Archivo", .archivo)], .tabla)),
            Inicio(nombre: "Congresos", icono: "calendar", detalle: "Fechas, lugar y plazo de envío", base: nueva([
                Propiedad("Empieza", .fecha), Propiedad("Termina", .fecha), Propiedad("Lugar", .texto), Propiedad("Plazo de envío", .fecha), pasos(["Por enviar", "Enviado", "Aceptado"])], .tabla)),
            Inicio(nombre: "Lecturas", icono: "book.closed", detalle: "Autor, estado y valoración", base: nueva([
                Propiedad("Autor", .texto), pasos(["Por leer", "Leyendo", "Leído"]), Propiedad("Valoración", .seleccion, [Propiedad.Opcion("Imprescindible", 3), Propiedad.Opcion("Buena", 0), Propiedad.Opcion("Regular", 2)])], .tablero)),
            Inicio(nombre: "Compras", icono: "bag", detalle: "Precio, tienda y estado", base: nueva([
                Propiedad("Precio", .numero), Propiedad("Tienda", .etiquetas), pasos(["Por comprar", "Pedido", "Comprado"])], .lista)),
        ]
    }
}
