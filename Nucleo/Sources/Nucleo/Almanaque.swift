import Foundation

/// Los días, contados seguidos: así una semana puede empezar en cualquiera y las cuentas no saben de meses.
/// El 0 es el lunes 1 de enero de 2001.
public struct Almanaque: Sendable {
    public let calendario: Calendar
    private let origen: Date
    private let hechos = Hechos()

    public init(_ calendario: Calendar = .current) {
        self.calendario = calendario
        origen = calendario.date(from: DateComponents(year: 2001, month: 1, day: 1))!
    }

    public func numero(_ fecha: Date) -> Int { calendario.dateComponents([.day], from: origen, to: calendario.startOfDay(for: fecha)).day! }
    public func fecha(_ dia: Int) -> Date { calendario.startOfDay(for: calendario.date(byAdding: .day, value: dia, to: origen)!) }

    /// 0 es lunes.
    public static func diaDeSemana(_ dia: Int) -> Int { ((dia % 7) + 7) % 7 }

    public func comienzoSemana(_ dia: Int) -> Int { dia - Self.diaDeSemana(dia - (calendario.firstWeekday + 5) % 7) }

    public func mes(de dia: Int) -> Mes { hechos.mes(dia) { calcular($0) } }

    private func calcular(_ dia: Int) -> Mes {
        let c = calendario.dateComponents([.year, .month], from: fecha(dia))
        let primero = numero(calendario.date(from: c)!)
        let ultimo = primero + calendario.range(of: .day, in: .month, for: fecha(dia))!.count - 1
        let inicio = comienzoSemana(primero)
        return Mes(ano: c.year!, mes: c.month!, primero: primero, ultimo: ultimo, inicio: inicio, filas: (ultimo - inicio) / 7 + 1)
    }

    /// El mismo día de otro mes; si no existe, el último que haya.
    public func sumar(meses n: Int, a dia: Int) -> Int { numero(calendario.date(byAdding: .month, value: n, to: fecha(dia))!) }
}

/// Los meses ya calculados: al pintar se preguntan muchas veces por fotograma.
private final class Hechos: @unchecked Sendable {
    private let cerrojo = NSLock()
    private var meses: [Int: Mes] = [:]

    func mes(_ dia: Int, _ calcular: (Int) -> Mes) -> Mes {
        cerrojo.lock()
        defer { cerrojo.unlock() }
        if let m = meses[dia] { return m }
        let m = calcular(dia)
        for d in m.dias { meses[d] = m }
        return m
    }
}

/// Un mes y las semanas enteras que lo cubren.
public struct Mes: Hashable, Sendable {
    public let ano, mes, primero, ultimo, inicio, filas: Int
    public var dias: ClosedRange<Int> { primero...ultimo }
    /// Con los días de los meses vecinos que completan la primera y la última semana.
    public var cuadro: ClosedRange<Int> { inicio...(inicio + filas * 7 - 1) }
}
