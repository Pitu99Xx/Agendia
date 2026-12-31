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

    /// Hace una lista propia y dentro de ella todo lo que hace la sección Recordatorios, con el mismo código. Al acabar borra esa lista.
    func recordatorios(_ mac: FuenteMac) async -> [Resultado] {
        var r: [Resultado] = []
        func anota(_ titulo: String, _ bien: Bool, _ detalle: String = "") { r.append(Resultado(estado: bien ? .bien : .mal, titulo: titulo, detalle: bien ? "" : detalle)) }
        var lista: Coleccion
        do {
            lista = try mac.crearLista(nombre: Self.aviso, tinte: Periodo.paleta[3])
        } catch { return [Resultado(estado: .mal, titulo: "Crear una lista", detalle: error.localizedDescription)] }
        anota("Crear una lista", true)
        func leer() async -> [Elemento] {
            // Se lee lo guardado de verdad, no lo que queda en memoria.
            almacen.reset()
            return await mac.recordatorios().filter { $0.coleccion.id == lista.id }
        }
        do {
            let cal = Calendar.current, manana = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: .now))!
            var e = Elemento(id: "", tipo: .recordatorio, titulo: "Prueba", coleccion: lista, inicio: cal.date(bySettingHour: 9, minute: 30, second: 0, of: manana))
            e.avisos = [10]; e.prioridad = .alta; e.notas = "Nota de prueba"
            e.avisoLugar = AvisoLugar(nombre: "Puerta del Sol", latitud: 40.4169, longitud: -3.7035, radio: 500, alLlegar: false)
            e = try mac.crearRecordatorio(e)
            var v = await leer().first
            anota("Crear con hora, aviso, prioridad y notas", v?.inicio == e.inicio && v?.sinHora == false && v?.avisos == [10] && v?.prioridad == .alta && v?.notas == "Nota de prueba", v.map { "vuelve \($0.inicio?.formatted() ?? "sin fecha"), avisos \($0.avisos), prioridad \($0.prioridad.nombre)" } ?? "no aparece")
            anota("Aviso al salir de un sitio, además del de la hora", v?.avisoLugar.map { $0.esMismoSitio(e.avisoLugar!) && !$0.alLlegar && $0.radio == 500 } == true, v?.avisoLugar.map { "vuelve \($0.texto), \(Int($0.radio)) m" } ?? "no aparece")
            if let antes = v {
                var n = antes
                n.avisoLugar?.alLlegar = true
                n.titulo = "Prueba cambiada"; n.sinHora = true; n.inicio = manana; n.avisos = []; n.repeticion = Repeticion(.diaria)
                _ = try mac.guardarRecordatorio(n, original: antes)
                v = await leer().first
                anota("Cambiarlo a «al llegar»", v?.avisoLugar?.alLlegar == true, "no ha cambiado")
                anota("Quitar la hora y repetir cada día", v?.titulo == n.titulo && v?.sinHora == true && v?.inicio == manana && v?.repeticion.ritmo == .diaria, v.map { "vuelve \($0.inicio?.formatted() ?? "sin fecha"), \($0.repeticion.ritmo.nombre)" } ?? "no aparece")
            }
            if let antes = v {
                var n = antes
                n.hecho = true
                _ = try mac.guardarRecordatorio(n, original: antes)
                try? await Task.sleep(for: .seconds(2))
                let todos = await leer(), sigue = todos.first { !$0.hecho }
                anota("Completar uno que se repite deja pendiente el siguiente", sigue != nil && sigue?.inicio != antes.inicio, "quedan \(todos.count), pendientes \(todos.count { !$0.hecho })")
                r.append(Resultado(estado: .dato, titulo: "Al repetirse, el identificador", detalle: sigue?.id == antes.id ? "lo conserva el siguiente" : "cambia"))
            }
            lista.nombre = Self.aviso + " 2"; lista.tinte = Periodo.paleta[4]
            try mac.guardarLista(lista)
            almacen.reset()
            anota("Cambiar el nombre y el color de la lista", mac.listas().first { $0.id == lista.id }?.nombre == lista.nombre, "no ha cambiado")
        } catch { anota("Escribir en la lista de prueba", false, error.localizedDescription) }
        do {
            try mac.borrarLista(lista)
            almacen.reset()
            anota("Borrar la lista", !mac.listas().contains { $0.id == lista.id }, "sigue ahí; bórrala a mano en Recordatorios")
        } catch { anota("Borrar la lista", false, "\(error.localizedDescription). Bórrala a mano en Recordatorios.") }
        return r
    }

    // MARK: Nube

    func nube(_ cuenta: Cuenta) async -> [Resultado] {
        guard let usuario = cuenta.sesion?.usuario else { return [Resultado(estado: .mal, titulo: "No hay sesión")] }
        let f = Firebase()
        let ruta = "usuarios/\(usuario)/pruebas/\(UUID().uuidString)"
        do {
            let pase = try await cuenta.paseVigente()
            func paso(_ titulo: String, _ codigo: Int, _ esperado: Int = 200) -> Resultado {
                Resultado(estado: codigo == esperado ? .bien : .mal, titulo: titulo, detalle: codigo == esperado ? "" : "código \(codigo)")
            }
            var r = [paso("Guardar en Firebase", try await f.documento(ruta, metodo: "PATCH", campos: ["texto": ["stringValue": Self.aviso]], pase: pase).codigo)]
            let leido = try await f.documento(ruta, pase: pase)
            r.append(paso("Leer de Firebase", String(decoding: leido.cuerpo, as: UTF8.self).contains(Self.aviso) ? leido.codigo : 0))
            r.append(paso("Borrar de Firebase", try await f.documento(ruta, metodo: "DELETE", pase: pase).codigo))
            r.append(paso("Lo de otra persona está cerrado", try await f.documento("usuarios/otra-persona/pruebas/x", pase: pase).codigo, 403))
            return r
        } catch {
            return [Resultado(estado: .mal, titulo: "Nube", detalle: (error as? ErrorAcceso)?.texto ?? error.localizedDescription)]
        }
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
