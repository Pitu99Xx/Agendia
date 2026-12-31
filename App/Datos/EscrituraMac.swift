import EventKit
import Nucleo

enum ErrorAgenda: LocalizedError {
    case noEsta, soloLectura, recordatorioPerdido, listaPerdida, listaCerrada, sinCuenta, sinCalendario, sinLista
    var errorDescription: String? {
        switch self {
        case .noEsta: "Ese evento ya no está donde estaba. Puede que haya cambiado en otro dispositivo."
        case .soloLectura: "Ese calendario es de solo lectura."
        case .recordatorioPerdido: "Ese recordatorio ya no está. Puede que se haya borrado en otro dispositivo."
        case .listaPerdida: "Esa lista ya no está. Puede que se haya borrado en otro dispositivo."
        case .listaCerrada: "Esa lista no se puede cambiar."
        case .sinCalendario: "No hay ningún calendario en el que se pueda escribir."
        case .sinLista: "Primero crea una lista, con el «+» de la barra lateral."
        case .sinCuenta: "No hay ninguna cuenta en la que se pueda crear un calendario."
        }
    }
}

extension FuenteMac {
    func eventos(desde: Date, hasta: Date) -> [Elemento] {
        guard Permisos.actuales.calendario == .fullAccess else { return [] }
        return almacen.events(matching: almacen.predicateForEvents(withStart: desde, end: hasta, calendars: nil))
            .filter { $0.status != .canceled }.map(Elemento.init)
    }

    var calendarioHabitual: Coleccion? {
        guard Permisos.actuales.calendario == .fullAccess else { return nil }
        return almacen.defaultCalendarForNewEvents.map { Coleccion($0, .calendario) }
    }

    func crear(_ e: Elemento) throws -> Elemento {
        let nuevo = EKEvent(eventStore: almacen)
        nuevo.calendar = try calendario(e.coleccion.id)
        nuevo.title = e.titulo
        nuevo.isAllDay = e.sinHora
        if !e.sinHora { nuevo.timeZone = e.zona.flatMap(TimeZone.init(identifier:)) }
        nuevo.startDate = e.inicio
        nuevo.endDate = e.fin
        nuevo.structuredLocation = e.sitio.map(Sitios.para)
        nuevo.notes = e.notas
        nuevo.url = e.enlace
        nuevo.recurrenceRules = e.repeticion.regla.map { [$0] }
        for m in e.avisos { nuevo.addAlarm(EKAlarm(relativeOffset: Double(m) * -60)) }
        try confirmar { try almacen.save(nuevo, span: e.repeticion.ritmo == .nunca ? .thisEvent : .futureEvents, commit: true) }
        return Elemento(nuevo)
    }

    func guardar(_ e: Elemento, original: Elemento, alcance: Alcance) throws -> Elemento {
        let ev = try buscar(original)
        if e.coleccion.id != original.coleccion.id { ev.calendar = try calendario(e.coleccion.id) }
        if e.titulo != original.titulo { ev.title = e.titulo }
        if e.sitio != original.sitio {
            // El que tenía se recuerda entero, por si se deshace.
            Sitios.recordar(ev.structuredLocation)
            ev.structuredLocation = e.sitio.map(Sitios.para)
        }
        if e.notas != original.notas { ev.notes = e.notas }
        if e.enlace != original.enlace { ev.url = e.enlace }
        if e.sinHora != original.sinHora { ev.isAllDay = e.sinHora }
        if e.zona != original.zona, !e.sinHora { ev.timeZone = e.zona.flatMap(TimeZone.init(identifier:)) }
        if e.inicio != original.inicio || e.fin != original.fin || e.sinHora != original.sinHora {
            ev.startDate = e.inicio
            ev.endDate = e.fin
        }
        if e.avisos != original.avisos {
            // Los avisos por lugar o a una hora fija no son nuestros: se dejan como están.
            let ajenos = (ev.alarms ?? []).filter { $0.minutos == nil }
            ev.alarms = ajenos + e.avisos.map { EKAlarm(relativeOffset: Double($0) * -60) }
        }
        let otraRegla = e.repeticion != original.repeticion
        let otroDia = !Calendar.current.isDate(e.inicio ?? .now, inSameDayAs: original.inicio ?? .now)
        if otraRegla || (alcance == .siguientes && otroDia && e.repeticion.sigueAlDia) {
            ev.recurrenceRules = e.repeticion.regla.map { [$0] }
        }
        try confirmar { try almacen.save(ev, span: alcance == .este && !otraRegla ? .thisEvent : .futureEvents, commit: true) }
        return Elemento(ev)
    }

