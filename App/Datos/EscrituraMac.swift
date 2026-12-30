import EventKit
import Nucleo

enum ErrorAgenda: LocalizedError {
    case noEsta, soloLectura
    var errorDescription: String? {
        switch self {
        case .noEsta: "Ese evento ya no está donde estaba. Puede que haya cambiado en otro dispositivo."
        case .soloLectura: "Ese calendario es de solo lectura."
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
        nuevo.startDate = e.inicio
        nuevo.endDate = e.fin
        nuevo.location = e.lugar
        try confirmar { try almacen.save(nuevo, span: .thisEvent, commit: true) }
        return Elemento(nuevo)
    }

    func guardar(_ e: Elemento, original: Elemento, alcance: Alcance) throws -> Elemento {
        let ev = try buscar(original)
        if e.coleccion.id != original.coleccion.id { ev.calendar = try calendario(e.coleccion.id) }
        if e.titulo != original.titulo { ev.title = e.titulo }
        if e.lugar != original.lugar { ev.location = e.lugar }
        if e.sinHora != original.sinHora { ev.isAllDay = e.sinHora }
        if e.inicio != original.inicio || e.fin != original.fin || e.sinHora != original.sinHora {
            ev.startDate = e.inicio
            ev.endDate = e.fin
        }
        try confirmar { try almacen.save(ev, span: alcance == .este ? .thisEvent : .futureEvents, commit: true) }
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
    private func confirmar(_ accion: () throws -> Void) throws {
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
        guard let ev = almacen.events(matching: p).first(where: { Elemento($0).id == e.id }) else { throw ErrorAgenda.noEsta }
        guard ev.calendar.allowsContentModifications else { throw ErrorAgenda.soloLectura }
        return ev
    }
}
