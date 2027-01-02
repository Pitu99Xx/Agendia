import Foundation
import Nucleo
import Observation
import SwiftUI

enum Seccion: String, CaseIterable, Identifiable {
    case hoy = "Hoy", calendario = "Calendario", recordatorios = "Recordatorios", notas = "Notas", pruebas = "Pruebas"
    var id: Self { self }
    var icono: String {
        switch self { case .hoy: "sun.max"; case .calendario: "calendar"; case .recordatorios: "list.bullet"; case .notas: "note.text"; case .pruebas: "checklist" }
    }
}

/// La página a la que se vincula lo que se va a crear.
enum NotaElegida: Equatable { case pagina(UUID), nueva(String) }

@MainActor @Observable
final class Modelo {
    let mac = FuenteMac()
    let cuenta = Cuenta()
    let agenda: Agenda
    let recordatorios: Recordatorios
    let cuaderno = Cuaderno()
    let periodos = Periodos()
    let alarmas = Alarmas()
    let nacimiento = Nacimiento()
    let planificador = Planificador()
    let meteo = Meteo()
    /// El panel que se abre desde la barra de abajo.
    private(set) var comando: Comando?
    private(set) var aviso: Aviso?
    /// Las flechas del teclado, para moverse por lo que se ha encontrado.
    private(set) var flecha = (veces: 0, paso: 1)
    func mover(_ n: Int) { flecha = (flecha.veces + 1, n) }
    /// Dónde está lo que hay a la derecha de la barra lateral.
    var zona = CGRect.zero
    @ObservationIgnored let fuente: any FuenteAgenda & FuenteRecordatorios
    @ObservationIgnored let deslizDias = DeslizDias()
    private(set) var seccion = Seccion.hoy
    /// 1 al bajar en la barra lateral, -1 al subir: decide de dónde viene el contenido.
    private(set) var sentidoSeccion = 1
    /// Cuántas veces se ha entrado en cada sección, con el signo de la última dirección.
    private(set) var llegadas: [Seccion: Int] = [:]
    private(set) var fecha = Calendar.current.startOfDay(for: .now)
    /// El día al que se va, mientras no se ha pintado: dos pasos seguidos cuentan como dos.
    @ObservationIgnored private var pedida: Date?
    /// Lo leído del Mac, antes de repartirlo.
    @ObservationIgnored private var leido: [Elemento] = []
    private(set) var sentidoDia = 1
    private(set) var dia = Dia(fecha: .now, elementos: [])
    /// El día de hoy, se esté viendo el que se esté viendo. Es lo que enseña la barra de menús.
    private(set) var hoy = Dia(fecha: .now, elementos: [])
    /// Trae la ventana delante, también si se había cerrado.
    @ObservationIgnored var traerVentana: () -> Void = {}
    /// Lo que falta por hacer hoy, para la barra lateral.
    private(set) var quedan = 0
    @ObservationIgnored private var leidoHoy: [Elemento]?
    @ObservationIgnored private var vive = false
    private(set) var permisos = Permisos.actuales

    init(fuente otra: (any FuenteAgenda & FuenteRecordatorios)? = nil) {
        if let otra { fuente = otra } else { fuente = mac }
        agenda = Agenda(fuente: fuente)
        recordatorios = Recordatorios(fuente: fuente)
        recordatorios.alCambiar = { [weak self] in Task { await self?.cargarDia() } }
        recordatorios.alColocar = { [weak self] in
            guard let self else { return }
            alarmas.programar(recordatorios.conAlarma)
            // Lo que dura cada uno y su bloque pueden llegar de otro equipo.
            armar(.suave)
        }
        agenda.alCambiar = { [weak self] in Task { await self?.cargarDia() } }
        planificador.modelo = self
        cuaderno.avisar = { [weak self] in self?.mostrar($0) }
        cuaderno.externo = { [fuente] in fuente.externo(de: $0) }
        cuaderno.encontrar = { [recordatorios, fuente] v in
            if v.tipo == .recordatorio, let r = recordatorios.encontrar(v) { return r }
            return fuente.encontrar(v).flatMap { recordatorios.oculto($0) ? nil : $0 }
        }
        alarmas.completar = { [weak self] e in if !e.hecho { self?.completar(e) } }
    }

