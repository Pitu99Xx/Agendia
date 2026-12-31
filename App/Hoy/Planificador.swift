import Nucleo
import Observation
import SwiftUI

/// Planificar el día: el plan a lápiz, lo que se arrastra y lo que vuela de un sitio a otro.
@MainActor @Observable
final class Planificador {
    /// Medidas de la rejilla de horas, dentro de su columna.
    enum Medida { static let hora = 38.0, margen = 8.0, izquierda = 56.0 }
    static let espacio = NamedCoordinateSpace.named("hoy")

    enum Destino: Equatable { case hueco(Int), sobre(String) }

    struct Ficha: Equatable { var id: String; var titulo: String; var tinte: Tinte; var minutos: Int }
    /// Una ficha que va sola de un sitio a otro.
    struct Vuelo: Identifiable { let id = UUID(); var ficha: Ficha; var desde: CGRect; var hasta: CGRect; var funde = false }

    private(set) var plan: Plan?
    private(set) var arrastre: Ficha?
    private(set) var destino: Destino?
    /// Aparte: cambia con cada movimiento del ratón y solo lo mira la ficha que flota.
    private(set) var punto = CGPoint.zero
    private(set) var agarre = CGSize.zero
    private(set) var vuelos: [Vuelo] = []
    /// Lo que llega volando no se ve en su sitio hasta que llega.
    private(set) var ocultos: Set<String> = []
    private(set) var estirando: String?
    /// El bloque cuyo nombre se escribe.
    private(set) var escribiendo: String?
    private(set) var aceptando = false
    /// Cambia para que una ficha dé un latido.
    private(set) var latidos: [String: Int] = [:]
    @ObservationIgnored private var pasos: [Plan] = []
    @ObservationIgnored weak var modelo: Modelo?
    /// Dónde están las cosas, en el espacio de Hoy.
    @ObservationIgnored var rejilla = CGRect.zero
    @ObservationIgnored var filas: [String: CGRect] = [:]
    /// Por dónde va cada ficha, para cogerla. No puede vivir en la vista: cambia en cada fotograma y la volvería a pintar.
    @ObservationIgnored var marcos: [String: CGRect] = [:]

    var activo: Bool { plan != nil }
    var puedeDeshacer: Bool { activo && !pasos.isEmpty && !aceptando }

    // MARK: Entrar y salir

    func puede(_ fecha: Date) -> Bool { fecha >= Calendar.current.startOfDay(for: .now) }

    func abrir() {
        guard let modelo, plan == nil, puede(modelo.dia.fecha) else { return }
        pasos = []
        withAnimation(.amplio) { plan = nuevo(modelo.dia) }
    }

    private func nuevo(_ dia: Dia) -> Plan? {
        guard let modelo else { return nil }
        let minutos = Dictionary(dia.sinHora.compactMap { e in modelo.recordatorios.anexo(e)?.minutos.map { (e.id, $0) } }) { a, _ in a }
        return calendario.map { Plan(dia: dia, coleccion: $0, minutos: minutos) }
    }

    /// Lo que quede a lápiz se descarta, y se ofrece recuperarlo.
    func cerrar() {
        guard let p = plan, !aceptando else { return }
        escribiendo = nil
        withAnimation(.amplio) { plan = nil }
        guard p.lapices > 0 else { return }
        modelo?.mostrar(Aviso(texto: "Borrador descartado", deshacer: { [self] in recuperar(p) }, boton: "Recuperar"))
    }

    private func recuperar(_ p: Plan) {
        guard let modelo else { return }
        modelo.ir(a: .hoy); modelo.ir(aDia: p.dia.fecha)
        Task {
            // Si era de otro día, primero hay que llegar a él.
            for _ in 0..<40 where modelo.dia.fecha != p.dia.fecha { try? await Task.sleep(for: .milliseconds(50)) }
            guard modelo.dia.fecha == p.dia.fecha else { return }
            var p = p
            p.actualizar(modelo.dia)
            pasos = []
            withAnimation(.amplio) { plan = p }
        }
    }

    func alternar() { activo ? cerrar() : abrir() }

