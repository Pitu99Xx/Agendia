import Foundation

/// «Revisar informes mañana a las 17 @Trabajo !!»: qué es, cuándo y dónde se guarda.
/// Lo que se entiende se quita del título y se anota en `marcas` para poder señalarlo mientras se escribe.
public struct Frase: Equatable, Sendable {
    public var titulo = ""
    /// Trozos entendidos, en unidades UTF-16 y en orden.
    public var marcas: [Range<Int>] = []
    public var dia: Date?
    /// Minutos desde las 0:00.
    public var empieza: Int?
    public var termina: Int?
    public var coleccion: Coleccion?
    public var prioridad = Prioridad.ninguna
    public var etiquetas: [String] = []
    public var ritmo = Repeticion.Ritmo.nunca
    /// Dónde se ha dicho el día, la hora y lo que dura, para poder cambiarlos sin volver a escribirlos.
    private var sitioDia: NSRange?
    private var sitioHora: NSRange?
    private var sitioDura: NSRange?
    /// Un día que sale de «cada lunes» no se puede cambiar suelto.
    public var diaFijo: Bool { dia != nil && sitioDia == nil }

    public init(_ texto: String, colecciones: [Coleccion] = [], ahora: Date = .now, calendario cal: Calendar = .current) {
        let entero = texto as NSString, hoy = cal.startOfDay(for: ahora)
        var hechas: [NSRange] = []

        /// Lo primero que encaja sin pisar lo ya entendido. Si `vale` dice que no, se queda en el título.
        @discardableResult func busca(_ patron: Patron, _ vale: ([String?]) -> Bool) -> NSRange? {
            for m in patron.regla.matches(in: texto, range: NSRange(location: 0, length: entero.length)) where !hechas.contains(where: { NSIntersectionRange($0, m.range).length > 0 }) {
                let g = (0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? nil : entero.substring(with: m.range(at: $0)) }
                guard vale(g) else { continue }
                hechas.append(m.range)
                return m.range
            }
            return nil
        }
        func hora(_ h: String?, _ m: String?, _ parte: String?) -> Int? {
            guard let h, var n = Int(h), let m = Int(m ?? "0"), n < 24, m < 60 else { return nil }
            switch parte?.lowercased() {
            case "tarde", "noche": if n < 12 { n += 12 }
            case "mañana", "madrugada": if n == 12 { n = 0 }
            // «A las 5» es por la tarde; «a las 05:00», no.
            default: if (1..<8).contains(n), !h.hasPrefix("0") { n += 12 }
            }
            return n * 60 + m
        }
        func dentro(_ n: Int, _ que: Calendar.Component) -> Date? { cal.date(byAdding: que, value: n, to: hoy) }
        /// El próximo que se llame así; si es hoy, el de la semana que viene.
        func semana(_ nombre: String) -> Date? {
            guard let i = ["dom", "lun", "mar", "mie", "jue", "vie", "sab"].firstIndex(of: String(nombre.sencillo.prefix(3))) else { return nil }
            let n = (i + 1 - cal.component(.weekday, from: hoy) + 7) % 7
            return dentro(n == 0 ? 7 : n, .day)
        }
        /// Sin año, el que viene: «el 4 de enero» dicho en diciembre es el siguiente.
        func fecha(_ d: Int, _ mes: Int?, _ ano: Int?) -> Date? {
            if let mes, let ano { return fechaExacta(d, mes, ano) }
            let c = cal.dateComponents([.year, .month], from: hoy)
            if let mes { return [c.year!, c.year! + 1].lazy.compactMap { fechaExacta(d, mes, $0) }.first { $0 >= hoy } }
            return (0..<3).lazy.compactMap { i -> Date? in
                let m = c.month! + i
                return fechaExacta(d, (m - 1) % 12 + 1, c.year! + (m - 1) / 12)
            }.first { $0 >= hoy }
        }
        func fechaExacta(_ d: Int, _ m: Int, _ a: Int) -> Date? {
            let c = DateComponents(year: a < 100 ? 2000 + a : a, month: m, day: d)
            guard let f = cal.date(from: c), cal.component(.day, from: f) == d, cal.component(.month, from: f) == m else { return nil }
            return f
        }

        busca(.lugar) { g in
            let t = g[1]!.sencillo
            coleccion = colecciones.first { $0.nombreVisible.sencillo == t } ?? colecciones.first { $0.nombreVisible.sencillo.hasPrefix(t) }
            return coleccion != nil
        }
        while true {
            let antes = hechas.count
            busca(.etiqueta) { g in
                let t = g[1]!
                if !etiquetas.contains(where: { $0.sencillo == t.sencillo }) { etiquetas.append(t) }
                return true
            }
            if hechas.count == antes { break }
        }
        busca(.prioridad) { g in prioridad = Prioridad(rawValue: g[1]!.count) ?? .ninguna; return true }

        busca(.repite) { g in
            let t = g[0]!.sencillo
            if t.contains("laborable") || t.contains("lunes a viernes") { ritmo = .laborables; return true }
            if t.contains("dia") { ritmo = .diaria } else if t.contains("semana") { ritmo = .semanal } else if t.contains("mes") { ritmo = .mensual } else if t.contains("ano") { ritmo = .anual } else {
                guard let d = g[1].flatMap(semana) else { return false }
                // «Cada lunes», dicho en lunes, empieza hoy.
                ritmo = .semanal; dia = cal.date(byAdding: .day, value: -7, to: d).map { $0 >= hoy ? $0 : d }
            }
            return true
        }

        sitioHora = busca(.tramo) { g in
            guard let a = hora(g[1], g[2], g[5]), let b = hora(g[3], g[4], g[5]) else { return false }
            // «De 11 a 1»: el final cae después aunque su número sea menor.
            empieza = a; termina = b > a ? b : b + 720 > a && b + 720 < 1440 ? b + 720 : min(a + 60, 1439)
            return true
        }
        if empieza == nil { sitioHora = busca(.aLas) { g in empieza = hora(g[1], g[2], g[3]); return empieza != nil } }
        if empieza == nil { sitioHora = busca(.reloj) { g in empieza = Texto.hora(g[0]!).map { $0.0 * 60 + $0.1 }; return empieza != nil } }
        if empieza == nil {
            sitioHora = busca(.parte) { g in
                switch g[1]?.sencillo { case "manana": empieza = 540; case "tarde": empieza = 960; case "noche": empieza = 1260; default: empieza = 720 }
                return true
            }
        }
        if let a = empieza, termina == nil {
            sitioDura = busca(.dura) { g in
                let n: Int
                if let m = g[1].flatMap(Int.init) { n = g[2]!.lowercased().hasPrefix("h") ? m * 60 + (g[3] == nil ? 0 : 30) : m } else { n = g[4]!.sencillo.hasPrefix("media") ? 30 : g[5] == nil ? 60 : 90 }
                termina = min(a + max(n, 5), 1439)
                return true
            }
        }

        if dia == nil {
            sitioDia = busca(.escrita) { g in
                let meses = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
                dia = fecha(Int(g[1]!)!, meses.firstIndex(of: String(g[2]!.sencillo.prefix(3))).map { $0 + 1 }, g[3].flatMap(Int.init))
                return dia != nil
            }
        }
        if dia == nil { sitioDia = busca(.barras) { g in dia = fecha(Int(g[1]!)!, Int(g[2]!)!, g[3].flatMap(Int.init)); return dia != nil } }
        if dia == nil {
            sitioDia = busca(.dentroDe) { g in
                let n = Int(g[1]!) ?? 1, q = g[2]!.sencillo
                dia = q.hasPrefix("d") ? dentro(n, .day) : q.hasPrefix("s") ? dentro(n * 7, .day) : dentro(n, .month)
                return dia != nil
            }
        }
        if dia == nil {
            sitioDia = busca(.suelto) { g in
                let t = g[1]!.sencillo
                dia = t == "hoy" || t == "esta noche" ? hoy : t == "manana" ? dentro(1, .day) : t.hasPrefix("pasado") ? dentro(2, .day) : semana(t)
                if t == "esta noche", empieza == nil { empieza = 1260 }
                return dia != nil
            }
        }
        if dia == nil { sitioDia = busca(.numero) { g in dia = fecha(Int(g[1]!)!, nil, nil); return dia != nil } }

        hechas.sort { $0.location < $1.location }
        marcas = hechas.map { $0.location..<($0.location + $0.length) }
        var resto = "", p = 0
        for m in hechas { resto += entero.substring(with: NSRange(location: p, length: m.location - p)); p = m.location + m.length }
        resto += entero.substring(from: p)
        titulo = resto.split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ,;"))
        titulo = titulo.prefix(1).uppercased() + titulo.dropFirst()
    }

