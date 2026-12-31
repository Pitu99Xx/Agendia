import Foundation

public enum ParteDelDia: Int, CaseIterable, Sendable {
    case manana, tarde, noche

    /// Mañana hasta las 14:00, tarde hasta las 20:00 y noche después.
    public init(hora: Int) { self = hora < 14 ? .manana : hora < 20 ? .tarde : .noche }

    public var nombre: String {
        switch self { case .manana: "Mañana"; case .tarde: "Tarde"; case .noche: "Noche" }
    }
}

/// Lo que se pinta en la línea del día, en orden.
public enum Tramo: Identifiable, Hashable, Sendable {
    case parte(ParteDelDia)
    case hueco(desde: Date, minutos: Int)
    case elemento(Elemento)

    public var id: String {
        switch self {
        case .parte(let p): "parte-\(p.rawValue)"
        case .hueco(let d, _): "hueco-\(Int(d.timeIntervalSince1970))"
        case .elemento(let e): "elemento-\(e.id)"
        }
    }
}

/// Un día ya organizado: a la izquierda lo que no tiene hora, a la derecha la línea de tiempo.
public struct Dia: Hashable, Sendable {
    public let fecha: Date
    public let conHora: [Elemento]
    /// Recordatorios de hoy sin hora y los que quedaron de días anteriores.
    public let sinHora: [Elemento]
    /// Eventos de día completo.
    public let todoElDia: [Elemento]
    /// Las tareas sin hora que se harán en cada bloque del día.
    public let tareas: [UUID: [Elemento]]
    let bloques: [String: UUID]
    let calendario: Calendar

    /// Un recordatorio sin hora de fin ocupa esto al calcular los huecos.
    public static let duracionSupuesta: TimeInterval = 30 * 60
    static let huecoMinimo = 45

    /// `bloques` dice en qué bloque va cada recordatorio. Si ese bloque ya no está en el día, vuelve con los que no tienen hora.
    public init(fecha: Date, elementos: [Elemento], bloques: [String: UUID] = [:], calendario: Calendar = .current) {
        let comienzo = calendario.startOfDay(for: fecha)
        self.fecha = comienzo
        self.calendario = calendario
        self.bloques = bloques
        let final = calendario.date(byAdding: .day, value: 1, to: comienzo)!
        // Lo atrasado, y lo de otro día que se ha completado hoy: su hora no es de este día.
        let esDeOtroDia = { (e: Elemento) in e.tipo == .recordatorio && (e.inicio.map { $0 < comienzo || $0 >= final } ?? false) }
        conHora = elementos.filter { !$0.sinHora && $0.inicio != nil && !esDeOtroDia($0) }
            .sorted { ($0.inicio!, $1.fin ?? $1.inicio!, $0.id) < ($1.inicio!, $0.fin ?? $0.inicio!, $1.id) }
        let sueltos = elementos.filter { $0.tipo == .recordatorio && ($0.sinHora || $0.inicio == nil || esDeOtroDia($0)) }
            .sorted { ($0.inicio ?? comienzo, $0.titulo) < ($1.inicio ?? comienzo, $1.titulo) }
        let hay = Set(conHora.compactMap(\.bloque))
        let suyo = { (e: Elemento) in e.sinHora ? bloques[e.id].flatMap { hay.contains($0) ? $0 : nil } : nil }
        sinHora = sueltos.filter { suyo($0) == nil }
        tareas = Dictionary(grouping: sueltos.filter { suyo($0) != nil }) { suyo($0)! }
        todoElDia = elementos.filter { $0.tipo != .recordatorio && $0.sinHora }.sorted { $0.titulo < $1.titulo }
    }

    /// El mismo día con un elemento cambiado, sin volver a pedirlo todo.
    public func cambiando(_ e: Elemento) -> Dia {
        Dia(fecha: fecha, elementos: (conHora + sinHora + todoElDia + tareas.values.flatMap(\.self)).map { $0.id == e.id ? e : $0 }, bloques: bloques, calendario: calendario)
    }