    /// Lo que sigue en marcha aunque se cierre la ventana.
    func vivir() {
        guard !vive else { return }
        vive = true
        Task { await cuenta.abrir() }
        Task { await vigilarCambios() }
    }

    /// A medianoche, quien estaba viendo hoy sigue viendo hoy.
    func pasarMedianoche() {
        let ayer = hoy.fecha
        guard !Calendar.current.isDateInToday(ayer) else { return }
        hoy = Dia(fecha: .now, elementos: [])
        leidoHoy = nil
        if fecha == ayer { ir(aDia: .now) }
        Task { await cargar() }
    }

    /// Se llama al abrir y cada vez que el Mac avisa de un cambio.
    func cargar() async {
        // Lo que se acaba de completar se queda un momento donde estaba.
        let falta = recordatorios.calma.timeIntervalSinceNow
        if falta > 0 { try? await Task.sleep(for: .seconds(falta)) }
        permisos = .actuales
        agenda.refrescar()
        await recordatorios.recargar()
        await cargarDia()
        cuaderno.resolver()
        // Después de los otros permisos: que macOS no pregunte dos cosas a la vez.
        if permisos.completos, fuente === mac { meteo.refrescar() }
    }

    /// Al cambiar de día en Hoy basta con esto: el calendario no se toca.
    func cargarDia() async {
        let pedida = fecha
        let esHoy = Calendar.current.isDateInToday(pedida)
        let elementos = await leer(pedida), deHoy = esHoy ? nil : await leer(.now)
        // Si mientras tanto se ha cambiado de día, esta respuesta ya no sirve.
        guard pedida == fecha else { return }
        leido = elementos
        leidoHoy = deHoy
        armar(.suave, pedida)
        cuaderno.resolver()
    }

    private func leer(_ d: Date) async -> [Elemento] { await fuente.elementos(del: d).filter { !recordatorios.oculto($0) }.sinRepetidos }

    /// Reparte lo leído. Recordatorios no sabe cuánto dura nada ni conoce los bloques: eso lo pone Agendia.
    private func armar(_ curva: Animation, _ f: Date? = nil) {
        let nuevo = vestir(leido, f ?? dia.fecha)
        if nuevo != dia { withAnimation(curva) { dia = nuevo; planificador.actualizar(nuevo) } }
        let h = Calendar.current.isDateInToday(nuevo.fecha) ? nuevo : leidoHoy.map { vestir($0, .now) } ?? hoy
        if h != hoy { hoy = h }
        cuaderno.hoy = hoy.conHora + hoy.todoElDia + hoy.sinHora
        quedan = hoy.pendientes(ahora: .now)
    }

    private func vestir(_ leido: [Elemento], _ f: Date) -> Dia {
        var bloques: [String: UUID] = [:]
        let vestidos = leido.map { e in
            guard e.tipo == .recordatorio, let a = recordatorios.anexo(e) else { return e }
            var e = e
            bloques[e.id] = a.bloque
            if !e.sinHora, let n = a.minutos { e.fin = e.inicio?.addingTimeInterval(Double(n) * 60) }
            return e
        }
        return Dia(fecha: f, elementos: vestidos, bloques: bloques)
    }

    /// Se completa igual desde Hoy que desde Recordatorios.
    func completar(_ e: Elemento) {
        let nuevo = recordatorios.completar(e)
        leido = leido.map { $0.id == nuevo.id ? nuevo : $0 }
        leidoHoy = leidoHoy?.map { $0.id == nuevo.id ? nuevo : $0 }
        armar(.vivo)
        cuaderno.resolver()
    }

