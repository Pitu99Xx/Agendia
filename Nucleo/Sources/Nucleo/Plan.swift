import Foundation

/// Un día que se está planificando. Todo va a lápiz: nada se escribe hasta que se acepta.
/// Es un valor: para deshacer un paso basta con guardar el de antes.
public struct Plan: Hashable, Sendable {
    /// Minutos del reloj, de 0 a 1440.
    public struct Rato: Hashable, Sendable {
        public var desde: Int
        public var hasta: Int
        public var minutos: Int { hasta - desde }
        public init(_ desde: Int, _ hasta: Int) { self.desde = desde; self.hasta = hasta }
    }

    public struct Bloque: Hashable, Sendable, Identifiable {
        public let id: UUID
        public var titulo: String
        public var clave: String { "bloque-\(id.uuidString)" }
    }

    /// Algo con su hora, dentro de la rejilla.
    public struct Puesto: Identifiable, Hashable, Sendable {
        public var id: String { elemento.id }
        public var elemento: Elemento
        public var rato: Rato
        public var lapiz: Bool
        /// Solo en los bloques.
        public var tareas: [Elemento] = []
        public var columna = 0
        public var columnas = 1

        public init(elemento: Elemento, rato: Rato, lapiz: Bool, tareas: [Elemento] = []) { self.elemento = elemento; self.rato = rato; self.lapiz = lapiz; self.tareas = tareas }
    }

    public static let paso = 15, duraciones = [15, 30, 45, 60, 90, 120]
    /// Fuera de estas horas no se propone nada, aunque se puede arrastrar hasta allí.
    static let laborable = Rato(8 * 60, 22 * 60)

    public private(set) var dia: Dia
    /// El calendario en el que irán los bloques nuevos.
    public var coleccion: Coleccion
    /// Lo que está a lápiz: recordatorios, bloques nuevos y bloques que ya estaban y han crecido.
    public private(set) var ratos: [String: Rato] = [:]
    public private(set) var nuevos: [Bloque] = []
    /// A qué bloque ha ido cada recordatorio.
    public private(set) var dentro: [String: UUID] = [:]
    /// Lo que dura cada recordatorio.
    private var minutos: [String: Int]

    public init(dia: Dia, coleccion: Coleccion, minutos: [String: Int] = [:]) { self.dia = dia; self.coleccion = coleccion; self.minutos = minutos }

    // MARK: Lo que hay

    /// El día ha cambiado por fuera: lo que ya no está, o ya está hecho, sale del plan.
    public mutating func actualizar(_ nuevo: Dia) {
        dia = nuevo
        // Un bloque recién aceptado ya es un evento del día.
        nuevos.removeAll { b in nuevo.conHora.contains { $0.bloque == b.id } }
        let vivos = Set((nuevo.sinHora + nuevo.conHora).filter { !$0.hecho }.map(\.id)), mios = Set(nuevos.map(\.clave))
        ratos = ratos.filter { vivos.contains($0.key) || mios.contains($0.key) }
        let bloques = Set(nuevos.map(\.id) + nuevo.conHora.compactMap(\.bloque))
        dentro = dentro.filter { vivos.contains($0.key) && bloques.contains($0.value) }
    }

    /// Lo que aún no tiene sitio.
    public var sueltos: [Elemento] { dia.sinHora.filter { ratos[$0.id] == nil && dentro[$0.id] == nil } }

    /// Cuántas cosas van a lápiz.
    public var lapices: Int {
        ratos.count + dentro.values.count { b in !nuevos.contains { $0.id == b } && !dia.conHora.contains { $0.bloque == b && ratos[$0.id] != nil } }
    }

    public func duracion(_ e: Elemento) -> Int { max(Self.paso, minutos[e.id] ?? 30) }

    public func tareas(de bloque: UUID) -> [Elemento] { (dia.tareas[bloque] ?? []) + dia.sinHora.filter { dentro[$0.id] == bloque } }

