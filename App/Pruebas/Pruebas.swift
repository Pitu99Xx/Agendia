import EventKit
import Foundation
import Nucleo
import Security

struct Resultado: Identifiable {
    enum Estado { case bien, mal, dato }
    let id = UUID()
    var estado: Estado
    var titulo: String
    var detalle = ""

    var linea: String {
        let marca = switch estado { case .bien: "BIEN"; case .mal: "MAL"; case .dato: "DATO" }
        return "[\(marca)] \(titulo)\(detalle.isEmpty ? "" : ": \(detalle)")"
    }
}

/// Las comprobaciones que abren la fase 1. Solo tocan lo que ellas mismas crean, y lo borran al acabar.
@MainActor
struct Pruebas {
    let almacen: EKEventStore

    static let aviso = "Prueba de Agendia (se borra sola)"

    // MARK: Calendarios

    /// Crea un evento dentro de 60 días a las 3:00, sin avisos ni invitados; lo cambia, espera a la sincronización y lo borra.
    func evento(en idCalendario: String) async -> [Resultado] {
        guard let calendario = almacen.calendar(withIdentifier: idCalendario) else {
            return [Resultado(estado: .mal, titulo: "No encuentro ese calendario")]
        }
        var r: [Resultado] = []
        let cal = Calendar.current
        let dia = cal.startOfDay(for: cal.date(byAdding: .day, value: 60, to: .now)!)
        let inicio = cal.date(bySettingHour: 3, minute: 0, second: 0, of: dia)!
        let bloque = UUID()
        let e = EKEvent(eventStore: almacen)
        e.calendar = calendario
        e.title = Self.aviso
        e.startDate = inicio
        e.endDate = inicio.addingTimeInterval(1800)
        e.alarms = nil
        e.url = MarcaBloque.url(bloque)
        do {
            try almacen.save(e, span: .thisEvent, commit: true)
        } catch {
            return [Resultado(estado: .mal, titulo: "Crear evento", detalle: error.localizedDescription)]
        }
        r.append(Resultado(estado: .bien, titulo: "Crear evento"))
        let antes = Huella(e, bloque: bloque)

        e.startDate = inicio.addingTimeInterval(3600)
        e.endDate = inicio.addingTimeInterval(5400)
        do {
            try almacen.save(e, span: .thisEvent, commit: true)
            r.append(Resultado(estado: .bien, titulo: "Mover evento"))
        } catch {
            r.append(Resultado(estado: .mal, titulo: "Mover evento", detalle: error.localizedDescription))
        }

        almacen.refreshSourcesIfNecessary()
        try? await Task.sleep(for: .seconds(25))
        // Se empieza de cero para leer lo que hay guardado de verdad, no lo que queda en memoria.
        almacen.reset()
        let propios = delDia(inicio, en: idCalendario).filter { MarcaBloque.id(en: $0.url) == bloque }
        if let v = propios.first {
            let ahora = Huella(v, bloque: bloque)
            r.append(Resultado(estado: .bien, titulo: "Leerlo tras sincronizar, con la marca de bloque"))
            r.append(Resultado(estado: .dato, titulo: "Identificador del Mac", detalle: ahora.idLocal == antes.idLocal ? "no cambia" : "cambia"))
            r.append(Resultado(estado: .dato, titulo: "Identificador del servidor", detalle: ahora.idExterno == antes.idExterno ? "no cambia" : "cambia"))
        } else {
            let sinMarca = delDia(inicio, en: idCalendario).contains { $0.title == Self.aviso }
            r.append(Resultado(estado: .mal, titulo: "Leerlo tras sincronizar",
                               detalle: sinMarca ? "el evento está, pero ha perdido la marca de bloque" : "no aparece"))
        }
        r += limpiarEventos(inicio, en: idCalendario)
        return r
    }

    private func delDia(_ fecha: Date, en id: String) -> [EKEvent] {
        guard let c = almacen.calendar(withIdentifier: id) else { return [] }
        let a = Calendar.current.startOfDay(for: fecha)
        return almacen.events(matching: almacen.predicateForEvents(withStart: a, end: a.addingTimeInterval(86400), calendars: [c]))
    }

    private func limpiarEventos(_ fecha: Date, en id: String) -> [Resultado] {
        do {
            // Solo los de la prueba: mismo título exacto y mismo día.
            for e in delDia(fecha, en: id) where e.title == Self.aviso { try almacen.remove(e, span: .thisEvent, commit: true) }
        } catch {
            return [Resultado(estado: .mal, titulo: "Borrar evento", detalle: "\(error.localizedDescription). Bórralo a mano en Calendario.")]
        }
        let queda = delDia(fecha, en: id).contains { $0.title == Self.aviso }
        return [Resultado(estado: queda ? .mal : .bien, titulo: "Borrar evento", detalle: queda ? "sigue ahí; bórralo a mano en Calendario" : "")]
    }

    // MARK: Recordatorios