    func borrar(_ e: Elemento, alcance: Alcance) throws -> (@MainActor () throws -> Void)? {
        let ev = try buscar(e)
        // Recuperar es crear una copia: no sirve para series ni para eventos con invitados.
        let copia = e.repetido || e.conInvitados ? nil : copiar(ev)
        try confirmar { try almacen.remove(ev, span: alcance == .este ? .thisEvent : .futureEvents, commit: true) }
        guard let copia else { return nil }
        return { [self] in try confirmar { try almacen.save(copia, span: .thisEvent, commit: true) } }
    }

    func colorear(_ c: Coleccion, _ tinte: Tinte) throws {
        guard let cal = almacen.calendar(withIdentifier: c.id) else { throw ErrorAgenda.noEsta }
        cal.cgColor = CGColor(srgbRed: tinte.rojo, green: tinte.verde, blue: tinte.azul, alpha: 1)
        try confirmar { try almacen.saveCalendar(cal, commit: true) }
    }

    private var origenPropio: EKSource? {
        almacen.sources.first { $0.sourceType == .calDAV && $0.title.localizedCaseInsensitiveContains("icloud") } ?? almacen.sources.first { $0.sourceType == .local }
    }
    var cuentaPropia: String? { Permisos.actuales.calendario == .fullAccess ? origenPropio?.title : nil }

    func crearCalendario(nombre: String, tinte: Tinte) throws -> Coleccion {
        guard let origen = origenPropio else { throw ErrorAgenda.sinCuenta }
        let c = EKCalendar(for: .event, eventStore: almacen)
        c.source = origen
        c.title = nombre
        c.cgColor = CGColor(srgbRed: tinte.rojo, green: tinte.verde, blue: tinte.azul, alpha: 1)
        try confirmar { try almacen.saveCalendar(c, commit: true) }
        return Coleccion(c, .calendario)
    }

    private func copiar(_ ev: EKEvent) -> EKEvent {
        let c = EKEvent(eventStore: almacen)
        c.calendar = ev.calendar
        c.title = ev.title
        c.timeZone = ev.timeZone
        c.isAllDay = ev.isAllDay
        c.startDate = ev.startDate
        c.endDate = ev.endDate
        if let lugar = ev.structuredLocation { c.structuredLocation = lugar.copy() as? EKStructuredLocation } else { c.location = ev.location }
        c.notes = ev.notes
        c.url = ev.url
        c.availability = ev.availability
        c.alarms = ev.alarms?.compactMap { $0.copy() as? EKAlarm }
        return c
    }

    /// Si algo falla, el almacén no debe quedarse con cambios a medias en memoria.
    func confirmar(_ accion: () throws -> Void) throws {
        do { try accion() } catch { almacen.reset(); throw error }
    }

    private func calendario(_ id: String) throws -> EKCalendar {
        guard let c = almacen.calendar(withIdentifier: id) else { throw ErrorAgenda.noEsta }
        guard c.allowsContentModifications else { throw ErrorAgenda.soloLectura }
        return c
    }

    /// Pedirlo por identificador daría siempre el primero de una serie: se busca por su fecha.
    private func buscar(_ e: Elemento) throws -> EKEvent {
        guard let inicio = e.inicio else { throw ErrorAgenda.noEsta }
        let p = almacen.predicateForEvents(withStart: inicio.addingTimeInterval(-86400), end: max(inicio, e.fin ?? inicio).addingTimeInterval(86400), calendars: nil)
        let cercanos = almacen.events(matching: p)
        // Al empezar o dejar de repetirse cambia nuestro identificador, pero no el del Mac.
        let base = e.id.split(separator: "|").first.map(String.init)
        guard let ev = cercanos.first(where: { Elemento($0).id == e.id })
                ?? cercanos.first(where: { $0.calendarItemIdentifier == base && $0.startDate == inicio }) else { throw ErrorAgenda.noEsta }
        guard ev.calendar.allowsContentModifications else { throw ErrorAgenda.soloLectura }
        return ev
    }
}

extension EKAlarm {
    /// Minutos de antelación, o nada si el aviso es a una hora fija o al llegar a un lugar.
    nonisolated var minutos: Int? { absoluteDate == nil && structuredLocation == nil ? Int((-relativeOffset / 60).rounded()) : nil }
}