    /// Todo lo que ocupa el día, repartido en columnas donde coincide.
    public var puestos: [Puesto] {
        var lista: [Puesto] = dia.conHora.map { e in
            Puesto(elemento: ratos[e.id].map { con($0, e) } ?? e, rato: ratos[e.id] ?? rato(e), lapiz: ratos[e.id] != nil, tareas: e.bloque.map(tareas) ?? [])
        }
        lista += dia.sinHora.compactMap { e in ratos[e.id].map { Puesto(elemento: con($0, e), rato: $0, lapiz: true) } }
        lista += nuevos.compactMap { b in ratos[b.clave].map { Puesto(elemento: elemento(b, $0), rato: $0, lapiz: true, tareas: tareas(de: b.id)) } }
        let piezas = Rejilla.repartir(lista.map { Pieza(elemento: $0.elemento, dia: 0, segmento: 0, desde: $0.rato.desde, hasta: $0.rato.hasta, esInicio: true, esFin: true) })
        let sitio = Dictionary(piezas.map { ($0.elemento.id, ($0.columna, $0.columnas)) }) { a, _ in a }
        return lista.map { var p = $0; (p.columna, p.columnas) = sitio[p.id] ?? (0, 1); return p }.sorted { ($0.rato.desde, $0.id) < ($1.rato.desde, $1.id) }
    }

    /// Las horas que se ven: de 8 a 22, o más si hay algo antes o después.
    public func horas(ahora: Date) -> ClosedRange<Int> {
        let r = puestos.map(\.rato)
        var a = min(8, (r.map(\.desde).min() ?? 480) / 60), b = max(22, ((r.map(\.hasta).max() ?? 0) + 59) / 60)
        if let m = minuto(ahora) { a = min(a, m / 60); if m >= 21 * 60 { b = 24 } }
        return a...b
    }

    public func huecos(ahora: Date) -> [Rato] {
        var p = 9 * 60, salida: [Rato] = []
        if let m = minuto(ahora) { p = max(Self.laborable.desde, (m + Self.paso - 1) / Self.paso * Self.paso) }
        for r in puestos.map(\.rato) {
            if min(r.desde, Self.laborable.hasta) - p >= Self.paso { salida.append(Rato(p, min(r.desde, Self.laborable.hasta))) }
            p = max(p, r.hasta)
        }
        if Self.laborable.hasta - p >= Self.paso { salida.append(Rato(p, Self.laborable.hasta)) }
        return salida
    }

    public func libre(ahora: Date) -> String {
        let n = huecos(ahora: ahora).reduce(0) { $0 + $1.minutos }
        return n == 0 ? "Sin huecos libres" : Texto.libre(n)
    }

    // MARK: Cambiar el plan

    /// Pasa a la duración siguiente.
    public mutating func alargar(_ e: Elemento) { minutos[e.id] = Self.duraciones.first { $0 > duracion(e) } ?? Self.duraciones[0] }

    /// En el primer hueco en el que quepa. Si no hay, no hace nada.
    public mutating func colocar(_ e: Elemento, ahora: Date) -> Bool {
        let n = duracion(e)
        guard let h = huecos(ahora: ahora).first(where: { $0.minutos >= n }) else { return false }
        ratos[e.id] = Rato(h.desde, h.desde + n)
        return true
    }

    public func largo(_ id: String) -> Int { ratos[id]?.minutos ?? minutos[id] ?? 30 }

    public mutating func poner(_ id: String, en desde: Int) {
        let n = largo(id), a = min(max(desde, 0), 1440 - n)
        ratos[id] = Rato(a, a + n); dentro[id] = nil
    }

    public mutating func estirar(_ id: String, hasta: Int) {
        guard let r = ratos[id] else { return }
        ratos[id] = Rato(r.desde, min(max(hasta, r.desde + Self.paso), 1440))
        if dia.sinHora.contains(where: { $0.id == id }) { minutos[id] = ratos[id]!.minutos }
    }

    /// Dónde se puede soltar encima: en un bloque o en un recordatorio a lápiz.
    public func admite(_ id: String, sobre p: Puesto) -> Bool {
        p.id != id && !esBloque(id) && (p.elemento.tipo == .bloque && p.elemento.modificable || p.lapiz && p.elemento.tipo == .recordatorio)
    }

    /// Los dos quedan en un bloque, que crece hasta que quepan o hasta lo siguiente que haya.
    @discardableResult public mutating func juntar(_ id: String, con p: Puesto) -> String {
        guard admite(id, sobre: p) else { return p.id }
        var clave = p.id, bloque = p.elemento.bloque
        if bloque == nil {
            let b = Bloque(id: UUID(), titulo: "Bloque")
            nuevos.append(b)
            ratos[p.id] = nil
            minutos[p.id] = p.rato.minutos
            ratos[b.clave] = p.rato
            dentro[p.id] = b.id
            clave = b.clave; bloque = b.id
        }
        if let r = ratos[id] { minutos[id] = r.minutos }
        ratos[id] = nil
        dentro[id] = bloque
        let suma = tareas(de: bloque!).filter { !$0.hecho }.reduce(0) { $0 + duracion($1) }
        let tope = puestos.filter { $0.id != clave && $0.rato.desde >= p.rato.hasta }.map(\.rato.desde).min() ?? 1440
        let hasta = max(p.rato.hasta, min(p.rato.desde + suma, tope))
        if ratos[clave] != nil || hasta != p.rato.hasta { ratos[clave] = Rato(p.rato.desde, hasta) }
        return clave
    }

