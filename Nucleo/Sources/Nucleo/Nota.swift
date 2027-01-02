import Foundation

/// Lo que se recuerda de un evento o de un recordatorio para volver a encontrarlo desde una nota.
public struct Vinculo: Codable, Hashable, Identifiable, Sendable {
    public enum Tipo: String, Codable, Sendable { case evento, recordatorio }
    public var id: UUID
    public var tipo: Tipo
    /// Sin la fecha que distingue a los de una serie.
    public var local: String
    /// El que asigna el servidor, igual en todos los equipos.
    public var externo: String?
    public var titulo: String
    public var inicio: Date?
    public var sinHora: Bool
    /// Vale para toda la serie, no solo para un día.
    public var serie: Bool
    public var repetido: Bool

    public init(id: UUID = UUID(), tipo: Tipo, local: String, externo: String? = nil, titulo: String, inicio: Date? = nil, sinHora: Bool = false, serie: Bool = false, repetido: Bool = false) {
        self.id = id; self.tipo = tipo; self.local = local; self.externo = externo
        self.titulo = titulo; self.inicio = inicio; self.sinHora = sinHora; self.serie = serie; self.repetido = repetido
    }

    public init(_ e: Elemento, externo: String? = nil, serie: Bool = false) {
        self.init(tipo: e.tipo == .recordatorio ? .recordatorio : .evento, local: e.base, externo: externo ?? e.externo, titulo: e.titulo,
                  inicio: e.inicio, sinHora: e.sinHora, serie: serie && e.repetido, repetido: e.repetido && e.tipo != .recordatorio)
    }

    /// Es este mismo, o uno de su serie.
    public func es(_ e: Elemento, calendario cal: Calendar = .current) -> Bool {
        guard (e.tipo == .recordatorio) == (tipo == .recordatorio), local == e.base || externo != nil && externo == e.externo else { return false }
        guard repetido, !serie, let a = inicio, let b = e.inicio else { return true }
        return cal.isDate(a, inSameDayAs: b)
    }

    /// Si se ha borrado y recuperado, o ha cambiado de cuenta, tiene otro identificador. Solo vale si no hay duda.
    public func parecido(en lista: [Elemento]) -> Elemento? {
        let x = lista.filter { ($0.tipo == .recordatorio) == (tipo == .recordatorio) && $0.titulo == titulo && $0.inicio == inicio }
        return Set(x.map(\.base)).count == 1 ? x.first : nil
    }

    /// Lo último que se sabe de él. Devuelve si algo ha cambiado.
    @discardableResult public mutating func alDia(_ e: Elemento, externo: String? = nil) -> Bool {
        var n = self
        n.local = e.base; n.titulo = e.titulo; n.sinHora = e.sinHora
        n.externo = externo ?? e.externo ?? n.externo
        if !serie { n.inicio = e.inicio }
        defer { self = n }
        return n != self
    }

    var campos: [String: Any] {
        var c: [String: Any] = ["id": ["stringValue": id.uuidString], "tipo": ["stringValue": tipo.rawValue], "local": ["stringValue": local], "titulo": ["stringValue": titulo]]
        if let externo { c["externo"] = ["stringValue": externo] }
        if let inicio { c["inicio"] = Valor.fecha(inicio) }
        if sinHora { c["sinHora"] = ["booleanValue": true] }
        if serie { c["serie"] = ["booleanValue": true] }
        if repetido { c["repetido"] = ["booleanValue": true] }
        return c
    }
    init?(_ c: [String: Valor]) {
        guard let t = c["tipo"]?.stringValue.flatMap(Tipo.init), let l = c["local"]?.stringValue else { return nil }
        self.init(id: c["id"]?.uuid ?? UUID(), tipo: t, local: l, externo: c["externo"]?.stringValue, titulo: c["titulo"]?.stringValue ?? "", inicio: c["inicio"]?.fecha,
                  sinHora: c["sinHora"]?.booleanValue ?? false, serie: c["serie"]?.booleanValue ?? false, repetido: c["repetido"]?.booleanValue ?? false)
    }
}

extension Elemento {
    /// Los de una serie comparten identificador; lo que va detrás de la barra es el día.
    public var base: String { String(id.prefix { $0 != "|" }) }
}

extension Valor {
    static func fecha(_ d: Date) -> [String: Any] { ["integerValue": String(Int(d.timeIntervalSince1970.rounded()))] }
    var fecha: Date? { integerValue.flatMap(Double.init).map(Date.init(timeIntervalSince1970:)) }
    var uuid: UUID? { stringValue.flatMap(UUID.init(uuidString:)) }
}

