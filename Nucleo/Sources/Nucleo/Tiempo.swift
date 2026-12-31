import Foundation

/// El tiempo que hará en cada parte del día.
public struct Tiempo: Equatable, Sendable {
    public enum Cielo: Int, Sendable {
        case despejado, nubes, cubierto, niebla, lluvia, nieve, tormenta

        /// Códigos de la Organización Meteorológica Mundial, los que devuelve Open-Meteo.
        public init?(codigo: Int) {
            switch codigo {
            case 0, 1: self = .despejado
            case 2: self = .nubes
            case 3: self = .cubierto
            case 45, 48: self = .niebla
            case 51...67, 80...82: self = .lluvia
            case 71...77, 85, 86: self = .nieve
            case 95...99: self = .tormenta
            default: return nil
            }
        }

        var moja: Bool { rawValue >= Self.lluvia.rawValue }

        public var nombre: String {
            switch self {
            case .despejado: "Despejado"; case .nubes: "Nubes y claros"; case .cubierto: "Cubierto"; case .niebla: "Niebla"
            case .lluvia: "Lluvia"; case .nieve: "Nieve"; case .tormenta: "Tormenta"
            }
        }
    }

    public struct Parte: Equatable, Sendable {
        public var cielo: Cielo
        public var grados: Int
    }

    private struct Clave: Hashable { let dia: Date, parte: ParteDelDia }
    private let partes: [Clave: Parte]

    /// Lee la respuesta: una lista de horas, otra de temperaturas y otra de códigos.
    public init(_ datos: Data, calendario cal: Calendar = .current) throws {
        struct Respuesta: Decodable {
            struct Horas: Decodable { let time: [Double]; let temperature_2m: [Double?]; let weather_code: [Double?] }
            let hourly: Horas
        }
        let h = try JSONDecoder().decode(Respuesta.self, from: datos).hourly
        var juntas: [Clave: [(grados: Double, cielo: Cielo)]] = [:]
        for (i, t) in h.time.enumerated() where i < h.temperature_2m.count && i < h.weather_code.count {
            guard let g = h.temperature_2m[i], let c = h.weather_code[i].flatMap({ Cielo(codigo: Int($0)) }) else { continue }
            let d = Date(timeIntervalSince1970: t), hora = cal.component(.hour, from: d)
            // De madrugada no: la mañana empieza a las siete.
            guard hora >= 7 else { continue }
            juntas[Clave(dia: cal.startOfDay(for: d), parte: ParteDelDia(hora: hora)), default: []].append((g, c))
        }
        partes = juntas.mapValues { v in
            // Con dos horas de agua basta para querer saberlo; si no, lo que más dura.
            let mojan = v.filter { $0.cielo.moja }, mira = mojan.count >= 2 ? mojan : v
            let veces = Dictionary(grouping: mira, by: \.cielo).mapValues(\.count)
            let cielo = veces.max { ($0.value, $0.key.rawValue) < ($1.value, $1.key.rawValue) }!.key
            return Parte(cielo: cielo, grados: Int((v.map(\.grados).reduce(0, +) / Double(v.count)).rounded()))
        }
    }

    public func parte(_ p: ParteDelDia, de dia: Date, calendario cal: Calendar = .current) -> Parte? { partes[Clave(dia: cal.startOfDay(for: dia), parte: p)] }

    /// La petición solo lleva una posición redondeada a un decimal: unos diez kilómetros. Nada más.
    public static func direccion(latitud: Double, longitud: Double) -> URL {
        func corta(_ x: Double) -> String { String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), x) }
        return URL(string: "https://api.open-meteo.com/v1/forecast?latitude=\(corta(latitud))&longitude=\(corta(longitud))&hourly=temperature_2m,weather_code&timeformat=unixtime&forecast_days=16")!
    }
}