    func alCambiarDeDia(_ d: Date) { if let p = plan, p.lapices > 0 || !puede(d) { cerrar() } }

    func actualizar(_ dia: Dia) {
        guard var p = plan else { return }
        if p.dia.fecha != dia.fecha { plan = nuevo(dia); pasos = []; return }
        p.actualizar(dia)
        plan = p
        pasos = []
    }

    // MARK: Cambios a lápiz

    private func cambiar(_ curva: Animation = .suave, _ cambio: (inout Plan) -> Void) {
        guard var p = plan, !aceptando else { return }
        let antes = p
        cambio(&p)
        guard p != antes else { return }
        pasos.append(antes)
        withAnimation(curva) { plan = p }
    }

    func deshacer() { if puedeDeshacer { let p = pasos.removeLast(); withAnimation(.suave) { plan = p } } }
    func descartar() { cambiar { $0 = nuevo($0.dia) ?? $0 } }
    func alargar(_ e: Elemento) { cambiar(.vivo) { $0.alargar(e) } }
    func sacar(_ id: String) { cambiar { $0.quitar(id) } }

    /// Un clic en la lista lo lleva al primer hueco en el que cabe.
    func colocar(_ e: Elemento) {
        guard var p = plan, !e.hecho, !aceptando else { return }
        guard p.colocar(e, ahora: .now) else { modelo?.mostrar(Aviso(texto: "No queda ningún hueco tan largo")); return }
        let desde = filas[e.id]
        cambiar { $0 = p }
        if let desde { volar(ficha(e), desde, a: e.id) }
    }

    func nuevoBloque() {
        guard var p = plan, !aceptando else { return }
        guard let id = p.nuevoBloque(ahora: .now) else { modelo?.mostrar(Aviso(texto: "No queda ningún hueco")); return }
        cambiar { $0 = p }
        Task { try? await Task.sleep(for: .milliseconds(200)); if plan?.ratos[id] != nil { escribiendo = id } }
    }

    func escribir(_ id: String) { if plan?.nuevos.contains(where: { $0.clave == id }) == true, !aceptando { escribiendo = id } }
    func renombrar(_ id: String, _ t: String) {
        guard escribiendo == id else { return }
        escribiendo = nil
        cambiar { $0.renombrar(id, t) }
    }

    // MARK: Arrastrar

    func ficha(_ e: Elemento) -> Ficha { Ficha(id: e.id, titulo: e.titulo, tinte: e.coleccion.tinte, minutos: plan?.largo(e.id) ?? 30) }

    func arrastrar(_ e: Elemento, _ v: DragGesture.Value, desde marco: CGRect, enRejilla: Bool) {
        guard plan != nil, !e.hecho, !aceptando else { return }
        if arrastre?.id != e.id {
            guard arrastre == nil else { return }
            agarre = CGSize(width: min(v.startLocation.x - marco.minX, enRejilla ? 200 : 250), height: enRejilla ? min(v.startLocation.y - marco.minY, 30) : 22)
            punto = v.location
            escribiendo = nil
            withAnimation(.vivo) { arrastre = ficha(e) }
        }
        punto = v.location
        apuntar()
    }

    private func apuntar() {
        guard let plan, let a = arrastre else { return }
        let q = CGPoint(x: punto.x - rejilla.minX, y: punto.y - rejilla.minY), horas = plan.horas(ahora: .now)
        let base = Self.base(plan)
        var nuevo: Destino?
        if q.x > -30, q.x < rejilla.width + 20, q.y > base - 28, q.y < base + Double(horas.count - 1) * Medida.hora + 30 {
            if let p = plan.puestos.last(where: { Self.marco($0, plan, ancho: rejilla.width).insetBy(dx: 0, dy: -1).contains(q) && plan.admite(a.id, sobre: $0) }) {
                nuevo = .sobre(p.id)
            } else {
                let m = Rejilla.ajustar(((q.y - agarre.height - base) / Medida.hora + Double(horas.lowerBound)) * 60)
                nuevo = .hueco(min(max(m, horas.lowerBound * 60), horas.upperBound * 60 - a.minutos))
            }
        }
        guard nuevo != destino else { return }
        if nuevo != nil, destino != nil { Toque.dia() }
        withAnimation(.vivo) { destino = nuevo }
    }