extension Repeticion {
    /// Nada si no se repite o si es una regla que no sabemos escribir.
    var regla: EKRecurrenceRule? {
        let fin = hasta.map { EKRecurrenceEnd(end: Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: $0) ?? $0) }
        switch ritmo {
        case .nunca, .propia: return nil
        case .diaria: return EKRecurrenceRule(recurrenceWith: .daily, interval: 1, end: fin)
        case .laborables:
            let dias = [EKWeekday.monday, .tuesday, .wednesday, .thursday, .friday].map { EKRecurrenceDayOfWeek($0) }
            return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, daysOfTheWeek: dias, daysOfTheMonth: nil, monthsOfTheYear: nil,
                                    weeksOfTheYear: nil, daysOfTheYear: nil, setPositions: nil, end: fin)
        case .semanal: return EKRecurrenceRule(recurrenceWith: .weekly, interval: 1, end: fin)
        case .quincenal: return EKRecurrenceRule(recurrenceWith: .weekly, interval: 2, end: fin)
        case .mensual: return EKRecurrenceRule(recurrenceWith: .monthly, interval: 1, end: fin)
        case .anual: return EKRecurrenceRule(recurrenceWith: .yearly, interval: 1, end: fin)
        }
    }

    /// Ante la duda, «personalizada»: así nunca se cambia una regla que no se ha entendido.
    nonisolated init(_ reglas: [EKRecurrenceRule]?) {
        guard let reglas, let r = reglas.first else { self.init(); return }
        self.init(.propia)
        guard reglas.count == 1, (r.recurrenceEnd?.occurrenceCount ?? 0) == 0, (r.setPositions ?? []).isEmpty,
              (r.weeksOfTheYear ?? []).isEmpty, (r.daysOfTheYear ?? []).isEmpty else { return }
        let dias = r.daysOfTheWeek ?? [], delMes = r.daysOfTheMonth ?? [], meses = r.monthsOfTheYear ?? []
        let laborables: Set<EKWeekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        switch (r.frequency, r.interval) {
        case (.daily, 1) where dias.isEmpty && delMes.isEmpty && meses.isEmpty: ritmo = .diaria
        case (.weekly, 1) where dias.count == 5 && Set(dias.map(\.dayOfTheWeek)) == laborables: ritmo = .laborables
        case (.weekly, 1) where dias.count <= 1 && meses.isEmpty: ritmo = .semanal
        case (.weekly, 2) where dias.count <= 1 && meses.isEmpty: ritmo = .quincenal
        case (.monthly, 1) where dias.isEmpty && delMes.count <= 1 && meses.isEmpty: ritmo = .mensual
        case (.yearly, 1) where dias.isEmpty && delMes.count <= 1 && meses.count <= 1: ritmo = .anual
        default: return
        }
        hasta = r.recurrenceEnd?.endDate
    }
}

// MARK: Lo vinculado a una nota

extension FuenteMac {
    func encontrar(_ v: Vinculo) -> Elemento? {
        let deFuera = { [almacen] in v.externo.map { almacen.calendarItems(withExternalIdentifier: $0) } ?? [] }
        if v.tipo == .recordatorio {
            return (almacen.calendarItem(withIdentifier: v.local) as? EKReminder ?? deFuera().lazy.compactMap { $0 as? EKReminder }.first).map(Elemento.init)
        }
        guard Permisos.actuales.calendario == .fullAccess else { return nil }
        let ev = almacen.calendarItem(withIdentifier: v.local) as? EKEvent ?? deFuera().lazy.compactMap { $0 as? EKEvent }.first
        if let ev, v.serie || !v.repetido { return Elemento(ev) }
        guard let d = v.inicio else { return ev.map(Elemento.init) }
        let base = ev?.calendarItemIdentifier ?? v.local
        func cerca(_ dias: Double) -> [Elemento] { eventos(desde: d.addingTimeInterval(-dias * 86400), hasta: d.addingTimeInterval(dias * 86400)) }
        let dia = cerca(1)
        // Un día suelto de una serie que se ha movido conserva la fecha que le tocaba.
        return dia.first { $0.base == base && Calendar.current.isDate($0.inicio ?? .distantPast, inSameDayAs: d) }
            ?? (ev == nil ? nil : cerca(45).first { $0.id == "\(base)|\(d.timeIntervalSince1970)" })
            ?? v.parecido(en: dia)
    }

    func externo(de e: Elemento) -> String? { e.externo ?? almacen.calendarItem(withIdentifier: e.base)?.calendarItemExternalIdentifier }
}