    /// Vuelve a la lista. Un bloque nuevo se deshace, y uno que ya estaba queda como estaba.
    public mutating func quitar(_ id: String) {
        ratos[id] = nil; dentro[id] = nil
        let b = nuevos.first { $0.clave == id }?.id ?? dia.conHora.first { $0.id == id }?.bloque
        if let b { dentro = dentro.filter { $0.value != b } }
        nuevos.removeAll { $0.clave == id }
    }

    /// Una hora, o lo que quepa, en el primer hueco.
    public mutating func nuevoBloque(ahora: Date) -> String? {
        let h = huecos(ahora: ahora)
        guard let r = h.first(where: { $0.minutos >= 60 }) ?? h.first else { return nil }
        let b = Bloque(id: UUID(), titulo: "Nuevo bloque")
        nuevos.append(b)
        ratos[b.clave] = Rato(r.desde, min(r.hasta, r.desde + 60))
        return b.clave
    }

    public mutating func renombrar(_ id: String, _ titulo: String) {
        let t = titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty, let i = nuevos.firstIndex(where: { $0.clave == id }) { nuevos[i].titulo = t }
    }

    // MARK: Aceptar

    public struct Cambios: Sendable {
        /// Cómo queda cada recordatorio, lo que dura y el bloque en el que se hará.
        public var recordatorios: [(antes: Elemento, despues: Elemento, minutos: Int, bloque: UUID?)] = []
        public var nuevos: [Elemento] = []
        public var bloques: [(antes: Elemento, despues: Elemento)] = []
    }

    public var cambios: Cambios {
        var c = Cambios()
        for e in dia.sinHora {
            if let r = ratos[e.id] {
                var n = con(r, e)
                n.fin = nil
                if n.avisos.isEmpty { n.avisos = [0] }
                c.recordatorios.append((e, n, r.minutos, nil))
            } else if let b = dentro[e.id] {
                var n = e
                n.inicio = dia.fecha; n.sinHora = true; n.avisos = []
                c.recordatorios.append((e, n, duracion(e), b))
            }
        }
        c.nuevos = nuevos.compactMap { b in ratos[b.clave].map { elemento(b, $0) } }
        c.bloques = dia.conHora.compactMap { e in e.tipo == .bloque ? ratos[e.id].map { (e, con($0, e)) } : nil }
        return c
    }

    // MARK: Piezas

    private func esBloque(_ id: String) -> Bool { nuevos.contains { $0.clave == id } || dia.conHora.contains { $0.id == id && $0.tipo == .bloque } }

    private func elemento(_ b: Bloque, _ r: Rato) -> Elemento {
        var e = Elemento(id: b.clave, tipo: .bloque, titulo: b.titulo, coleccion: coleccion, inicio: fecha(r.desde), fin: fecha(r.hasta), enlace: MarcaBloque.url(b.id))
        e.zona = dia.calendario.timeZone.identifier
        return e
    }

    private func con(_ r: Rato, _ e: Elemento) -> Elemento {
        var e = e
        e.inicio = fecha(r.desde); e.fin = fecha(r.hasta); e.sinHora = false
        return e
    }

    private func rato(_ e: Elemento) -> Rato {
        let a = e.inicio!, fin = e.fin ?? a.addingTimeInterval(Double(minutos[e.id] ?? 30) * 60), manana = dia.calendario.date(byAdding: .day, value: 1, to: dia.fecha)!
        let desde = a < dia.fecha ? 0 : Rejilla.minuto(a, dia.calendario)
        return Rato(desde, max(desde, fin >= manana ? 1440 : Rejilla.minuto(fin, dia.calendario)))
    }

    public func fecha(_ m: Int) -> Date {
        m >= 1440 ? dia.calendario.date(byAdding: .day, value: 1, to: dia.fecha)! : dia.calendario.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: dia.fecha) ?? dia.fecha
    }

    /// El minuto de ahora, si el día es hoy.
    public func minuto(_ ahora: Date) -> Int? { dia.calendario.isDate(ahora, inSameDayAs: dia.fecha) ? Rejilla.minuto(ahora, dia.calendario) : nil }
}