/// Un trozo de una página.
public struct Bloque: Codable, Hashable, Identifiable, Sendable {
    public enum Clase: String, Codable, CaseIterable, Sendable {
        case texto, encabezado, apartado, punto, numero, tarea, cita, aviso, codigo, separador, vinculo, pagina, tabla, imagen, archivo
        /// Al pulsar Intro, el siguiente es igual.
        public var sigue: Bool { [.punto, .numero, .tarea].contains(self) }
        public var escribe: Bool { ![.separador, .vinculo, .pagina].contains(self) && !conCuerpo }
        /// Tiene dentro algo que cuesta rehacer: antes de borrarlo, se elige.
        public var conCuerpo: Bool { [.tabla, .imagen, .archivo].contains(self) }
        /// Se puede meter dentro del anterior con el tabulador.
        public var anida: Bool { sigue }
    }
    public var id: UUID
    public var clase: Clase
    public var texto: String
    public var hecha: Bool
    public var nivel: Int
    public var vinculo: Vinculo?
    public var pagina: UUID?
    public var tabla: Tabla?
    /// De una imagen, `texto` es el pie.
    public var adjunto: Adjunto?
    /// Lo que se lee mientras está vacío. Lo ponen las plantillas.
    public var pista: String?

    public init(id: UUID = UUID(), _ clase: Clase = .texto, _ texto: String = "", hecha: Bool = false, nivel: Int = 0, vinculo: Vinculo? = nil, pagina: UUID? = nil, tabla: Tabla? = nil, adjunto: Adjunto? = nil, pista: String? = nil) {
        self.id = id; self.clase = clase; self.texto = texto; self.hecha = hecha; self.nivel = nivel; self.vinculo = vinculo; self.pagina = pagina
        self.tabla = tabla; self.adjunto = adjunto; self.pista = pista
    }

    public static let nivelMaximo = 4
    public var vacio: Bool { clase == .texto && pista == nil && texto.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// «# », «- », «1. », «[] »… al principio de una línea dicen qué es. Devuelve la clase y lo que queda.
    public static func atajo(_ t: String) -> (clase: Clase, resto: String, hecha: Bool)? {
        if t == "---" || t == "—-" { return (.separador, "", false) }
        for (p, c, h) in [("## ", Clase.apartado, false), ("# ", .encabezado, false), ("[x] ", .tarea, true), ("[ ] ", .tarea, false), ("[] ", .tarea, false), ("- ", .punto, false), ("* ", .punto, false),
                          ("• ", .punto, false), ("> ", .cita, false), ("! ", .aviso, false), ("```", .codigo, false)] where t.hasPrefix(p) {
            return (c, String(t.dropFirst(p.count)), h)
        }
        let n = t.prefix { $0.isNumber }
        if (1...3).contains(n.count), t.dropFirst(n.count).hasPrefix(". ") { return (.numero, String(t.dropFirst(n.count + 2)), false) }
        return nil
    }

    /// Todo lo que lleva escrito, también dentro de la tabla o en el nombre del archivo.
    public var textos: [String] { [texto] + (tabla?.textos ?? []) + (adjunto.map { [$0.archivo] } ?? []) }

    /// Un texto pegado, con un bloque por línea. Varias líneas seguidas con tabuladores son una tabla.
    public static func partir(_ t: String) -> [Bloque] {
        var salida: [Bloque] = [], codigo: [String]?
        let lineas = Tabla.lineas(t)
        var salta = 0
        for (i, linea) in lineas.enumerated() where i >= salta {
            if linea.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                if let c = codigo { salida.append(Bloque(.codigo, c.joined(separator: "\n"))); codigo = nil } else { codigo = [] }
                continue
            }
            if codigo != nil { codigo!.append(linea); continue }
            let seguidas = lineas[i...].prefix { $0.contains("\t") && !$0.allSatisfy(\.isWhitespace) }
            // Si todas empiezan por un tabulador, es una sangría.
            let cuantos = Set(seguidas.map { $0.filter { $0 == "\t" }.count })
            if seguidas.count > 1, cuantos.count == 1, !seguidas.allSatisfy({ $0.hasPrefix("\t") }), cuantos != [1] || !linea.hasPrefix("\t"), let x = Tabla(seguidas.map { $0.components(separatedBy: "\t") }) {
                salida.append(Bloque(.tabla, tabla: x)); salta = i + seguidas.count
                continue
            }
            let sin = linea.drop { $0 == " " || $0 == "\t" }
            guard !sin.isEmpty else { continue }
            let nivel = linea.prefix(linea.count - sin.count).reduce(0) { $0 + ($1 == "\t" ? 2 : 1) } / 2
            var s = String(sin), h = false, c = Clase.texto
            if let a = atajo(s) {
                (c, s, h) = (a.clase, a.resto, a.hecha)
                // «- [ ] » es una tarea.
                if c == .punto, let b = atajo(s), b.clase == .tarea { (c, s, h) = (b.clase, b.resto, b.hecha) }
            }
            salida.append(Bloque(c, s, hecha: h, nivel: c.anida ? min(nivel, nivelMaximo) : 0))
        }
        if let c = codigo { salida.append(Bloque(.codigo, c.joined(separator: "\n"))) }
        return salida
    }