    func soltar() {
        guard let a = arrastre else { return }
        let desde = CGRect(x: punto.x - agarre.width, y: punto.y - agarre.height, width: 262, height: 44)
        let d = destino
        withAnimation(.easeOut(duration: 0.15)) { destino = nil }
        switch d {
        case .hueco(let m)?:
            cambiar { $0.poner(a.id, en: m) }
            volar(a, desde, a: a.id)
        case .sobre(let id)?:
            var clave = id
            cambiar { p in if let x = p.puestos.first(where: { $0.id == id }) { clave = p.juntar(a.id, con: x) } }
            volar(a, desde, a: clave, funde: true)
        case nil:
            // Si venía de la rejilla, su fila de la lista está por nacer.
            if plan?.ratos[a.id] != nil { filas[a.id] = nil }
            cambiar { $0.quitar(a.id) }
            volver(a, desde)
        }
    }

    func estirar(_ id: String, desde r: Plan.Rato, _ dy: Double) {
        guard var p = plan, !aceptando else { return }
        if estirando == nil { pasos.append(p); estirando = id }
        p.estirar(id, hasta: r.hasta + Rejilla.ajustar(dy / Medida.hora * 60))
        if p != plan { Toque.dia(); withAnimation(.easeOut(duration: 0.1)) { plan = p } }
    }
    func dejarDeEstirar() { estirando = nil }

    // MARK: Vuelos

    /// Lo que hay por encima de las horas: los eventos de todo el día.
    static func base(_ p: Plan) -> Double { Medida.margen + Double(p.dia.todoElDia.count) * LineaVista.altoEntero }

    /// Dónde queda cada ficha dentro de la columna.
    static func marco(_ p: Plan.Puesto, _ plan: Plan, ancho: Double) -> CGRect {
        let hora = Double(plan.horas(ahora: .now).lowerBound), libre = max(0, ancho - Medida.izquierda), w = libre / Double(p.columnas)
        return CGRect(x: Medida.izquierda + w * Double(p.columna), y: base(plan) + (Double(p.rato.desde) / 60 - hora) * Medida.hora + 1,
                      width: max(0, w - (p.columna + 1 < p.columnas ? 3 : 0)), height: max(17, Double(p.rato.minutos) / 60 * Medida.hora - 2))
    }

    private func volar(_ f: Ficha, _ desde: CGRect, a id: String, funde: Bool = false) {
        guard let plan, let p = plan.puestos.first(where: { $0.id == id }) else { arrastre = nil; return }
        var hasta = Self.marco(p, plan, ancho: rejilla.width).offsetBy(dx: rejilla.minX, dy: rejilla.minY)
        // En un bloque no ocupa su sitio: se mete dentro.
        if funde { hasta = hasta.insetBy(dx: 12, dy: max(0, (hasta.height - 16) / 2)) } else { ocultos.insert(id) }
        lanzar(Vuelo(ficha: f, desde: desde, hasta: hasta, funde: funde), id)
        if funde { Task { try? await Task.sleep(for: .milliseconds(140)); latidos[id, default: 0] += 1 } }
    }

    /// De vuelta a la lista: hay que esperar a que su fila tenga sitio.
    private func volver(_ f: Ficha, _ desde: CGRect) {
        ocultos.insert(f.id)
        Task {
            for _ in 0..<6 where filas[f.id] == nil { try? await Task.sleep(for: .milliseconds(16)) }
            guard let hasta = filas[f.id] else { arrastre = nil; ocultos.remove(f.id); return }
            lanzar(Vuelo(ficha: f, desde: desde, hasta: hasta), f.id)
        }
    }

    private func lanzar(_ v: Vuelo, _ id: String) {
        vuelos.append(v)
        arrastre = nil
        Task {
            try? await Task.sleep(for: .milliseconds(240))
            withAnimation(.easeOut(duration: 0.13)) { _ = ocultos.remove(id) }
            try? await Task.sleep(for: .milliseconds(180))
            vuelos.removeAll { $0.id == v.id }
        }
    }