    /// Bajar en la barra lateral trae el contenido desde abajo; subir, desde arriba.
    func ir(a nueva: Seccion) {
        guard nueva != seccion else { return }
        let orden = Seccion.allCases
        if seccion == .calendario { agenda.cerrarFicha() }
        if seccion == .hoy { cerrarDetalle() }
        if nueva == .recordatorios { recordatorios.asentar() }
        if seccion == .recordatorios { recordatorios.guardarYa() }
        if seccion == .notas { cuaderno.dejar() }
        sentidoSeccion = orden.firstIndex(of: nueva)! > orden.firstIndex(of: seccion)! ? 1 : -1
        llegadas[nueva] = (abs(llegadas[nueva] ?? 0) + 1) * sentidoSeccion
        seccion = nueva
    }

    /// Desde un evento, un recordatorio o la búsqueda.
    func abrirNota(_ id: UUID) {
        ir(a: .notas)
        cuaderno.abrir(id)
    }

    /// Una lista de la barra lateral. Pulsarla otra vez vuelve a enseñarlas todas.
    func ir(aLista id: String) {
        recordatorios.ver(lista: seccion == .recordatorios && recordatorios.lista == id ? nil : id)
        ir(a: .recordatorios)
    }

    /// El día siguiente entra por la derecha. La dirección se pinta antes de que salga lo antiguo.
    func ir(aDia d: Date) {
        let d = Calendar.current.startOfDay(for: d)
        let actual = pedida ?? fecha
        guard d != actual else { return }
        cerrarDetalle()
        sentidoDia = d > actual ? 1 : -1
        planificador.alCambiarDeDia(d)
        pedida = d
        trasPintar { [self] in
            guard pedida == d else { return }
            pedida = nil
            withAnimation(.suave) { fecha = d }
        }
    }
    func pasarDia(_ n: Int) { ir(aDia: Calendar.current.date(byAdding: .day, value: n, to: pedida ?? fecha)!) }

    // MARK: Detalles desde Hoy

    /// El mismo elemento puede verse en dos sitios a la vez: la ficha nace del que se ha pulsado.
    enum Sitio: String { case ahora, linea, suelto }
    static func clave(_ e: Elemento, _ s: Sitio) -> String { "hoy|\(s.rawValue)|\(e.id)" }

    private var apunte: (clave: String, id: String)?
    /// Lo que se ve en la ficha es un recordatorio. Al cerrarse sigue valiendo, para que no cambie mientras se recoge.
    private(set) var detalleDeRecordatorio = false
    private var ultimoApunte: Elemento?

    /// La ficha abierta en Hoy. Los eventos los lleva el calendario; los recordatorios, su sección.
    var detalle: String? { apunte?.clave ?? agenda.ficha.flatMap { $0.hasPrefix("hoy|") ? $0 : nil } }
    var recordatorioEnDetalle: Elemento? {
        guard let apunte, let e = recordatorios.edicion, e.id == apunte.id else { return ultimoApunte }
        return e
    }

    func detallar(_ e: Elemento, _ s: Sitio) {
        guard detalle == nil, comando == nil else { return }
        if e.tipo == .recordatorio {
            guard recordatorios.mirar(e.id) else { return }
            ultimoApunte = e
            detalleDeRecordatorio = true
            apunte = (Self.clave(e, s), e.id)
        } else {
            detalleDeRecordatorio = false
            agenda.abrirFicha(e, en: Self.clave(e, s), eligiendo: false)
        }
    }

    /// Cerrar guarda.
    func cerrarDetalle() {
        guard let apunte else { if detalle != nil { agenda.terminarFicha() }; return }
        recordatorios.alSoltarTexto { [self] in
            guard self.apunte?.clave == apunte.clave else { return }
            recordatorios.guardarYa()
            ultimoApunte = recordatorioEnDetalle
            self.apunte = nil
            recordatorios.dejarDeMirar()
            // Se enseña ya cambiado, sin esperar a leerlo.
            if let e = ultimoApunte { leido = leido.map { $0.id == e.id ? e : $0 }; armar(.suave) }
            Task { await cargarDia() }
        }
    }

