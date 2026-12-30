import Foundation

/// Un trozo de evento dentro de un día. Los minutos son los del reloj, de 0 a 1440.
public struct Pieza: Identifiable, Hashable, Sendable {
    public var elemento: Elemento
    /// Número del día en el `Almanaque`.
    public var dia: Int
    /// 0 en el día en que empieza, 1 en el siguiente…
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

/// El trozo de una franja que cae en una semana del mes.
public struct Barra: Identifiable, Hashable, Sendable {
    public var elemento: Elemento
    public var desde: Int
    public var hasta: Int
    public var hueco: Int
    public var semana: Int
    public var id: String { "\(elemento.id)@\(semana)" }
}

/// Días seguidos listos para pintar: por horas y, a la vez, como casillas del mes.
public struct Rejilla: Sendable {
    public static let paso = 15
    static let minimoVisual = 25

    public let dias: ClosedRange<Int>
    public let piezas: [Pieza]
    public let franjas: [Franja]
    public let barras: [Barra]
    /// En qué línea de su casilla del mes va cada evento con hora.
    public let huecos: [Pieza.ID: Int]
    private let ocupados: [Int: [(hueco: Int, dias: ClosedRange<Int>)]]
    public let almanaque: Almanaque

    public init(dias: ClosedRange<Int>, elementos: [Elemento], almanaque: Almanaque = Almanaque()) {
        self.dias = dias
        self.almanaque = almanaque
        let cal = almanaque.calendario
        let comienzo = almanaque.fecha(dias.lowerBound), limite = almanaque.fecha(dias.upperBound + 1)
        var sueltas: [Pieza] = [], largas: [(Elemento, Int, Int)] = []

        for e in elementos {
            guard let inicio = e.inicio else { continue }
            let fin = max(inicio, e.fin ?? inicio)
            // Un evento que termina a medianoche no ocupa el día siguiente.
            let ultimo = max(inicio, fin.addingTimeInterval(-1))
            guard inicio < limite, ultimo >= comienzo else { continue }
            let a = almanaque.numero(inicio), b = almanaque.numero(ultimo)
            if e.sinHora || fin.timeIntervalSince(inicio) >= 86400 { largas.append((e, a, b)); continue }
            for d in max(a, dias.lowerBound)...min(b, dias.upperBound) {
                let manana = almanaque.fecha(d + 1), esFin = fin <= manana
                sueltas.append(Pieza(elemento: e, dia: d, segmento: d - a, desde: d == a ? Self.minuto(inicio, cal) : 0,
                                     hasta: esFin && fin < manana ? Self.minuto(fin, cal) : 1440, esInicio: d == a, esFin: esFin))
            }
        }
        piezas = Dictionary(grouping: sueltas, by: \.dia).sorted { $0.key < $1.key }.flatMap { Self.repartir($0.value) }
        franjas = Self.apilar(largas)

        var barras: [Barra] = [], huecos: [Pieza.ID: Int] = [:], ocupados: [Int: [(hueco: Int, dias: ClosedRange<Int>)]] = [:]
        for semana in stride(from: almanaque.comienzoSemana(dias.lowerBound), through: dias.upperBound, by: 7) {
            let tramo = largas.filter { $0.1 <= semana + 6 && $0.2 >= semana }.map { ($0.0, max($0.1, semana), min($0.2, semana + 6)) }
            for f in Self.apilar(tramo) {
                barras.append(Barra(elemento: f.elemento, desde: f.desde, hasta: f.hasta, hueco: f.fila, semana: semana))
                for d in f.desde...f.hasta { ocupados[d, default: []].append((f.fila, f.desde...f.hasta)) }
            }
        }
        for p in piezas.sorted(by: { ($0.desde, $1.hasta, $0.id) < ($1.desde, $0.hasta, $1.id) }) where p.segmento == 0 {
            let usados = Set(ocupados[p.dia, default: []].map(\.hueco))
            let libre = (0...).first { !usados.contains($0) }!
            huecos[p.id] = libre
            ocupados[p.dia, default: []].append((libre, p.dia...p.dia))
        }
        self.barras = barras; self.huecos = huecos; self.ocupados = ocupados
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

    // MARK: Casillas del mes

    /// Con sitio para `maximo` líneas, la última se cede a «N más» cuando no caben todas.
    public func cabe(_ hueco: Int, en dias: ClosedRange<Int>, maximo: Int) -> Bool {
        dias.allSatisfy { d in hueco < maximo - 1 || (hueco < maximo && (ocupados[d] ?? []).allSatisfy { $0.hueco < maximo }) }
    }

    public func escondidos(_ dia: Int, maximo: Int) -> Int {
        (ocupados[dia] ?? []).count { !cabe($0.hueco, en: $0.dias, maximo: maximo) }
    }

    // MARK: Gestos

    public static func ajustar(_ minuto: Double) -> Int { Int((minuto / Double(paso)).rounded()) * paso }

    public func fecha(dia: Int, minuto: Int) -> Date {
        if minuto >= 1440 { return almanaque.fecha(dia + 1) }
        return almanaque.calendario.date(bySettingHour: minuto / 60, minute: minuto % 60, second: 0, of: almanaque.fecha(dia))!
    }

    /// Mueve el evento entero y conserva su duración.
    public func mover(_ p: Pieza, dias salto: Int, minutos: Double) -> Elemento {
        var e = p.elemento
        guard let inicio = e.inicio else { return e }
        let duracion = (e.fin ?? inicio).timeIntervalSince(inicio)
        // Sin cambio vertical se respeta la hora exacta, aunque no sea múltiplo de 15.
        let quieto = abs(minutos) < Double(Self.paso) / 2
        let minuto = quieto ? p.desde : min(max(Self.ajustar(Double(p.desde) + minutos), 0), 1440 - Self.paso)
        let dia = min(max(p.dia + salto, dias.lowerBound), dias.upperBound)
        if quieto && dia == p.dia { return e }
        e.inicio = fecha(dia: dia, minuto: minuto)
        e.fin = e.inicio!.addingTimeInterval(duracion)
        return e
    }

    /// Los de día completo solo cambian de día.
    public func mover(_ e: Elemento, dias salto: Int) -> Elemento {
        var e = e
        e.inicio = e.inicio.flatMap { almanaque.calendario.date(byAdding: .day, value: salto, to: $0) }
        e.fin = e.fin.flatMap { almanaque.calendario.date(byAdding: .day, value: salto, to: $0) }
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
