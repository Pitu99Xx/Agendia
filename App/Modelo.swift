import Foundation
import Nucleo
import Observation
import SwiftUI

enum Seccion: String, CaseIterable, Identifiable {
    case hoy = "Hoy", calendario = "Calendario", recordatorios = "Recordatorios", pruebas = "Pruebas"
    var id: Self { self }
    var icono: String {
        switch self { case .hoy: "sun.max"; case .calendario: "calendar"; case .recordatorios: "list.bullet"; case .pruebas: "checklist" }
    }
}

@MainActor @Observable
final class Modelo {
    let mac = FuenteMac()
    let cuenta = Cuenta()
    let agenda: Agenda
    let recordatorios: Recordatorios
    let periodos = Periodos()
    let alarmas = Alarmas()
    let nacimiento = Nacimiento()
    let planificador = Planificador()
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
    /// Lo que falta por hacer hoy, para la barra lateral.
    private(set) var quedan = 0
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
        planificador.modelo = self
        alarmas.completar = { [weak self] e in if !e.hecho { self?.completar(e) } }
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
    }

    /// Al cambiar de día en Hoy basta con esto: el calendario no se toca.
    func cargarDia() async {
        let pedida = fecha
        let elementos = await fuente.elementos(del: pedida).filter { !recordatorios.oculto($0) }
        // Si mientras tanto se ha cambiado de día, esta respuesta ya no sirve.
        guard pedida == fecha else { return }
        leido = elementos
        armar(.suave, pedida)
    }

    /// Reparte lo leído. Recordatorios no sabe cuánto dura nada ni conoce los bloques: eso lo pone Agendia.
    private func armar(_ curva: Animation, _ f: Date? = nil) {
        var bloques: [String: UUID] = [:]
        let vestidos = leido.map { e in
            guard e.tipo == .recordatorio, let a = recordatorios.anexo(e) else { return e }
            var e = e
            bloques[e.id] = a.bloque
            if !e.sinHora, let n = a.minutos { e.fin = e.inicio?.addingTimeInterval(Double(n) * 60) }
            return e
        }
        let nuevo = Dia(fecha: f ?? dia.fecha, elementos: vestidos, bloques: bloques)
        if nuevo != dia { withAnimation(curva) { dia = nuevo; planificador.actualizar(nuevo) } }
        contar()
    }

    private func contar() { if Calendar.current.isDateInToday(dia.fecha) { quedan = dia.pendientes(ahora: .now) } }

    /// Se completa igual desde Hoy que desde Recordatorios.
    func completar(_ e: Elemento) {
        let nuevo = recordatorios.completar(e)
        leido = leido.map { $0.id == nuevo.id ? nuevo : $0 }
        armar(.vivo)
    }

    /// Bajar en la barra lateral trae el contenido desde abajo; subir, desde arriba.
    func ir(a nueva: Seccion) {
        guard nueva != seccion else { return }
        let orden = Seccion.allCases
        if seccion == .calendario { agenda.cerrarFicha() }
        if seccion == .recordatorios { recordatorios.guardarYa() }
        sentidoSeccion = orden.firstIndex(of: nueva)! > orden.firstIndex(of: seccion)! ? 1 : -1
        llegadas[nueva] = (abs(llegadas[nueva] ?? 0) + 1) * sentidoSeccion
        seccion = nueva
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

    func usarCuenta() {
        let u = cuenta.sesion?.usuario
        periodos.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.anexos.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.apartados.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
        recordatorios.filtros.usar(usuario: u, nube: u.map { Nube(cuenta: cuenta, usuario: $0) })
    }
    func sincronizar() {
        periodos.sincronizar()
        recordatorios.anexos.sincronizar(); recordatorios.apartados.sincronizar(); recordatorios.filtros.sincronizar()
    }

    // MARK: Crear y buscar

    func abrir(_ c: Comando) {
        guard permisos.completos || fuente !== mac else { return }
        agenda.cerrarFicha()
        recordatorios.guardarYa()
        nacimiento.olvidar()
        comando = c
    }
    func cerrarComando() { comando = nil }

    /// Crea y cierra el panel, que vuela hasta lo que acaba de nacer. Si no está a la vista, lo dice y ofrece ir.
    /// Devuelve qué ha fallado, si algo falla.
    func crear(_ e: Elemento, etiquetas: [String] = [], alarma: Bool = false) async -> String? {
        nacimiento.olvidar()
        let hecho: Elemento
        do {
            hecho = e.tipo == .recordatorio ? try recordatorios.crear(e, etiquetas: etiquetas, alarma: alarma) : try agenda.crear(e)
        } catch { return error.localizedDescription }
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