    func eliminarDetalle(_ e: Elemento) {
        ultimoApunte = e
        apunte = nil
        recordatorios.dejarDeMirar()
        recordatorios.eliminar(e)
    }

    func usarCuenta() {
        let u = cuenta.sesion?.usuario
        periodos.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.anexos.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.apartados.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.filtros.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        cuaderno.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
    }
    func sincronizar() {
        periodos.sincronizar()
        recordatorios.anexos.sincronizar(); recordatorios.apartados.sincronizar(); recordatorios.filtros.sincronizar()
        cuaderno.paginas.sincronizar(); cuaderno.carpeta.mirar()
    }

    // MARK: Crear y buscar

    func abrir(_ c: Comando) {
        guard permisos.completos || fuente !== mac else { return }
        cerrarDetalle()
        agenda.cerrarFicha()
        recordatorios.guardarYa()
        nacimiento.olvidar()
        cuaderno.dejar()
        comando = c
    }
    /// ⌘N y el «+»: en Notas, una página; en lo demás, un evento o un recordatorio.
    func crearLoSuyo() {
        guard seccion == .notas else { return abrir(.crear("")) }
        guard comando == nil else { return }
        let p = cuaderno.pagina, barra = BarraComando.marco(self, zona.size).offsetBy(dx: zona.minX, dy: zona.minY)
        // En una base, y en sus fichas, lo nuevo es otra ficha.
        if let p, p.base?.empezada == true { return cuaderno.crearFicha(en: p.id, desde: barra) }
        if let b = cuaderno.baseDe(p) { return cuaderno.crearFicha(en: b.id) }
        cuaderno.crear(desde: p == nil ? barra : nil)
    }
    func cerrarComando() { comando = nil }

