import Foundation

/// Un trozo de evento dentro de un día de la semana. Los minutos son los del reloj, de 0 a 1440.
public struct Pieza: Identifiable, Hashable, Sendable {
    public var elemento: Elemento
    public var dia: Int
    public var segmento: Int
    public var desde: Int
    public var hasta: Int
    public var columna = 0
    public var columnas = 1
    public var esInicio: Bool
    public var esFin: Bool
    /// No depende del día ni de la hora: así, al mover un evento, se desliza en vez de desaparecer.
    public var id: String { "\(elemento.id)#\(segmento)" }
}

/// Un evento de día completo, o de más de 24 horas, en la franja de arriba.
public struct Franja: Identifiable, Hashable, Sendable {
    public var elemento: Elemento
    public var desde: Int
    public var hasta: Int
    public var fila: Int
    public var id: String { elemento.id }
}

/// Una semana lista para pintar.
public struct Rejilla: Sendable {
    public static let paso = 15
    static let minimoVisual = 25

    public let dias: [Date]
    public let piezas: [Pieza]
    public let franjas: [Franja]
    let calendario: Calendar

    public static func comienzo(de fecha: Date, calendario: Calendar = .current) -> Date {
        calendario.dateInterval(of: .weekOfYear, for: fecha)?.start ?? calendario.startOfDay(for: fecha)
    }

    public var fin: Date { calendario.date(byAdding: .day, value: 1, to: dias[6])! }

    public init(semanaDe fecha: Date, elementos: [Elemento], calendario: Calendar = .current) {
        self.calendario = calendario
        let comienzo = Self.comienzo(de: fecha, calendario: calendario)
        let dias = (0..<7).map { calendario.date(byAdding: .day, value: $0, to: comienzo)! }
        self.dias = dias
        let limite = calendario.date(byAdding: .day, value: 7, to: comienzo)!
        var sueltas: [Pieza] = [], largas: [(Elemento, Int, Int)] = []

        for e in elementos {
            guard let inicio = e.inicio else { continue }
            let fin = max(inicio, e.fin ?? inicio)
            // Un evento que termina a medianoche no ocupa el día siguiente.
            let ultimo = max(inicio, fin.addingTimeInterval(-1))
            guard inicio < limite, ultimo >= comienzo else { continue }
            let a = dias.lastIndex { $0 <= inicio } ?? 0
            let b = dias.lastIndex { $0 <= ultimo } ?? 0
            if e.sinHora || fin.timeIntervalSince(inicio) >= 86400 { largas.append((e, a, b)); continue }
            for d in a...b {
                let manana = d == 6 ? limite : dias[d + 1]
                let esInicio = inicio >= dias[d], esFin = fin <= manana
                sueltas.append(Pieza(elemento: e, dia: d, segmento: d - a, desde: esInicio ? Self.minuto(inicio, calendario) : 0,
                                     hasta: esFin && fin < manana ? Self.minuto(fin, calendario) : 1440, esInicio: esInicio, esFin: esFin))
            }
        }
        piezas = (0..<7).flatMap { d in Self.repartir(sueltas.filter { $0.dia == d }) }
        franjas = Self.apilar(largas)
    }

    static func minuto(_ fecha: Date, _ calendario: Calendar) -> Int {
        let c = calendario.dateComponents([.hour, .minute], from: fecha)
        return c.hour! * 60 + c.minute!
    }

    /// Los que coinciden se reparten el ancho. Cada grupo de solapes usa las columnas que necesita.
    static func repartir(_ piezas: [Pieza]) -> [Pieza] {
        var salida: [Pieza] = [], grupo: [Pieza] = [], finales: [Int] = [], limite = 0
        func cerrar() {
            salida += grupo.map { var p = $0; p.columnas = finales.count; return p }
            grupo = []; finales = []
        }
        for var p in piezas.sorted(by: { ($0.desde, $1.hasta, $0.id) < ($1.desde, $0.hasta, $1.id) }) {
            let fin = max(p.hasta, p.desde + minimoVisual)
            if p.desde >= limite { cerrar() }
            if let libre = finales.firstIndex(where: { $0 <= p.desde }) {
                p.columna = libre; finales[libre] = fin
            } else {
                p.columna = finales.count; finales.append(fin)
            }
            limite = max(limite, fin)
            grupo.append(p)
        }
        cerrar()
        return salida
    }

    static func apilar(_ largas: [(Elemento, Int, Int)]) -> [Franja] {
        var finales: [Int] = []
        return largas.sorted { ($0.1, $1.2, $0.0.titulo, $0.0.id) < ($1.1, $0.2, $1.0.titulo, $1.0.id) }.map { e, a, b in
            let fila = finales.firstIndex { $0 < a } ?? finales.count
            if fila == finales.count { finales.append(b) } else { finales[fila] = b }
            return Franja(elemento: e, desde: a, hasta: b, fila: fila)
        }
    }

    // MARK: Gestos

    public static func ajustar(_ minuto: Double) -> Int { Int((minuto / Double(paso)).rounded()) * paso }

    public func fecha(dia: Int, minuto: Int) -> Date {
        let d = dias[dia]
        if minuto >= 1440 { return calendario.date(byAdding: .day, value: 1, to: d)! }
        return calendario.date(bySettingHour: minuto / 60, minute: minuto % 60, second: 0, of: d)!
    }

    /// Mueve el evento entero y conserva su duración.
    public func mover(_ p: Pieza, dias salto: Int, minutos: Double) -> Elemento {
        var e = p.elemento
        guard let inicio = e.inicio else { return e }
        let duracion = (e.fin ?? inicio).timeIntervalSince(inicio)
        // Sin cambio vertical se respeta la hora exacta, aunque no sea múltiplo de 15.
        let quieto = abs(minutos) < Double(Self.paso) / 2
        let minuto = quieto ? p.desde : min(max(Self.ajustar(Double(p.desde) + minutos), 0), 1440 - Self.paso)
        let dia = min(max(p.dia + salto, 0), 6)
        if quieto && dia == p.dia { return e }
        e.inicio = fecha(dia: dia, minuto: minuto)
        e.fin = e.inicio!.addingTimeInterval(duracion)
        return e
    }

    /// Cambia el final. Nunca queda en menos de 15 minutos.
    public func alargar(_ p: Pieza, minutos: Double) -> Elemento {
        var e = p.elemento
        let minuto = min(max(Self.ajustar(Double(p.hasta) + minutos), p.desde + Self.paso), 1440)
        e.fin = fecha(dia: p.dia, minuto: minuto)
        return e
    }

    /// Lo que se pinta al arrastrar sobre un hueco, hacia abajo o hacia arriba.
    public func hueco(dia: Int, de a: Double, a b: Double) -> (inicio: Date, fin: Date) {
        let desde = min(max(Int(min(a, b)) / Self.paso * Self.paso, 0), 1440 - Self.paso)
        let hasta = min(max(Self.ajustar(max(a, b)), desde + Self.paso), 1440)
        return (fecha(dia: dia, minuto: desde), fecha(dia: dia, minuto: hasta))
    }
}
