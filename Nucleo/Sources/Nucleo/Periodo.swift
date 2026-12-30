import Foundation

/// Una temporada pintada en el año: vacaciones, exámenes, un viaje. No es un evento y no sale en Calendario.
public struct Periodo: Codable, Identifiable, Hashable, Sendable {
    public static let paleta = [0x3E7BFA, 0x8A5CF0, 0xE08A1E, 0x1E9E8A, 0xD6567A, 0xD6452B, 0x6B7684].map(Tinte.init(hex:))

    public var id: UUID
    public var nombre: String
    /// Números del `Almanaque`, ambos incluidos.
    public var desde: Int
    public var hasta: Int
    public var color: Int

    public init(id: UUID = UUID(), nombre: String = "", desde: Int, hasta: Int, color: Int) {
        self.id = id; self.nombre = nombre; self.color = color
        self.desde = min(desde, hasta); self.hasta = max(desde, hasta)
    }

    public var dias: ClosedRange<Int> { desde...max(desde, hasta) }
    public var tinte: Tinte { Self.paleta[min(max(color, 0), Self.paleta.count - 1)] }
}

extension Tinte {
    public init(hex: Int) { self.init(rojo: Double(hex >> 16 & 255) / 255, verde: Double(hex >> 8 & 255) / 255, azul: Double(hex & 255) / 255) }
}

/// Cómo se guarda un periodo en Firestore. Las fechas van escritas, para que se entiendan fuera de la app.
extension Periodo: Propio {
    private static let alm: Almanaque = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return Almanaque(c)
    }()

    static func texto(_ dia: Int) -> String {
        let c = alm.calendario.dateComponents([.year, .month, .day], from: alm.fecha(dia))
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
    static func numero(_ texto: String) -> Int? {
        let p = texto.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]), (1...31).contains(p[2]) else { return nil }
        return alm.calendario.date(from: DateComponents(year: p[0], month: p[1], day: p[2])).map(alm.numero)
    }

    public static let coleccion = "periodos"
    public static func antes(_ a: Periodo, _ b: Periodo) -> Bool { (a.desde, a.hasta, a.id.uuidString) < (b.desde, b.hasta, b.id.uuidString) }

    public var campos: [String: Any] {
        ["nombre": ["stringValue": nombre], "desde": ["stringValue": Self.texto(desde)], "hasta": ["stringValue": Self.texto(hasta)],
         "color": ["integerValue": String(color)]]
    }

    public init?(id: UUID, campos c: [String: Valor]) {
        guard let a = c["desde"]?.stringValue.flatMap(Self.numero), let b = c["hasta"]?.stringValue.flatMap(Self.numero) else { return nil }
        self.init(id: id, nombre: c["nombre"]?.stringValue ?? "", desde: a, hasta: b, color: c["color"]?.integerValue.flatMap(Int.init) ?? 0)
    }
}