    /// Como texto, para copiarlo en otra parte.
    public func suelto(numero: Int = 1, paginas: (UUID) -> String? = { _ in nil }) -> String {
        let s = String(repeating: "  ", count: nivel)
        return switch clase {
        case .texto: texto
        case .encabezado: "# " + texto
        case .apartado: "## " + texto
        case .punto: s + "- " + texto
        case .numero: s + "\(numero). " + texto
        case .tarea: s + (hecha ? "[x] " : "[ ] ") + texto
        case .cita: "> " + texto
        case .aviso: "! " + texto
        case .codigo: "```\n" + texto + "\n```"
        case .separador: "---"
        case .vinculo: vinculo?.titulo ?? ""
        case .pagina: pagina.flatMap(paginas) ?? ""
        case .tabla: tabla?.suelta ?? ""
        case .imagen: texto.isEmpty ? adjunto?.archivo ?? "" : texto
        case .archivo: adjunto?.archivo ?? ""
        }
    }

    var campos: [String: Any] {
        var c: [String: Any] = ["id": ["stringValue": id.uuidString], "clase": ["stringValue": clase.rawValue]]
        if !texto.isEmpty { c["texto"] = ["stringValue": texto] }
        if hecha { c["hecha"] = ["booleanValue": true] }
        if nivel > 0 { c["nivel"] = ["integerValue": String(nivel)] }
        if let vinculo { c["vinculo"] = ["mapValue": ["fields": vinculo.campos]] }
        if let pagina { c["pagina"] = ["stringValue": pagina.uuidString] }
        if let tabla { c["tabla"] = ["mapValue": ["fields": tabla.campos]] }
        if let adjunto { c["adjunto"] = ["mapValue": ["fields": adjunto.campos]] }
        if let pista { c["pista"] = ["stringValue": pista] }
        return c
    }
    init?(_ c: [String: Valor]) {
        guard let id = c["id"]?.uuid else { return nil }
        let tabla = c["tabla"]?.mapValue?.fields.flatMap(Tabla.init), adjunto = c["adjunto"]?.mapValue?.fields.flatMap(Adjunto.init)
        var clase = c["clase"]?.stringValue.flatMap(Clase.init) ?? .texto
        // Una clase de una versión posterior, o a la que le falta lo suyo, se enseña como texto: no se pierde lo escrito.
        if clase == .tabla && tabla == nil || [.imagen, .archivo].contains(clase) && adjunto == nil { clase = .texto }
        self.init(id: id, clase, c["texto"]?.stringValue ?? "", hecha: c["hecha"]?.booleanValue ?? false,
                  nivel: c["nivel"]?.integerValue.flatMap(Int.init) ?? 0, vinculo: c["vinculo"]?.mapValue?.fields.flatMap(Vinculo.init), pagina: c["pagina"]?.uuid, tabla: tabla, adjunto: adjunto, pista: c["pista"]?.stringValue)
    }
}

/// Una página de notas.
public struct Nota: Propio {
    public var id: UUID
    public var titulo: String
    /// La página que la contiene.
    public var madre: UUID?
    public var bloques: [Bloque]
    /// Los que se ven debajo del título.
    public var vinculos: [Vinculo]
    public var creada: Date
    public var cambiada: Date
    /// En la barra lateral, sus subpáginas están recogidas.
    public var plegada: Bool
    // Las páginas guardadas antes de que hubiera plantillas no lo traen.
    private var modelo: Bool?
    /// No es una página más: sirve para empezar otras.
    public var plantilla: Bool { get { modelo == true } set { modelo = newValue ? true : nil } }
    /// En vez de texto, tiene fichas.
    public var base: Base?
    private var valores: [UUID: Dato]?
    /// Lo que tiene en cada propiedad de la base que la contiene.
    public var datos: [UUID: Dato] { get { valores ?? [:] } set { let d = newValue.filter { !$0.value.vacio }; valores = d.isEmpty ? nil : d } }

