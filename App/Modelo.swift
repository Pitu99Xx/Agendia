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
    /// La sección que se ve. Va un paso por detrás de `seccion` para conocer antes la dirección.
    private(set) var vista = Seccion.hoy
    private(set) var sentidoSeccion = 1
    var fecha = Calendar.current.startOfDay(for: .now) {
        didSet { if fecha != oldValue { sentidoDia = fecha > oldValue ? 1 : -1 } }
    }
    private(set) var sentidoDia = 1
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
        withAnimation(.suave) { dia = Dia(fecha: pedida, elementos: elementos) }
    }

    /// Bajar en la barra lateral trae el contenido desde abajo; subir, desde arriba.
    func cambiarSeccion() async {
        guard let seccion, seccion != vista else { return }
        let orden = Seccion.allCases
        sentidoSeccion = orden.firstIndex(of: seccion)! > orden.firstIndex(of: vista)! ? 1 : -1
        await Task.yield()
        withAnimation(.suave) { vista = seccion }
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