    /// Cuándo empieza, si se ha dicho la hora.
    public func inicio(_ cal: Calendar = .current, siNoHayDia: Date) -> Date? {
        empieza.flatMap { cal.date(bySettingHour: $0 / 60, minute: $0 % 60, second: 0, of: dia ?? siNoHayDia) }
    }

    // MARK: Cambiar lo dicho

    /// El mismo texto con otra hora, o sin ella. La hora se cambia donde estaba; si no se había dicho, va al final.
    public func texto(_ t: String, hora a: Int?, hasta b: Int? = nil) -> String {
        func reloj(_ m: Int) -> String { String(format: m < 480 ? "%02d:%02d" : "%d:%02d", m / 60, m % 60) }
        let nueva = a.map { a in b.map { "de \(reloj(a)) a \(reloj($0))" } ?? "a las \(reloj(a))" }
        var cambios: [(NSRange, String)] = []
        if let sitioDura { cambios.append((sitioDura, "")) }
        // «Esta noche» dice las dos cosas: sin hora, se queda en «hoy».
        if a == nil, sitioHora == nil, empieza != nil, let sitioDia { cambios.append((sitioDia, "hoy")) }
        return Self.cambiar(t, cambios, sitioHora, nueva)
    }

    /// El mismo texto con otro día, o sin él.
    public func texto(_ t: String, dia d: Date?, ahora: Date = .now, calendario cal: Calendar = .current) -> String {
        var nuevo: String?
        if let d {
            let n = Cuando.dias(de: ahora, a: d, cal), c = cal.dateComponents([.year, .month, .day], from: d)
            let meses = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
            nuevo = n == 0 ? "hoy" : n == 1 ? "mañana" : "el \(c.day!) de \(meses[c.month! - 1])" + (c.year == cal.component(.year, from: ahora) && n > 0 ? "" : " de \(c.year!)")
        }
        let sale = Self.cambiar(t, [], sitioDia, nuevo)
        guard sitioHora == nil, sitioDia != nil, let empieza else { return sale }
        // La hora estaba en «esta noche», que ya no está.
        return Frase(sale, ahora: ahora, calendario: cal).texto(sale, hora: empieza, hasta: termina)
    }