    public init(id: UUID = UUID(), titulo: String = "", madre: UUID? = nil, bloques: [Bloque] = [], vinculos: [Vinculo] = [], creada: Date = .now, cambiada: Date? = nil, plegada: Bool = false, plantilla: Bool = false, base: Base? = nil, datos: [UUID: Dato] = [:]) {
        self.id = id; self.titulo = titulo; self.madre = madre; self.bloques = bloques; self.vinculos = vinculos
        // Al segundo, que es como se guarda: así lo leído es igual que lo escrito.
        self.creada = Date(timeIntervalSince1970: creada.timeIntervalSince1970.rounded())
        self.cambiada = Date(timeIntervalSince1970: (cambiada ?? creada).timeIntervalSince1970.rounded()); self.plegada = plegada
        self.plantilla = plantilla; self.base = base; self.datos = datos
    }

    public var nombre: String { titulo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Sin título" : titulo }
    /// Los del título y los que están entre el texto.
    public var todosVinculos: [Vinculo] { vinculos + bloques.compactMap(\.vinculo) }
    public var vacia: Bool { base?.empezada != true && titulo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && vinculos.isEmpty && bloques.allSatisfy(\.vacio) }

    /// Los archivos que usa, en el texto o en sus datos.
    public var adjuntos: [Adjunto] { bloques.compactMap(\.adjunto) + datos.values.compactMap(\.adjunto) }

    /// Las primeras líneas, para la tarjeta.
    public var extracto: String {
        var s = ""
        for b in bloques where ![.encabezado, .apartado, .separador, .vinculo, .pagina, .imagen].contains(b.clase) && !(b.clase == .tarea && b.hecha) {
            let t = b.texto.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !t.isEmpty { s += (s.isEmpty ? "" : "\n") + t }
            if s.count > 220 { break }
        }
        return s
    }

    public func contiene(_ t: String) -> Bool { titulo.sencillo.contains(t) || bloques.contains { $0.textos.contains { $0.sencillo.contains(t) } } || datos.values.contains { [$0.texto, $0.adjunto?.archivo].contains { $0?.sencillo.contains(t) == true } } }

    /// Qué número le toca a cada elemento de una lista numerada.
    public static func numeros(_ b: [Bloque]) -> [UUID: Int] {
        var salida: [UUID: Int] = [:], cuenta: [Int: Int] = [:]
        for x in b {
            guard x.clase.sigue else { cuenta = [:]; continue }
            cuenta = cuenta.filter { $0.key <= x.nivel }
            guard x.clase == .numero else { cuenta[x.nivel] = nil; continue }
            cuenta[x.nivel, default: 0] += 1
            salida[x.id] = cuenta[x.nivel]
        }
        return salida
    }

    public static let coleccion = "notas"
    /// Llevan mucho texto: no caben bien con las preferencias de la app.
    public static let enArchivo = true
    public static func antes(_ a: Self, _ b: Self) -> Bool {
        let c = a.nombre.localizedStandardCompare(b.nombre)
        return c == .orderedSame ? a.id.uuidString < b.id.uuidString : c == .orderedAscending
    }

    public var campos: [String: Any] {
        func lista(_ x: [[String: Any]]) -> [String: Any] { ["arrayValue": ["values": x.map { ["mapValue": ["fields": $0]] }]] }
        var c: [String: Any] = ["titulo": ["stringValue": titulo], "bloques": lista(bloques.map(\.campos)), "creada": Valor.fecha(creada), "cambiada": Valor.fecha(cambiada)]
        if !vinculos.isEmpty { c["vinculos"] = lista(vinculos.map(\.campos)) }
        if let madre { c["madre"] = ["stringValue": madre.uuidString] }
        if plegada { c["plegada"] = ["booleanValue": true] }
        if plantilla { c["plantilla"] = ["booleanValue": true] }
        if let base { c["base"] = ["mapValue": ["fields": base.campos]] }
        if let valores { c["datos"] = ["mapValue": ["fields": Dictionary(uniqueKeysWithValues: valores.map { ($0.key.uuidString, ["mapValue": ["fields": $0.value.campos]]) })]] }
        return c
    }
    public init?(id: UUID, campos c: [String: Valor]) {
        guard let t = c["titulo"]?.stringValue else { return nil }
        func lista<X>(_ k: String, _ f: ([String: Valor]) -> X?) -> [X] { (c[k]?.arrayValue?.values ?? []).compactMap { $0.mapValue?.fields.flatMap(f) } }
        let a = c["creada"]?.fecha ?? .distantPast
        self.init(id: id, titulo: t, madre: c["madre"]?.uuid, bloques: lista("bloques", Bloque.init), vinculos: lista("vinculos", Vinculo.init),
                  creada: a, cambiada: c["cambiada"]?.fecha ?? a, plegada: c["plegada"]?.booleanValue ?? false, plantilla: c["plantilla"]?.booleanValue ?? false,
                  base: c["base"]?.mapValue?.fields.map(Base.init), datos: Dictionary((c["datos"]?.mapValue?.fields ?? [:]).compactMap { k, v in UUID(uuidString: k).flatMap { id in v.mapValue?.fields.map { (id, Dato($0)) } } }) { a, _ in a })
    }
}

// MARK: Escribir

extension Nota {
    private func sitio(_ id: UUID) -> Int? { bloques.firstIndex { $0.id == id } }