    /// Crea y cierra el panel, que vuela hasta lo que acaba de nacer. Si no está a la vista, lo dice y ofrece ir.
    /// Devuelve qué ha fallado, si algo falla.
    func crear(_ e: Elemento, etiquetas: [String] = [], alarma: Bool = false, nota: NotaElegida? = nil) async -> String? {
        nacimiento.olvidar()
        let hecho: Elemento
        do {
            hecho = e.tipo == .recordatorio ? try recordatorios.crear(e, etiquetas: etiquetas, alarma: alarma) : try agenda.crear(e)
        } catch { return error.localizedDescription }
        switch nota {
        case .pagina(let id): cuaderno.vincular(id, con: cuaderno.vinculo(hecho, serie: hecho.repetido || e.repeticion.ritmo != .nunca))
        case .nueva(let t): cuaderno.crear(titulo: t.isEmpty ? e.titulo : t, vinculo: cuaderno.vinculo(hecho, serie: hecho.repetido || e.repeticion.ritmo != .nunca), abriendo: false)
        case nil: break
        }
        nacimiento.id = hecho.id
        if e.tipo != .recordatorio { agenda.refrescar() }
        await cargarDia()
        try? await Task.sleep(for: .milliseconds(60))
        let seVe = nacimiento.marco.map { zona.insetBy(dx: 0, dy: 30).contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false
        if !seVe { nacimiento.olvidar() }
        comando = nil
        if !seVe {
            let cuando = hecho.inicio.map { Cuando.texto($0, conHora: !hecho.sinHora, ahora: .now).lowercased() } ?? "sin fecha"
            mostrar(Aviso(texto: "Creado: \(cuando)", deshacer: { [self] in ensenar(hecho) }, boton: "Ver"))
        } else if e.tipo != .recordatorio, seccion == .calendario {
            agenda.avisarDe(creado: hecho)
        }
        return nil
    }

    /// Lo escrito desde otra app. Devuelve cuándo ha quedado; si falla, lanza el motivo.
    func apuntar(_ e: Elemento, etiquetas: [String]) async throws -> String {
        let hecho = e.tipo == .recordatorio ? try recordatorios.crear(e, etiquetas: etiquetas) : try agenda.crear(e)
        if e.tipo != .recordatorio { agenda.refrescar() }
        await cargarDia()
        return hecho.inicio.map { Cuando.texto($0, conHora: !hecho.sinHora, ahora: .now).lowercased() } ?? "sin fecha"
    }

    // MARK: Convertir y copiar

    /// Un recordatorio pasa a ser un evento, y al revés. El original se borra; deshacer lo deja como estaba.
    func convertir(_ e: Elemento) {
        do {
            if e.tipo == .recordatorio {
                guard let c = agenda.calendarioPropuesto else { throw ErrorAgenda.sinCalendario }
                let a = recordatorios.anexo(e)
                let n = try agenda.crear(e.comoEvento(en: c, minutos: a?.minutos ?? 30, subtareas: a?.subtareas.map(\.texto) ?? [], ahora: .now))
                cuaderno.traspasar(de: e, a: n)
                recordatorios.eliminar(e, "Convertido en evento, en \(c.nombreVisible)") { [self] in cuaderno.traspasar(de: n, a: e); _ = try? fuente.borrar(n, alcance: .este); agenda.refrescar() }
            } else {
                guard let l = recordatorios.habitual else { throw ErrorAgenda.sinLista }
                let n = try recordatorios.crear(e.comoRecordatorio(en: l))
                agenda.cerrarFicha(descartar: true); agenda.soltar()
                let volver: (@MainActor () throws -> Void)?
                do { volver = try fuente.borrar(e, alcance: .este) } catch { try? recordatorios.quitar(n); throw error }
                cuaderno.traspasar(de: e, a: n)
                mostrar(Aviso(texto: "Convertido en recordatorio, en \(l.nombre)", deshacer: { [self] in
                    cuaderno.traspasar(de: n, a: e)
                    try volver?(); try recordatorios.quitar(n); agenda.refrescar()
                    Task { await cargarDia() }
                }))
            }
            agenda.refrescar()
            Task { await cargarDia() }
        } catch { mostrar(Aviso(texto: error.localizedDescription)) }
    }

    /// Solo este día, aunque se repita.
    func copiar(_ e: Elemento, a c: Coleccion) {
        do {
            let n = try fuente.crear(e.copia(en: c))
            agenda.refrescar()
            Task { await cargarDia() }
            mostrar(Aviso(texto: "Copiado en \(c.nombreVisible)", deshacer: { [self] in
                _ = try fuente.borrar(n, alcance: .este); agenda.refrescar()
                Task { await cargarDia() }
            }))
        } catch { mostrar(Aviso(texto: error.localizedDescription)) }
    }

    /// Lleva a la sección de lo que sea y lo señala.
    func ensenar(_ e: Elemento) {
        nacimiento.olvidar()
        if e.tipo == .recordatorio {
            if !recordatorios.lineas.contains(where: { $0.id == e.id }) { recordatorios.ver(.todo) }
            recordatorios.elegir(e.id)
            ir(a: .recordatorios)
        } else {
            agenda.ensenar(e)
            ir(a: .calendario)
        }
        Task {
            try? await Task.sleep(for: .milliseconds(420))
            // Con el calendario ya en su sitio: al moverse suelta lo que hubiera elegido.
            if e.tipo != .recordatorio, comando == nil, seccion == .calendario { agenda.seleccionar(e, en: e.sinHora ? e.id : "\(e.id)#0") }
            nacimiento.senalar(e.id)
        }
    }

    func mostrar(_ a: Aviso) {
        withAnimation(.suave) { aviso = a }
        Task {
            try? await Task.sleep(for: .seconds(5))
            if aviso?.id == a.id { withAnimation(.suave) { aviso = nil } }
        }
    }
    func pulsarAviso() {
        let accion = aviso?.deshacer
        withAnimation(.suave) { aviso = nil }
        try? accion?()
    }

    func pedirPermisos() async {
        await mac.pedirPermisos()
        await cargar()
    }

    func vigilarCambios() async {
        for await _ in NotificationCenter.default.notifications(named: FuenteMac.haCambiado).map({ _ in () }) {
            await cargar()
        }
    }
}
