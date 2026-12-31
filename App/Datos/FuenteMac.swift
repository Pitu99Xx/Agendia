import AppKit
import EventKit
import Nucleo

struct Permisos: Equatable {
    var calendario: EKAuthorizationStatus
    var recordatorios: EKAuthorizationStatus

    static var actuales: Permisos {
        Permisos(calendario: EKEventStore.authorizationStatus(for: .event),
                 recordatorios: EKEventStore.authorizationStatus(for: .reminder))
    }
    var completos: Bool { calendario == .fullAccess && recordatorios == .fullAccess }
    var sinPreguntar: Bool { calendario == .notDetermined || recordatorios == .notDetermined }
}

/// Todas las cuentas del Mac, a través de EventKit. Escribir eventos está en `EscrituraMac.swift`; lo de los recordatorios, en `RecordatoriosMac.swift`.
@MainActor
final class FuenteMac: FuenteAgenda {
    static let haCambiado = Notification.Name.EKEventStoreChanged
    let almacen = EKEventStore()

    func pedirPermisos() async {
        _ = try? await almacen.requestFullAccessToEvents()
        _ = try? await almacen.requestFullAccessToReminders()
    }

    func colecciones() -> [Coleccion] {
        var c: [Coleccion] = []
        if Permisos.actuales.calendario == .fullAccess { c += almacen.calendars(for: .event).map { Coleccion($0, .calendario) } }
        if Permisos.actuales.recordatorios == .fullAccess { c += almacen.calendars(for: .reminder).map { Coleccion($0, .lista) } }
        return c.sorted { ($0.cuenta, $0.nombre) < ($1.cuenta, $1.nombre) }
    }

    func elementos(del dia: Date) async -> [Elemento] {
        let inicio = Calendar.current.startOfDay(for: dia)
        let fin = Calendar.current.date(byAdding: .day, value: 1, to: inicio)!
        var salida: [Elemento] = []
        if Permisos.actuales.calendario == .fullAccess {
            let p = almacen.predicateForEvents(withStart: inicio, end: fin, calendars: nil)
            salida += almacen.events(matching: p).filter { $0.status != .canceled }.map(Elemento.init)
        }
        if Permisos.actuales.recordatorios == .fullAccess {
            // Los atrasados solo se arrastran al día de hoy.
            let esHoy = Calendar.current.isDateInToday(dia)
            let pendientes = almacen.predicateForIncompleteReminders(withDueDateStarting: esHoy ? nil : inicio, ending: fin, calendars: nil)
            let hechos = almacen.predicateForCompletedReminders(withCompletionDateStarting: inicio, ending: fin, calendars: nil)
            salida += await traer(pendientes) + traer(hechos)
        }
        return salida
    }

    /// EventKit responde en otro hilo: se convierte allí mismo y solo cruzan valores propios.
    /// Con límite, solo lo último que se completó.
    nonisolated func traer(_ predicado: NSPredicate, limite: Int? = nil) async -> [Elemento] {
        let almacen = await self.almacen
        return await withCheckedContinuation { c in
            almacen.fetchReminders(matching: predicado) { r in
                var r = r ?? []
                if let limite { r = Array(r.sorted { $0.completionDate ?? .distantPast > $1.completionDate ?? .distantPast }.prefix(limite)) }
                c.resume(returning: r.map(Elemento.init))
            }
        }
    }
}

extension Coleccion {
    nonisolated init(_ c: EKCalendar, _ tipo: Tipo) {
        let color = c.color.usingColorSpace(.sRGB)
        self.init(id: c.calendarIdentifier, nombre: c.title, cuenta: c.source?.title ?? "", tipo: tipo,
                  tinte: Tinte(rojo: Double(color?.redComponent ?? 0.5), verde: Double(color?.greenComponent ?? 0.5), azul: Double(color?.blueComponent ?? 0.5)),
                  editable: c.allowsContentModifications)
    }
}

extension Elemento {
    nonisolated init(_ e: EKEvent) {
        // Los eventos repetidos comparten identificador: la fecha los distingue.
        let deSerie = e.hasRecurrenceRules || e.isDetached
        self.init(id: deSerie ? "\(e.calendarItemIdentifier)|\(e.occurrenceDate?.timeIntervalSince1970 ?? 0)" : e.calendarItemIdentifier,
                  tipo: MarcaBloque.id(en: e.url) == nil ? .evento : .bloque,
                  titulo: e.title ?? "Sin título", coleccion: Coleccion(e.calendar, .calendario),
                  inicio: e.startDate, fin: e.endDate, sinHora: e.isAllDay,
                  lugar: e.location.flatMap { $0.isEmpty ? nil : $0 }, enlace: e.url)
        if let g = e.structuredLocation?.geoLocation?.coordinate { punto = Punto(latitud: g.latitude, longitud: g.longitude) }
        repetido = deSerie
        notas = e.hasNotes ? e.notes.flatMap { $0.isEmpty ? nil : $0 } : nil
        conInvitados = e.hasAttendees
        repeticion = Repeticion(e.recurrenceRules)
        avisos = (e.alarms ?? []).compactMap(\.minutos)
        zona = e.isAllDay ? nil : e.timeZone?.identifier
        ajeno = e.hasAttendees && e.organizer.map { !$0.isCurrentUser } ?? false
    }

    nonisolated init(_ r: EKReminder) {
        let c = r.dueDateComponents
        self.init(id: r.calendarItemIdentifier, tipo: .recordatorio, titulo: r.title ?? "Sin título",
                  coleccion: Coleccion(r.calendar, .lista),
                  inicio: c.flatMap { ($0.calendar ?? .current).date(from: $0) },
                  sinHora: c?.hour == nil, hecho: r.isCompleted, enlace: r.url)
        repeticion = Repeticion(r.recurrenceRules)
        repetido = r.hasRecurrenceRules
        prioridad = Prioridad(escala: r.priority)
        notas = r.notes.flatMap { $0.isEmpty ? nil : $0 }
        completado = r.completionDate
        externo = r.calendarItemExternalIdentifier
        avisoLugar = (r.alarms ?? []).lazy.compactMap { a in
            guard let l = a.structuredLocation, let g = l.geoLocation, a.proximity != .none else { return nil }
            return AvisoLugar(nombre: l.title ?? "un sitio", latitud: g.coordinate.latitude, longitud: g.coordinate.longitude, radio: l.radius > 0 ? l.radius : 100, alLlegar: a.proximity == .enter)
        }.first
        // Sus avisos llevan la hora exacta: aquí se cuentan los minutos que faltan, como en los eventos.
        if let inicio { avisos = (r.alarms ?? []).filter { $0.structuredLocation == nil }.compactMap { a in a.absoluteDate.map { Int((inicio.timeIntervalSince($0) / 60).rounded()) } ?? a.minutos } }
    }
}

extension EKAuthorizationStatus {
    var texto: String {
        switch self {
        case .fullAccess: "Permitido"
        case .writeOnly: "Solo añadir"
        case .denied: "Denegado"
        case .restricted: "Restringido por el Mac"
        case .notDetermined: "Sin preguntar"
        default: "Desconocido"
        }
    }
}