    /// Intro: lo que hay detrás del cursor pasa a un bloque nuevo. Devuelve en cuál se sigue escribiendo.
    public mutating func partir(_ id: UUID, en p: Int, quitando n: Int = 0) -> UUID? {
        guard let i = sitio(id) else { return nil }
        let b = bloques[i], t = b.texto as NSString
        // En una línea vacía de una lista, de una cita o de un aviso, Intro sale de ella.
        if b.texto.isEmpty, b.clase != .texto {
            if b.nivel > 0 { bloques[i].nivel -= 1 } else { bloques[i].clase = .texto; bloques[i].hecha = false }
            return id
        }
        let resto = t.substring(from: p + n)
        // Con el cursor al principio, lo nuevo es una línea vacía encima.
        if p == 0, n == 0, !resto.isEmpty {
            bloques.insert(Bloque(b.clase.sigue ? b.clase : .texto, nivel: b.clase.sigue ? b.nivel : 0), at: i)
            return id
        }
        bloques[i].texto = t.substring(to: p)
        let nuevo = Bloque(b.clase.sigue ? b.clase : .texto, resto, nivel: b.clase.sigue ? b.nivel : 0)
        bloques.insert(nuevo, at: i + 1)
        return nuevo.id
    }

    /// Retroceso al principio de una línea. Devuelve dónde queda el cursor.
    public mutating func juntar(_ id: UUID) -> (id: UUID, en: Int)? {
        guard let i = sitio(id) else { return nil }
        let b = bloques[i]
        if b.nivel > 0 { bloques[i].nivel -= 1; return (id, 0) }
        if b.clase != .texto { bloques[i].clase = .texto; bloques[i].hecha = false; return (id, 0) }
        guard i > 0 else { return nil }
        let a = bloques[i - 1]
        guard a.clase.escribe else {
            if a.clase.conCuerpo { if b.texto.isEmpty { bloques.remove(at: i) }; return (a.id, 0) }
            // Una línea vacía se va; si tiene algo, lo que se borra es la raya o el enlace de encima.
            if b.texto.isEmpty, a.clase != .separador { bloques.remove(at: i); return (a.id, 0) }
            bloques.remove(at: i - 1)
            return (id, 0)
        }
        let n = (a.texto as NSString).length
        bloques[i - 1].texto += b.texto
        bloques.remove(at: i)
        return (a.id, n)
    }

    /// Pega varias líneas donde está el cursor. Devuelve dónde se sigue.
    public mutating func pegar(_ nuevos: [Bloque], en id: UUID, _ p: Int, quitando n: Int) -> (id: UUID, en: Int)? {
        guard let i = sitio(id), let primero = nuevos.first else { return nil }
        let t = bloques[i].texto as NSString, antes = t.substring(to: p), detras = t.substring(from: p + n)
        var k = i + nuevos.count - 1
        if antes.isEmpty, bloques[i].clase == .texto {
            bloques.replaceSubrange(i...i, with: nuevos)
            bloques[i].id = id
        } else if primero.clase.escribe {
            bloques[i].texto = antes + primero.texto
            bloques.insert(contentsOf: nuevos.dropFirst(), at: i + 1)
        } else {
            bloques[i].texto = antes
            bloques.insert(contentsOf: nuevos, at: i + 1)
            k += 1
        }
        let u = bloques[k]
        guard u.clase.escribe else {
            let sigue = Bloque(.texto, detras)
            bloques.insert(sigue, at: k + 1)
            return (sigue.id, 0)
        }
        bloques[k].texto += detras
        return (u.id, (u.texto as NSString).length)
    }

