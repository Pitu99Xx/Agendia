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
    @ObservationIgnored private let fuente: any FuenteAgenda & FuenteRecordatorios
    @ObservationIgnored let deslizDias = DeslizDias()
    private(set) var seccion = Seccion.hoy
    /// 1 al bajar en la barra lateral, -1 al subir: decide de dónde viene el contenido.
    private(set) var sentidoSeccion = 1
    /// Cuántas veces se ha entrado en cada sección, con el signo de la última dirección.
    private(set) var llegadas: [Seccion: Int] = [:]
    private(set) var fecha = Calendar.current.startOfDay(for: .now)
    /// El día al que se va, mientras no se ha pintado: dos pasos seguidos cuentan como dos.
    @ObservationIgnored private var pedida: Date?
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
        let nuevo = Dia(fecha: pedida, elementos: elementos)
        if nuevo != dia { withAnimation(.suave) { dia = nuevo } }
        contar()
    }

    private func contar() { if Calendar.current.isDateInToday(dia.fecha) { quedan = dia.pendientes(ahora: .now) } }

    /// Se completa igual desde Hoy que desde Recordatorios.
    func completar(_ e: Elemento) {
        let nuevo = recordatorios.completar(e)
        withAnimation(.vivo) { dia = dia.cambiando(nuevo) }
        contar()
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