    func recordatorio(en idLista: String) async -> [Resultado] {
        guard let lista = almacen.calendar(withIdentifier: idLista) else {
            return [Resultado(estado: .mal, titulo: "No encuentro esa lista")]
        }
        var r: [Resultado] = []
        let n = EKReminder(eventStore: almacen)
        n.calendar = lista
        n.title = Self.aviso
        let dia = Calendar.current.date(byAdding: .day, value: 60, to: .now)!
        n.dueDateComponents = Calendar.current.dateComponents([.year, .month, .day], from: dia)
        do {
            try almacen.save(n, commit: true)
            r.append(Resultado(estado: .bien, titulo: "Crear recordatorio"))
            n.priority = 5
            n.isCompleted = true
            try almacen.save(n, commit: true)
            r.append(Resultado(estado: .bien, titulo: "Completar recordatorio"))
        } catch {
            r.append(Resultado(estado: .mal, titulo: "Crear o completar recordatorio", detalle: error.localizedDescription))
        }
        guard !n.isNew else { return r }
        do {
            try almacen.remove(n, commit: true)
            r.append(Resultado(estado: .bien, titulo: "Borrar recordatorio"))
        } catch {
            r.append(Resultado(estado: .mal, titulo: "Borrar recordatorio", detalle: "\(error.localizedDescription). Bórralo a mano en Recordatorios."))
        }
        return r
    }

    /// Enseña todas las fechas que el Mac deja ver, para saber si la fecha límite está entre ellas.
    nonisolated func fechas(de texto: String) async -> [Resultado] {
        let almacen = await self.almacen
        let p = almacen.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        return await withCheckedContinuation { c in
            almacen.fetchReminders(matching: p) { todos in
                let hallados = (todos ?? []).filter { ($0.title ?? "").localizedCaseInsensitiveContains(texto) }.prefix(5)
                let r = hallados.map { x in
                    Resultado(estado: .dato, titulo: x.title ?? "Sin título", detalle: [
                        "fecha: \(Self.texto(x.dueDateComponents))",
                        "inicio: \(Self.texto(x.startDateComponents))",
                        "avisos: \((x.alarms ?? []).map { $0.absoluteDate?.formatted() ?? "relativo o por lugar" }.joined(separator: ", "))",
                    ].joined(separator: "; "))
                }
                c.resume(returning: r.isEmpty ? [Resultado(estado: .mal, titulo: "Ningún recordatorio pendiente contiene «\(texto)»")] : r)
            }
        }
    }

    private nonisolated static func texto(_ c: DateComponents?) -> String {
        guard let c, let d = (c.calendar ?? .current).date(from: c) else { return "ninguna" }
        return d.formatted(date: .numeric, time: c.hour == nil ? .omitted : .shortened)
    }

    // MARK: Llavero

    /// Guarda y lee en el llavero del Mac sin el permiso «Keychain Sharing», que es lo que ataría la app a 7 días.
    func llavero() -> [Resultado] {
        let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                   kSecAttrService as String: "Agendia.prueba", kSecAttrAccount as String: "sesion"]
        let secreto = Data(UUID().uuidString.utf8)
        SecItemDelete(base as CFDictionary)
        let guardar = SecItemAdd(base.merging([kSecValueData as String: secreto]) { $1 } as CFDictionary, nil)
        var leido: CFTypeRef?
        let leer = SecItemCopyMatching(base.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &leido)
        SecItemDelete(base as CFDictionary)
        let bien = guardar == errSecSuccess && leer == errSecSuccess && (leido as? Data) == secreto
        return [Resultado(estado: bien ? .bien : .mal, titulo: "Guardar la sesión en el llavero sin permisos especiales",
                          detalle: bien ? "" : "códigos \(guardar) y \(leer)")]
    }

    /// La caducidad la marca el perfil incrustado en la app. Sin perfil no caduca.
    func caducidad() -> [Resultado] {
        let url = Bundle.main.bundleURL.appending(path: "Contents/embedded.provisionprofile")
        guard let datos = try? Data(contentsOf: url) else {
            return [Resultado(estado: .bien, titulo: "La app no lleva perfil", detalle: "no caduca a los 7 días")]
        }
        var detalle = "no he podido leer la fecha"
        if let a = datos.range(of: Data("<?xml".utf8)), let b = datos.range(of: Data("</plist>".utf8)),
           let p = try? PropertyListSerialization.propertyList(from: datos[a.lowerBound..<b.upperBound], format: nil) as? [String: Any],
           let fecha = p["ExpirationDate"] as? Date {
            detalle = "caduca el \(fecha.formatted(date: .numeric, time: .shortened))"
        }
        return [Resultado(estado: .dato, titulo: "La app lleva perfil", detalle: detalle)]
    }
}

extension Huella {
    init(_ e: EKEvent, bloque: UUID? = nil) {
        self.init(idLocal: e.calendarItemIdentifier, idExterno: e.calendarItemExternalIdentifier, titulo: e.title ?? "",
                  inicio: e.startDate, coleccion: e.calendar.calendarIdentifier, bloque: bloque ?? MarcaBloque.id(en: e.url))
    }
}