    /// Lo elegido en el menú «/». Una línea vacía se convierte; si tiene algo, lo nuevo va debajo. Devuelve dónde se sigue escribiendo.
    public mutating func insertar(_ nuevo: Bloque, en id: UUID) -> UUID? {
        guard let i = sitio(id) else { return nil }
        var n = nuevo, k = i
        if bloques[i].texto.trimmingCharacters(in: .whitespaces).isEmpty { n.id = id; bloques[i] = n } else if n.clase.escribe, bloques[i].clase == .texto, n.texto.isEmpty {
            bloques[i].clase = n.clase
            return id
        } else { bloques.insert(n, at: i + 1); k = i + 1 }
        guard !n.clase.escribe else { return n.id }
        if bloques.indices.contains(k + 1), bloques[k + 1].clase.escribe { return bloques[k + 1].id }
        let sigue = Bloque()
        bloques.insert(sigue, at: k + 1)
        return sigue.id
    }

    /// Lo que llega entero, como los archivos: delante de ese bloque o, si no se dice, al final. Detrás siempre queda dónde escribir.
    public mutating func meter(_ nuevos: [Bloque], antesDe id: UUID?) {
        var k = id.flatMap(sitio) ?? bloques.count
        // Al final, la línea vacía que ya hay sigue siendo la última.
        if k == bloques.count, bloques.last?.vacio == true { k -= 1 }
        bloques.insert(contentsOf: nuevos, at: k)
        if bloques.last?.clase.escribe != true { bloques.append(Bloque()) }
    }

    public mutating func mover(_ ids: Set<UUID>, _ n: Int) {
        let s = bloques.indices.filter { ids.contains(bloques[$0].id) }
        guard let a = s.first, let b = s.last, bloques.indices.contains(n < 0 ? a - 1 : b + 1) else { return }
        let x = bloques.remove(at: n < 0 ? a - 1 : b + 1)
        bloques.insert(x, at: n < 0 ? b : a)
    }

    /// Al cerrar: sin líneas vacías al final ni espacios sobrantes en el título.
    public var limpia: Nota {
        var n = self
        n.titulo = titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        while n.bloques.last?.vacio == true { n.bloques.removeLast() }
        return n
    }
}

// MARK: Árbol

/// Las páginas de la barra lateral, con las suyas debajo.
public struct Rama: Identifiable, Hashable, Sendable {
    public var nota: UUID
    public var nombre: String
    public var nivel: Int
    public var conHijas: Bool
    public var plegada: Bool
    public var base = false
    public var id: UUID { nota }

    /// Las que se ven, en orden. Una página cuya madre ya no está, o que se contiene a sí misma, sale suelta.
    public static func visibles(_ todas: [Nota]) -> [Rama] {
        let ids = Dictionary(todas.map { ($0.id, $0) }) { a, _ in a }
        func suelta(_ n: Nota) -> Bool {
            var vista: Set<UUID> = [n.id], x = n.madre
            while let y = x, let m = ids[y] {
                if !vista.insert(y).inserted { return true }
                x = m.madre
            }
            return n.madre.map { ids[$0] == nil } ?? true
        }
        let hijas = Dictionary(grouping: todas.filter { !suelta($0) }) { $0.madre! }
        func bajar(_ n: Nota, _ nivel: Int) -> [Rama] {
            let h = (hijas[n.id] ?? []).sorted(by: Nota.antes)
            return [Rama(nota: n.id, nombre: n.nombre, nivel: nivel, conHijas: !h.isEmpty, plegada: n.plegada, base: n.base != nil)] + (n.plegada ? [] : h.flatMap { bajar($0, nivel + 1) })
        }
        return todas.filter(suelta).sorted(by: Nota.antes).flatMap { bajar($0, 0) }
    }

    /// Una página y todo lo que cuelga de ella.
    public static func descendencia(_ id: UUID, en todas: [Nota]) -> Set<UUID> {
        var s: Set<UUID> = [id]
        while true {
            let mas = todas.filter { n in !s.contains(n.id) && n.madre.map(s.contains) == true }
            if mas.isEmpty { return s }
            s.formUnion(mas.map(\.id))
        }
    }
}