    private static func cambiar(_ t: String, _ otros: [(NSRange, String)], _ sitio: NSRange?, _ nuevo: String?) -> String {
        var c = otros, s = t
        if let sitio { c.append((sitio, nuevo ?? "")) }
        for (r, n) in c.sorted(by: { $0.0.location > $1.0.location }) {
            var r = r
            let x = s as NSString
            // Al quitar una palabra se va también uno de sus espacios.
            if n.isEmpty, NSMaxRange(r) < x.length, r.location == 0 || x.character(at: r.location - 1) == 32, x.character(at: NSMaxRange(r)) == 32 { r.length += 1 }
            s = x.replacingCharacters(in: r, with: n)
        }
        s = s.trimmingCharacters(in: .whitespaces)
        if sitio == nil, let nuevo { s += (s.isEmpty ? "" : " ") + nuevo }
        return s
    }
}

extension String {
    /// Sin tildes ni mayúsculas, para comparar.
    public var sencillo: String { folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "es")).lowercased() }
}

private struct Patron: @unchecked Sendable {
    let regla: NSRegularExpression
    init(_ p: String) { regla = try! NSRegularExpression(pattern: p, options: [.caseInsensitive]) }

    private static let semana = "lunes|martes|mi[ée]rcoles|jueves|viernes|s[áa]bados?|domingos?"
    private static let antes = #"(?<![\p{L}\d])"#, despues = #"(?![\p{L}\d])"#

    static let lugar = Patron(#"(?<!\S)@([\p{L}\d]{2,})"#)
    static let etiqueta = Patron(#"(?<!\S)#([\p{L}\d_-]+)"#)
    static let prioridad = Patron(#"(?<!\S)(!{1,3})(?!\S)"#)
    static let repite = Patron(antes + #"(?:(?:cada|todos los|todas las)\s+(?:d[íi]as?(?:\s+laborables?)?|semanas?|mes(?:es)?|a[ñn]os?|("# + semana + #"))|de lunes a viernes)"# + despues)
    static let tramo = Patron(antes + #"(?:de|desde las)\s+(\d{1,2})(?:[.:](\d\d))?\s+a\s+(?:las\s+)?(\d{1,2})(?:[.:](\d\d))?(?![\d:])(?:\s*h"# + despues + #")?(?:\s+de la (mañana|tarde|noche|madrugada))?"#)
    static let aLas = Patron(antes + #"a las?\s+(\d{1,2})(?:[.:](\d\d))?(?![\d:])(?:\s*h"# + despues + #")?(?:\s+(?:de|por) la (mañana|tarde|noche|madrugada))?"#)
    static let reloj = Patron(#"(?<!\S)\d{1,2}:\d\d(?!\S)"#)
    static let parte = Patron(antes + #"(?:por la (mañana|tarde|noche)|al mediod[íi]a)"# + despues)
    static let dura = Patron(antes + #"(?:durante\s+)?(?:(\d{1,3})\s*(min(?:utos?)?|h(?:oras?)?)(\s+y media)?|((?:una|media) hora)(\s+y media)?)"# + despues)
    static let escrita = Patron(antes + #"(?:el\s+)?(\d{1,2})\s+de\s+(ene(?:ro)?|feb(?:rero)?|mar(?:zo)?|abr(?:il)?|may(?:o)?|jun(?:io)?|jul(?:io)?|ago(?:sto)?|sep(?:tiembre)?|oct(?:ubre)?|nov(?:iembre)?|dic(?:iembre)?)(?:\s+(?:de\s+|del\s+)?(\d{4}))?"# + despues)
    static let barras = Patron(#"(?<!\S)(?:el\s+)?(\d{1,2})/(\d{1,2})(?:/(\d{4}|\d\d))?(?!\S)"#)
    static let dentroDe = Patron(antes + #"(?:en|dentro de)\s+(\d{1,3}|una?)\s+(d[íi]as?|semanas?|mes(?:es)?)"# + despues)
    static let suelto = Patron(antes + #"(?:el\s+|este\s+)?(pasado ma[ñn]ana|ma[ñn]ana|hoy|esta noche|"# + semana + ")" + despues)
    static let numero = Patron(antes + #"el\s+(?:d[íi]a\s+)?(\d{1,2})(?![\p{L}\d:./]|\s+de\s)"#)
}
