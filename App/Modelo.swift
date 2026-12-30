import Foundation
import Nucleo
import Observation
import SwiftUI

enum Seccion: String, CaseIterable, Identifiable {
    case hoy = "Hoy", calendario = "Calendario", pruebas = "Pruebas"
    var id: Self { self }
    var icono: String {
        switch self { case .hoy: "sun.max"; case .calendario: "calendar"; case .pruebas: "checklist" }
    }
}

@MainActor @Observable
final class Modelo {
    let mac = FuenteMac()
    let cuenta = Cuenta()
    let agenda: Agenda
    var seccion: Seccion? = .hoy
    var fecha = Calendar.current.startOfDay(for: .now)
    private(set) var dia = Dia(fecha: .now, elementos: [])
    private(set) var listas: [Coleccion] = []
    private(set) var permisos = Permisos.actuales

    init() { agenda = Agenda(fuente: mac) }

    /// Se llama al abrir y cada vez que el Mac avisa de un cambio.
    func cargar() async {
        permisos = .actuales
        listas = mac.colecciones().filter { $0.tipo == .lista }
        withAnimation(.suave) { agenda.recargar() }
        let pedida = fecha
        let elementos = await mac.elementos(del: pedida)
        // Si mientras tanto se ha cambiado de día, esta respuesta ya no sirve.
        guard pedida == fecha else { return }
        dia = Dia(fecha: pedida, elementos: elementos)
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
