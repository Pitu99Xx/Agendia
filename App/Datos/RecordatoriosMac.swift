import CoreLocation
import EventKit
import Nucleo

/// Recordatorios y listas, a través de EventKit.
extension FuenteMac: FuenteRecordatorios {
    private var puede: Bool { Permisos.actuales.recordatorios == .fullAccess }
    private var hoy: Date { Calendar.current.startOfDay(for: .now) }

    func listas() -> [Coleccion] { colecciones().filter { $0.tipo == .lista } }

    var listaHabitual: Coleccion? { puede ? almacen.defaultCalendarForNewReminders().map { Coleccion($0, .lista) } : nil }

    func recordatorios() async -> [Elemento] {
        guard puede else { return [] }
        return await traer(almacen.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil))
            + traer(almacen.predicateForCompletedReminders(withCompletionDateStarting: hoy, ending: nil, calendars: nil))
    }

    func completados(en lista: String?, limite: Int) async -> [Elemento] {
        guard puede else { return [] }
        let c = lista.flatMap { almacen.calendar(withIdentifier: $0) }.map { [$0] }
        return await traer(almacen.predicateForCompletedReminders(withCompletionDateStarting: nil, ending: hoy, calendars: c), limite: limite)
    }

    func crearRecordatorio(_ e: Elemento) throws -> Elemento {
        let r = EKReminder(eventStore: almacen)
        try volcar(e, en: r, antes: nil)
        try confirmar { try almacen.save(r, commit: true) }
        return Elemento(r)
    }

    func guardarRecordatorio(_ e: Elemento, original: Elemento) throws -> Elemento {
        let r = try buscar(original.id)
        try volcar(e, en: r, antes: original)
        try confirmar { try almacen.save(r, commit: true) }
        return Elemento(r)
    }

    func borrarRecordatorio(_ e: Elemento) throws {
        let r = try buscar(e.id)
        try confirmar { try almacen.remove(r, commit: true) }
    }

    // MARK: Listas

    func crearLista(nombre: String, tinte: Tinte) throws -> Coleccion {
        let c = EKCalendar(for: .reminder, eventStore: almacen)
        guard let cuenta = almacen.defaultCalendarForNewReminders()?.source ?? almacen.calendars(for: .reminder).first(where: \.allowsContentModifications)?.source else { throw ErrorAgenda.listaCerrada }
        c.source = cuenta
        c.title = nombre
        c.cgColor = tinte.cg
        try confirmar { try almacen.saveCalendar(c, commit: true) }
        return Coleccion(c, .lista)
    }

    func guardarLista(_ l: Coleccion) throws {
        let c = try lista(l.id)
        guard !c.isImmutable else { throw ErrorAgenda.listaCerrada }
        if c.title != l.nombre { c.title = l.nombre }
        if Coleccion(c, .lista).tinte != l.tinte { c.cgColor = l.tinte.cg }
        try confirmar { try almacen.saveCalendar(c, commit: true) }
    }

    func borrarLista(_ l: Coleccion) throws {
        let c = try lista(l.id)
        guard !c.isImmutable else { throw ErrorAgenda.listaCerrada }
        try confirmar { try almacen.removeCalendar(c, commit: true) }
    }

    // MARK: Piezas

    private func volcar(_ e: Elemento, en r: EKReminder, antes: Elemento?) throws {
        if e.coleccion.id != antes?.coleccion.id { r.calendar = try lista(e.coleccion.id) }
        if e.titulo != antes?.titulo { r.title = e.titulo }
        if e.notas != antes?.notas { r.notes = e.notas }
        if e.prioridad != antes?.prioridad ?? .ninguna { r.priority = e.prioridad.escala }
        let otraFecha = e.inicio != antes?.inicio || e.sinHora != antes?.sinHora ?? true
        if otraFecha {
            r.dueDateComponents = e.inicio.map { componentes($0, conHora: !e.sinHora) }
            if r.startDateComponents != nil { r.startDateComponents = r.dueDateComponents }
        }
        if otraFecha || e.avisos != antes?.avisos ?? [] || e.avisoLugar != antes?.avisoLugar {
            var porLugar = (r.alarms ?? []).filter { $0.structuredLocation != nil }
            // Se cambia el primero; si otra app ha puesto más, se conservan.
            if e.avisoLugar != antes?.avisoLugar { porLugar = (e.avisoLugar.map { [EKAlarm($0)] } ?? []) + porLugar.dropFirst() }
            let porHora = e.inicio.map { i in e.avisos.map { EKAlarm(absoluteDate: i.addingTimeInterval(Double($0) * -60)) } } ?? []
            r.alarms = porLugar + porHora
        }
        if e.inicio == nil {
            if r.hasRecurrenceRules { r.recurrenceRules = nil }
        } else if e.repeticion != antes?.repeticion ?? Repeticion() || otraFecha && e.repeticion.sigueAlDia {
            r.recurrenceRules = e.repeticion.regla.map { [$0] }
        }
        if e.hecho != antes?.hecho ?? false { r.isCompleted = e.hecho }
    }

    /// Un día sin hora no lleva zona: es ese día en cualquier parte.
    private func componentes(_ d: Date, conHora: Bool) -> DateComponents {
        var c = Calendar.current.dateComponents(conHora ? [.year, .month, .day, .hour, .minute] : [.year, .month, .day], from: d)
        if conHora { c.timeZone = .current }
        return c
    }

    private func buscar(_ id: String) throws -> EKReminder {
        guard let r = almacen.calendarItem(withIdentifier: id) as? EKReminder else { throw ErrorAgenda.recordatorioPerdido }
        guard r.calendar.allowsContentModifications else { throw ErrorAgenda.listaCerrada }
        return r
    }

    private func lista(_ id: String) throws -> EKCalendar {
        guard let c = almacen.calendar(withIdentifier: id) else { throw ErrorAgenda.listaPerdida }
        guard c.allowsContentModifications else { throw ErrorAgenda.listaCerrada }
        return c
    }
}

private extension EKAlarm {
    convenience init(_ a: AvisoLugar) {
        self.init()
        let l = EKStructuredLocation(title: a.nombre)
        l.geoLocation = CLLocation(latitude: a.latitud, longitude: a.longitud)
        l.radius = a.radio
        structuredLocation = l
        proximity = a.alLlegar ? .enter : .leave
    }
}

private extension Tinte {
    var cg: CGColor { CGColor(srgbRed: rojo, green: verde, blue: azul, alpha: 1) }
}