    static func fin(_ e: Elemento) -> Date {
        let inicio = e.inicio ?? .distantPast
        return max(inicio, e.fin ?? inicio.addingTimeInterval(duracionSupuesta))
    }

    /// El evento en curso. Si hay varios, el que empezó más tarde.
    public func ahora(_ momento: Date) -> Elemento? {
        conHora.last { $0.tipo != .recordatorio && $0.inicio! <= momento && momento < Self.fin($0) }
    }

    /// Partes del día, elementos y huecos libres. Los huecos ya pasados no se muestran.
    public func tramos(ahora: Date) -> [Tramo] {
        let esHoy = calendario.isDate(ahora, inSameDayAs: fecha)
        let esPasado = fecha < calendario.startOfDay(for: ahora)
        var ocupado: Date? = esHoy ? ahora : nil
        var parte: ParteDelDia?
        var salida: [Tramo] = []
        for e in conHora {
            let inicio = e.inicio!
            if !esPasado, let ocupado, case let m = Int(inicio.timeIntervalSince(ocupado) / 60), m >= Self.huecoMinimo {
                salida.append(.hueco(desde: ocupado, minutos: m))
            }
            // Lo que empezó ayer y sigue hoy cuenta como mañana.
            let p = ParteDelDia(hora: inicio < fecha ? 0 : calendario.component(.hour, from: inicio))
            if p != parte { salida.append(.parte(p)); parte = p }
            salida.append(.elemento(e))
            ocupado = max(ocupado ?? .distantPast, Self.fin(e))
        }
        return salida
    }

    private func cuenta(_ ahora: Date) -> (eventos: Int, recordatorios: Int) {
        (conHora.count { $0.tipo != .recordatorio && Self.fin($0) > ahora }, (conHora + sinHora + tareas.values.flatMap(\.self)).count { $0.tipo == .recordatorio && !$0.hecho })
    }
    /// Eventos que no han terminado y recordatorios sin hacer.
    public func pendientes(ahora: Date) -> Int { let c = cuenta(ahora); return c.eventos + c.recordatorios }

    /// «Te quedan 3 eventos y 2 recordatorios.»
    public func resumen(ahora: Date) -> String {
        let (eventos, pendientes) = cuenta(ahora)
        let partes = [Texto.cuenta(eventos, "evento", "eventos"), Texto.cuenta(pendientes, "recordatorio", "recordatorios")].compactMap { $0 }
        guard !partes.isEmpty else { return "Nada pendiente." }
        return (eventos + pendientes == 1 ? "Te queda " : "Te quedan ") + partes.joined(separator: " y ") + "."
    }
}

public enum Texto {
    /// 90 → «1 h 30 min»
    public static func duracion(_ minutos: Int) -> String {
        let h = minutos / 60, m = minutos % 60
        return h == 0 ? "\(m) min" : m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }
    public static func libre(_ minutos: Int) -> String {
        duracion(minutos) + (minutos == 60 ? " libre" : " libres")
    }
    /// «9», «930», «9:30» o «9.30».
    public static func hora(_ texto: String) -> (Int, Int)? {
        let partes = texto.split { !$0.isASCII || !$0.isNumber }.map(String.init)
        let h: Int?, m: Int?
        switch partes.count {
        case 1 where partes[0].count > 2: h = Int(partes[0].dropLast(2)); m = Int(partes[0].suffix(2))
        case 1: h = Int(partes[0]); m = 0
        case 2: h = Int(partes[0]); m = Int(partes[1])
        default: return nil
        }
        guard let h, let m, (0..<24).contains(h), (0..<60).contains(m) else { return nil }
        return (h, m)
    }
    static func cuenta(_ n: Int, _ uno: String, _ varios: String) -> String? {
        n == 0 ? nil : "\(n) \(n == 1 ? uno : varios)"
    }
}
