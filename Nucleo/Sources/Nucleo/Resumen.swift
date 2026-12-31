import Foundation

extension Dia {
    /// Lo siguiente que tiene hora, en orden.
    public func proximos(_ momento: Date, _ cuantos: Int = 5) -> [Elemento] {
        Array(conHora.filter { $0.inicio! > momento && !$0.hecho }.prefix(cuantos))
    }

    /// Lo que cabe en la barra de menús: «Reunión · 25 min» o «Pádel · en 12 min». Si no hay nada cerca, nada.
    public func rotulo(_ momento: Date) -> String? {
        if let e = ahora(momento) { return "\(e.titulo.corto()) · \(Texto.duracion(Self.minutos(momento, Self.fin(e))))" }
        guard let e = proximos(momento, 1).first, case let m = Self.minutos(momento, e.inicio!), m <= 60 else { return nil }
        return "\(e.titulo.corto()) · en \(Texto.duracion(m))"
    }

    public static func minutos(_ a: Date, _ b: Date) -> Int { max(0, Int((b.timeIntervalSince(a) / 60).rounded(.up))) }
}

extension String {
    /// Las primeras palabras que caben, sin acabar en «de» o «con». Una palabra muy larga se corta.
    public func corto(_ tope: Int = 18) -> String {
        guard count > tope else { return self }
        var palabras: [Substring] = [], largo = -1
        for p in split(separator: " ") {
            guard largo + 1 + p.count <= tope else { break }
            palabras.append(p); largo += 1 + p.count
        }
        let sueltas: Set<Substring> = ["de", "del", "la", "las", "el", "los", "y", "e", "o", "con", "en", "a", "al", "por", "para", "un", "una"]
        while palabras.count > 1, sueltas.contains(palabras.last!) { palabras.removeLast() }
        return palabras.isEmpty ? prefix(tope - 1) + "…" : palabras.joined(separator: " ")
    }
}

private struct ClaveEvento: Hashable { let titulo: String, inicio: Date?, fin: Date?, sinHora: Bool }

extension Array where Element == Elemento {
    /// El mismo evento en varias cuentas se enseña una vez. Se queda el que se puede cambiar.
    public var sinRepetidos: [Elemento] {
        let clave = { (e: Elemento) in ClaveEvento(titulo: e.titulo.sencillo.trimmingCharacters(in: .whitespaces), inicio: e.inicio, fin: e.fin, sinHora: e.sinHora) }
        var salen = Set<Int>()
        for (_, g) in Dictionary(grouping: indices.filter { self[$0].tipo == .evento && !self[$0].titulo.isEmpty }, by: { clave(self[$0]) }) where g.count > 1 {
            // Dos iguales en una misma cuenta son dos de verdad.
            guard Set(g.map { self[$0].coleccion.cuenta }).count == g.count else { continue }
            let queda = g.min { a, b in
                let x = self[a], y = self[b]
                return x.modificable != y.modificable ? x.modificable : x.coleccion.id < y.coleccion.id
            }
            salen.formUnion(g.filter { $0 != queda })
        }
        return salen.isEmpty ? self : indices.filter { !salen.contains($0) }.map { self[$0] }
    }
}

extension Elemento {
    /// Más tarde: desde su hora o, si ya ha pasado o no tiene, desde ahora.
    public func pospuesto(_ minutos: Int, ahora: Date, _ cal: Calendar = .current) -> Elemento {
        var e = self
        let base = sinHora ? ahora : max(ahora, inicio ?? ahora)
        let d = base.addingTimeInterval(Double(minutos) * 60)
        e.inicio = cal.dateInterval(of: .minute, for: d)?.start ?? d
        if sinHora || inicio == nil { e.sinHora = false; e.avisos = [0] }
        return e
    }

    /// Un evento pasa a ser un recordatorio con su día, su hora y sus notas. El lugar no tiene sitio propio: va a las notas.
    public func comoRecordatorio(en lista: Coleccion) -> Elemento {
        var e = Elemento(id: "", tipo: .recordatorio, titulo: titulo, coleccion: lista, inicio: inicio, sinHora: sinHora)
        e.avisos = sinHora ? [] : Array(avisos.prefix(1))
        let todo = [lugar, Notas.juntar(notas, enlace)].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: "\n")
        e.notas = todo.isEmpty ? nil : todo
        return e
    }

    /// Un recordatorio pasa a ser un evento. Sin hora ocupa el día entero; las subtareas van a las notas.
    public func comoEvento(en calendario: Coleccion, minutos: Int, subtareas: [String], ahora: Date, _ cal: Calendar = .current) -> Elemento {
        var e = Elemento(id: "", tipo: .evento, titulo: titulo, coleccion: calendario, sinHora: sinHora || inicio == nil)
        e.inicio = inicio ?? cal.startOfDay(for: ahora)
        e.fin = e.sinHora ? e.inicio : e.inicio!.addingTimeInterval(Double(minutos) * 60)
        if !e.sinHora { e.zona = cal.timeZone.identifier; e.avisos = avisos }
        let todo = [notas ?? "", subtareas.map { "– \($0)" }.joined(separator: "\n")].filter { !$0.isEmpty }.joined(separator: "\n")
        (e.notas, e.enlace) = Notas.separar(todo, antes: nil)
        return e
    }

    /// Una copia suelta para otro calendario.
    public func copia(en calendario: Coleccion) -> Elemento {
        var e = self
        e.id = ""; e.externo = nil; e.coleccion = calendario
        e.repetido = false; e.repeticion = Repeticion(); e.conInvitados = false; e.ajeno = false
        return e
    }
}