    // MARK: Aceptar

    /// El calendario de los bloques: el que se eligió, uno llamado Agendia, o uno nuevo con ese nombre que se crea al aceptar.
    static let porCrear = "por-crear"
    private var agendia: Coleccion? {
        modelo?.fuente.cuentaPropia.map { Coleccion(id: Self.porCrear, nombre: "Agendia", cuenta: $0, tipo: .calendario, tinte: Tinte(hex: 0x2F6BFF), editable: true) }
    }
    /// Los que se pueden elegir. El que está por crear sobra cuando ya hay uno con ese nombre.
    var calendarios: [Coleccion] {
        let hay = modelo?.agenda.editables ?? []
        return (hay.contains { $0.nombre == "Agendia" } ? [] : [agendia].compactMap { $0 }) + hay
    }
    private var calendario: Coleccion? {
        let c = calendarios, guardado = UserDefaults.standard.string(forKey: "calendarioDeBloques")
        return c.first { $0.id == guardado } ?? c.first { $0.nombre == "Agendia" } ?? modelo?.agenda.calendarioPropuesto
            // Sin calendarios también se puede planificar: solo no habrá bloques.
            ?? Coleccion(id: Self.porCrear, nombre: "Agendia", cuenta: "", tipo: .calendario, tinte: Tinte(hex: 0x2F6BFF), editable: true)
    }
    func llevarBloques(a c: Coleccion) {
        UserDefaults.standard.set(c.id, forKey: "calendarioDeBloques")
        if var p = plan { p.coleccion = c; withAnimation(.vivo) { plan = p } }
    }

    func aceptar() {
        guard let modelo, let p = plan, p.lapices > 0, !aceptando else { return }
        escribiendo = nil
        let n = p.lapices, deshacer: @MainActor () throws -> Void
        do { deshacer = try modelo.escribir(p.cambios) } catch {
            modelo.mostrar(Aviso(texto: error.localizedDescription))
            Task { await modelo.cargar() }
            return
        }
        for (id, _) in p.ratos { latidos[id, default: 0] += 1 }
        withAnimation(.suave) { aceptando = true }
        Task {
            // Un momento para ver cómo se pasa a limpio, y la rejilla vuelve a ser la línea del día.
            async let espera: Void? = try? Task.sleep(for: .milliseconds(520))
            await modelo.cargarDia()
            _ = await espera
            withAnimation(.amplio) { plan = nil; aceptando = false }
            pasos = []
            modelo.agenda.refrescar()
            modelo.mostrar(Aviso(texto: n == 1 ? "Un plan guardado en tu día" : "\(n) planes guardados en tu día", deshacer: {
                try deshacer()
                Task { await modelo.cargar() }
            }))
        }
    }
}

extension Modelo {
    /// Pasa a limpio un plan: primero los bloques, que son eventos, y después los recordatorios. Devuelve cómo deshacerlo.
    fileprivate func escribir(_ c: Plan.Cambios) throws -> @MainActor () throws -> Void {
        var volver: [@MainActor () throws -> Void] = []
        do {
            if var destino = c.nuevos.first?.coleccion {
                if destino.id == Planificador.porCrear {
                    destino = try fuente.crearCalendario(nombre: destino.nombre, tinte: destino.tinte)
                    UserDefaults.standard.set(destino.id, forKey: "calendarioDeBloques")
                }
                for var b in c.nuevos {
                    b.coleccion = destino
                    let hecho = try fuente.crear(b)
                    volver.append { [fuente] in _ = try fuente.borrar(hecho, alcance: .este) }
                }
            }
            for b in c.bloques {
                let hecho = try fuente.guardar(b.despues, original: b.antes, alcance: .este)
                volver.append { [fuente] in _ = try fuente.guardar(b.antes, original: hecho, alcance: .este) }
            }
            volver.append(try recordatorios.planificar(c.recordatorios))
        } catch {
            for v in volver.reversed() { try? v() }
            throw error
        }
        return { [volver] in for v in volver.reversed() { try v() } }
    }
}
