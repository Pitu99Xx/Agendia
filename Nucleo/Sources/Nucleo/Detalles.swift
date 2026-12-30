import Foundation

/// Las repeticiones que Agendia sabe crear. Las demás se respetan tal como están.
public struct Repeticion: Hashable, Sendable {
    public enum Ritmo: Sendable, CaseIterable { case nunca, diaria, laborables, semanal, quincenal, mensual, anual, propia }
    public var ritmo: Ritmo
    /// Último día en que puede repetirse. Sin él, no termina.
    public var hasta: Date?

    public init(_ ritmo: Ritmo = .nunca, hasta: Date? = nil) { self.ritmo = ritmo; self.hasta = hasta }

    /// Dependen del día en que empiezan: si la serie cambia de día, la regla cambia con ella.
    public var sigueAlDia: Bool { [.semanal, .quincenal, .mensual, .anual].contains(ritmo) }
}

extension Repeticion.Ritmo {
    public static let elegibles = allCases.filter { $0 != .propia }
    public var nombre: String {
        switch self {
        case .nunca: "Nunca"
        case .diaria: "Cada día"
        case .laborables: "De lunes a viernes"
        case .semanal: "Cada semana"
        case .quincenal: "Cada 2 semanas"
        case .mensual: "Cada mes"
        case .anual: "Cada año"
        case .propia: "Personalizada"
        }
    }
}

/// Un aviso son los minutos que faltan para el comienzo. En negativo, los que han pasado.
public enum Antelacion {
    public static func opciones(todoElDia: Bool) -> [Int] {
        todoElDia ? [-540, 900, 2340, 9540] : [0, 5, 10, 15, 30, 60, 120, 1440, 2880]
    }

    public static func texto(_ minutos: Int, todoElDia: Bool) -> String {
        if todoElDia {
            switch minutos {
            case -540: return "Ese día a las 9:00"
            case 900: return "El día antes a las 9:00"
            case 2340: return "2 días antes a las 9:00"
            case 9540: return "Una semana antes a las 9:00"
            default: break
            }
        }
        guard minutos != 0 else { return "A la hora" }
        let n = abs(minutos)
        let cuanto = n % 1440 == 0 ? (n == 1440 ? "1 día" : "\(n / 1440) días") : Texto.duracion(n)
        return cuanto + (minutos > 0 ? " antes" : " después")
    }
}

public enum Zonas {
    public static let frecuentes: [(id: String, nombre: String)] = [
        ("Europe/Madrid", "Madrid"), ("Atlantic/Canary", "Canarias"), ("Europe/Lisbon", "Lisboa"), ("Europe/London", "Londres"),
        ("Europe/Paris", "París"), ("Europe/Berlin", "Berlín"), ("Europe/Rome", "Roma"), ("Europe/Athens", "Atenas"),
        ("America/New_York", "Nueva York"), ("America/Chicago", "Chicago"), ("America/Denver", "Denver"), ("America/Los_Angeles", "Los Ángeles"),
        ("America/Mexico_City", "Ciudad de México"), ("America/Bogota", "Bogotá"), ("America/Lima", "Lima"), ("America/Santiago", "Santiago de Chile"),
        ("America/Argentina/Buenos_Aires", "Buenos Aires"), ("America/Sao_Paulo", "São Paulo"), ("Asia/Dubai", "Dubái"), ("Asia/Kolkata", "Nueva Delhi"),
        ("Asia/Shanghai", "Pekín"), ("Asia/Tokyo", "Tokio"), ("Australia/Sydney", "Sídney"),
    ]

    public static func nombre(_ id: String) -> String {
        frecuentes.first { $0.id == id }?.nombre ?? id.split(separator: "/").last.map { $0.replacingOccurrences(of: "_", with: " ") } ?? id
    }

    /// Las 10:00 de una zona pasan a ser las 10:00 de la otra.
    public static func cambiar(_ fecha: Date, de a: TimeZone, a b: TimeZone) -> Date {
        var origen = Calendar(identifier: .gregorian), destino = origen
        origen.timeZone = a
        destino.timeZone = b
        return destino.date(from: origen.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fecha)) ?? fecha
    }
}
