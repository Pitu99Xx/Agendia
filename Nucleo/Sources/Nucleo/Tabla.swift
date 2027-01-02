import Foundation

/// Una tabla dentro de una página. La primera fila es la cabecera.
public struct Tabla: Codable, Hashable, Sendable {
    public enum Lado: String, Codable, CaseIterable, Sendable { case izquierda, centro, derecha }
    public struct Columna: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var lado: Lado
        /// Parte del ancho que se lleva, comparada con las demás.
        public var ancho: Double
        public init(id: UUID = UUID(), lado: Lado = .izquierda, ancho: Double = 1) { self.id = id; self.lado = lado; self.ancho = ancho }
    }
    public struct Fila: Codable, Hashable, Identifiable, Sendable {
        public var id: UUID
        public var celdas: [String]
        public init(id: UUID = UUID(), _ celdas: [String]) { self.id = id; self.celdas = celdas }
        public var vacia: Bool { celdas.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
    }
    public struct Sitio: Hashable, Sendable {
        public var fila: UUID, columna: UUID
        public init(_ fila: UUID, _ columna: UUID) { self.fila = fila; self.columna = columna }
    }

    public private(set) var columnas: [Columna]
    public private(set) var filas: [Fila]
    public static let columnasMaximas = 10

    public init(columnas: Int = 3, filas: Int = 3) {
        self.columnas = (0..<max(1, columnas)).map { _ in Columna() }
        self.filas = (0..<max(1, filas)).map { _ in Fila(Array(repeating: "", count: max(1, columnas))) }
    }

    /// Las filas cortas se completan: todas tienen una celda por columna.
    public init?(columnas c: [Columna], filas f: [Fila]) {
        guard !c.isEmpty, !f.isEmpty else { return nil }
        columnas = c
        filas = f.map { Fila(id: $0.id, Array(($0.celdas + Array(repeating: "", count: c.count)).prefix(c.count))) }
    }

    /// Lo copiado de una hoja de cálculo.
    public init?(_ textos: [[String]]) {
        let n = min(textos.map(\.count).max() ?? 0, Self.columnasMaximas)
        self.init(columnas: (0..<n).map { _ in Columna() }, filas: textos.map { Fila($0) })
    }

    // MARK: Mirar

    public func indice(fila id: UUID) -> Int? { filas.firstIndex { $0.id == id } }
    public func indice(columna id: UUID) -> Int? { columnas.firstIndex { $0.id == id } }
    public func sitio(_ f: Int, _ c: Int) -> Sitio? { filas.indices.contains(f) && columnas.indices.contains(c) ? Sitio(filas[f].id, columnas[c].id) : nil }
    private func indices(_ s: Sitio) -> (f: Int, c: Int)? { indice(fila: s.fila).flatMap { f in indice(columna: s.columna).map { (f, $0) } } }

    public subscript(_ s: Sitio) -> String {
        get { indices(s).map { filas[$0.f].celdas[$0.c] } ?? "" }
        set { if let i = indices(s) { filas[i.f].celdas[i.c] = newValue } }
    }

    /// La celda de al lado, siguiendo la lectura. `nil` si se acaba la tabla.
    public func siguiente(_ s: Sitio, _ n: Int) -> Sitio? {
        guard let i = indices(s) else { return nil }
        let k = i.f * columnas.count + i.c + n
        return k < 0 ? nil : sitio(k / columnas.count, k % columnas.count)
    }
    /// La de encima o la de debajo.
    public func vecina(_ s: Sitio, _ n: Int) -> Sitio? { indices(s).flatMap { sitio($0.f + n, $0.c) } }

    /// Cuánto ocupa cada columna si la tabla mide eso.
    public func anchos(_ total: Double) -> [Double] {
        let s = columnas.reduce(0) { $0 + max($1.ancho, 0.01) }
        return columnas.map { max($0.ancho, 0.01) / s * total }
    }

    public var textos: [String] { filas.flatMap(\.celdas) }
    public var vacia: Bool { filas.allSatisfy(\.vacia) }
    /// Con tabuladores, como la entiende una hoja de cálculo.
    public var suelta: String {
        filas.map { $0.celdas.map { $0.split(whereSeparator: { $0.isNewline || $0 == "\t" }).joined(separator: " ") }.joined(separator: "\t") }.joined(separator: "\n")
    }

    // MARK: Cambiar

    @discardableResult public mutating func anadirFila(en i: Int? = nil) -> UUID {
        let f = Fila(Array(repeating: "", count: columnas.count))
        filas.insert(f, at: min(max(i ?? filas.count, 0), filas.count))
        return f.id
    }
    /// La nueva mide como una media de las que hay.
    @discardableResult public mutating func anadirColumna(en i: Int? = nil) -> UUID? {
        guard columnas.count < Self.columnasMaximas else { return nil }
        let c = Columna(ancho: columnas.reduce(0) { $0 + $1.ancho } / Double(columnas.count)), k = min(max(i ?? columnas.count, 0), columnas.count)
        columnas.insert(c, at: k)
        for f in filas.indices { filas[f].celdas.insert("", at: k) }
        return c.id
    }
    public mutating func duplicar(fila id: UUID) { if let i = indice(fila: id) { filas.insert(Fila(filas[i].celdas), at: i + 1) } }
    public mutating func duplicar(columna id: UUID) {
        guard columnas.count < Self.columnasMaximas, let i = indice(columna: id) else { return }
        columnas.insert(Columna(lado: columnas[i].lado, ancho: columnas[i].ancho), at: i + 1)
        for f in filas.indices { filas[f].celdas.insert(filas[f].celdas[i], at: i + 1) }
    }
    /// Siempre queda una.
    public mutating func quitar(fila id: UUID) { if filas.count > 1 { filas.removeAll { $0.id == id } } }
    public mutating func quitar(columna id: UUID) {
        guard columnas.count > 1, let i = indice(columna: id) else { return }
        columnas.remove(at: i)
        for f in filas.indices { filas[f].celdas.remove(at: i) }
    }
    public mutating func mover(fila a: Int, a b: Int) {
        guard filas.indices.contains(a), filas.indices.contains(b) else { return }
        filas.insert(filas.remove(at: a), at: b)
    }
    public mutating func mover(columna a: Int, a b: Int) {
        guard columnas.indices.contains(a), columnas.indices.contains(b) else { return }
        columnas.insert(columnas.remove(at: a), at: b)
        for f in filas.indices { filas[f].celdas.insert(filas[f].celdas.remove(at: a), at: b) }
    }
    public mutating func alinear(_ id: UUID, _ l: Lado) { if let i = indice(columna: id) { columnas[i].lado = l } }
    public mutating func medir(_ anchos: [Double]) {
        guard anchos.count == columnas.count else { return }
        let media = anchos.reduce(0, +) / Double(anchos.count)
        guard media > 0 else { return }
        // Sin decimales de sobra: es lo que se guarda.
        for i in anchos.indices { columnas[i].ancho = (anchos[i] / media * 1000).rounded() / 1000 }
    }

    /// Lo copiado de una hoja de cálculo se reparte desde esa celda, y la tabla crece si hace falta. Devuelve la última que se ha escrito.
    public mutating func pegar(_ t: [[String]], en s: Sitio) -> Sitio? {
        guard let i = indices(s), let n = t.map(\.count).max(), n > 0 else { return nil }
        while filas.count < i.f + t.count { anadirFila() }
        while columnas.count < i.c + n, anadirColumna() != nil {}
        for (f, fila) in t.enumerated() { for (c, x) in fila.enumerated() where i.c + c < columnas.count { filas[i.f + f].celdas[i.c + c] = x } }
        return sitio(i.f + t.count - 1, min(i.c + n, columnas.count) - 1)
    }

    /// Un texto en filas y columnas, si lo es: más de una celda y separadas con tabuladores.
    public static func leer(_ t: String) -> [[String]]? {
        var l = lineas(t)
        while l.last?.isEmpty == true { l.removeLast() }
        guard l.contains(where: { $0.contains("\t") }) else { return nil }
        return l.map { $0.components(separatedBy: "\t") }
    }
    static func lineas(_ t: String) -> [String] { t.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").components(separatedBy: "\n") }

    // MARK: Guardar

    /// Firestore no admite una lista dentro de otra: cada fila va en su mapa.
    var campos: [String: Any] {
        func lista(_ x: [[String: Any]]) -> [String: Any] { ["arrayValue": ["values": x]] }
        return ["columnas": lista(columnas.map { ["mapValue": ["fields": ["id": ["stringValue": $0.id.uuidString], "lado": ["stringValue": $0.lado.rawValue], "ancho": ["integerValue": String(Int(($0.ancho * 1000).rounded()))]]]] }),
                "filas": lista(filas.map { ["mapValue": ["fields": ["id": ["stringValue": $0.id.uuidString], "celdas": lista($0.celdas.map { ["stringValue": $0] })]]] })]
    }
    init?(_ c: [String: Valor]) {
        func lista(_ v: Valor?) -> [Valor] { v?.arrayValue?.values ?? [] }
        self.init(columnas: lista(c["columnas"]).compactMap { $0.mapValue?.fields }.map { Columna(id: $0["id"]?.uuid ?? UUID(), lado: $0["lado"]?.stringValue.flatMap(Lado.init) ?? .izquierda, ancho: ($0["ancho"]?.integerValue.flatMap(Double.init) ?? 1000) / 1000) },
                  filas: lista(c["filas"]).compactMap { $0.mapValue?.fields }.map { Fila(id: $0["id"]?.uuid ?? UUID(), lista($0["celdas"]).map { $0.stringValue ?? "" }) })
    }
}

/// Una imagen o un archivo de la carpeta. En la página solo está su nombre.
public struct Adjunto: Codable, Hashable, Sendable {
    public enum Tamano: String, Codable, CaseIterable, Sendable {
        case pequena, columna, ancha
        public var nombre: String { switch self { case .pequena: "Pequeña"; case .columna: "Columna"; case .ancha: "Ancha" } }
        public var ancho: Double { switch self { case .pequena: 400; case .columna: 640; case .ancha: 860 } }
        /// Al soltar el borde, la medida más cercana.
        public static func cerca(de w: Double) -> Tamano { allCases.min { abs($0.ancho - w) < abs($1.ancho - w) }! }
    }
    /// Cómo se llama dentro de la carpeta.
    public var archivo: String
    public var bytes: Int
    /// En píxeles. Con esto se le guarda el sitio antes de leerla.
    public var ancho: Int
    public var alto: Int
    public var tamano: Tamano

    public init(archivo: String, bytes: Int = 0, ancho: Int = 0, alto: Int = 0, tamano: Tamano = .columna) {
        self.archivo = archivo; self.bytes = bytes; self.ancho = ancho; self.alto = alto; self.tamano = tamano
    }

    /// «PDF», «XLS»… de tres o cuatro letras como mucho.
    public var siglas: String {
        let e = (archivo as NSString).pathExtension.uppercased()
        if e.isEmpty { return "" }
        return ["XLSX": "XLS", "DOCX": "DOC", "PPTX": "PPT", "NUMBERS": "NUM", "PAGES": "PAG", "JPEG": "JPG"][e] ?? String(e.prefix(4))
    }

    /// Lo que mide en pantalla: nunca más ancha que el sitio ni más alta de la cuenta, y sin agrandar las que son pequeñas.
    public func medida(_ w: Double, tope: Double, altoMaximo: Double = 720) -> (ancho: Double, alto: Double) {
        guard ancho > 0, alto > 0 else { return (min(w, tope), min(w, tope) * 0.62) }
        let r = Double(alto) / Double(ancho)
        let a = max(min(w, tope, Double(ancho), altoMaximo / r), min(120, tope))
        return (a, a * r)
    }

    /// Los archivos de `quitados` que no usa ninguna de las notas que quedan, sin repetir.
    public static func sobran(_ quitados: [Bloque], quedan: [Nota]) -> [Adjunto] {
        var vistos = Set(quedan.flatMap { $0.bloques.compactMap { $0.adjunto?.archivo } })
        return quitados.compactMap(\.adjunto).filter { vistos.insert($0.archivo).inserted }
    }

    /// El nombre libre más parecido: «Acta.pdf», «Acta 2.pdf»…
    public static func libre(_ nombre: String, _ ocupado: (String) -> Bool) -> String {
        var limpio = nombre.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        while limpio.hasPrefix(".") { limpio.removeFirst() }
        if limpio.isEmpty { limpio = "Archivo" }
        guard ocupado(limpio) else { return limpio }
        let e = (limpio as NSString).pathExtension, base = (limpio as NSString).deletingPathExtension
        var n = 2
        while true {
            let x = "\(base) \(n)" + (e.isEmpty ? "" : "." + e)
            if !ocupado(x) { return x }
            n += 1
        }
    }

    var campos: [String: Any] {
        ["archivo": ["stringValue": archivo], "bytes": ["integerValue": String(bytes)], "ancho": ["integerValue": String(ancho)], "alto": ["integerValue": String(alto)], "tamano": ["stringValue": tamano.rawValue]]
    }
    init?(_ c: [String: Valor]) {
        guard let a = c["archivo"]?.stringValue, !a.isEmpty else { return nil }
        func n(_ k: String) -> Int { c[k]?.integerValue.flatMap(Int.init) ?? 0 }
        self.init(archivo: a, bytes: n("bytes"), ancho: n("ancho"), alto: n("alto"), tamano: c["tamano"]?.stringValue.flatMap(Tamano.init) ?? .columna)
    }
}

/// Lo que pasa con una fila de cosas al arrastrar una: dónde caería y cuánto se apartan las demás.
public struct Reparto: Equatable, Sendable {
    public var desde: Int
    public var hasta: Int
    public init(_ desde: Int, _ corrido: Double, _ medidas: [Double]) {
        self.desde = desde
        // Cambia de sitio al pasar la mitad del siguiente.
        var h = desde, falta = abs(corrido)
        let paso = corrido > 0 ? 1 : -1
        while medidas.indices.contains(h + paso), falta > medidas[h + paso] / 2 { falta -= medidas[h + paso]; h += paso }
        hasta = h
    }
    /// Lo que se aparta la que está en ese sitio.
    public func aparta(_ i: Int, _ medidas: [Double]) -> Double {
        guard medidas.indices.contains(desde) else { return 0 }
        if i > desde, i <= hasta { return -medidas[desde] }
        if i < desde, i >= hasta { return medidas[desde] }
        return 0
    }
    /// Lo que tiene que correrse la que se arrastra para quedar en su hueco.
    public func hueco(_ medidas: [Double]) -> Double {
        let r = hasta > desde ? Array((desde + 1)...hasta) : hasta < desde ? Array(hasta...(desde - 1)) : []
        return r.reduce(0) { $0 + (medidas.indices.contains($1) ? medidas[$1] : 0) } * (hasta > desde ? 1 : -1)
    }
}
