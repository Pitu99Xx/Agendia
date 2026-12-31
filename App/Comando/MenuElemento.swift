import Nucleo
import SwiftUI

extension Elemento {
    /// Lo que se repite o tiene invitados no se convierte: se perdería parte por el camino.
    var convertible: Bool { modificable && tipo != .bloque && !repetido && !conInvitados && repeticion.ritmo == .nunca && !hecho }
}

/// El menú del botón derecho, igual en Hoy y en el calendario.
struct MenuElemento: View {
    let modelo: Modelo
    let e: Elemento

    var body: some View {
        if e.tipo == .recordatorio {
            Button(e.hecho ? "Marcar como pendiente" : "Completar") { modelo.completar(e) }
            if !e.hecho { MenuPosponer(recordatorios: modelo.recordatorios, e: e) }
            Divider()
            if e.convertible { Button("Convertir en evento") { modelo.convertir(e) } }
            Button("Ver en Recordatorios") { modelo.ensenar(e) }
        } else {
            if let u = e.videollamada { Button("Unirse a la videollamada") { NSWorkspace.shared.open(u) }; Divider() }
            if modelo.seccion != .calendario { Button("Ver en el calendario") { modelo.ensenar(e) } }
            if e.tipo == .evento {
                Menu("Copiar en") {
                    ForEach(Cuentas.agrupar(modelo.agenda.editables.filter { $0.id != e.coleccion.id })) { k in
                        Section(k.nombre) { ForEach(k.colecciones) { c in Button(c.nombreVisible) { modelo.copiar(e, a: c) } } }
                    }
                }
            }
            if e.convertible { Button("Convertir en recordatorio") { modelo.convertir(e) } }
            if modelo.seccion == .calendario, e.modificable { Divider(); Button("Eliminar", role: .destructive) { modelo.agenda.eliminar(e) } }
        }
    }
}

struct MenuPosponer: View {
    let recordatorios: Recordatorios
    let e: Elemento
    var conDias = true

    var body: some View {
        let cal = Calendar.current, hoy = cal.startOfDay(for: .now)
        Menu("Posponer") {
            Button("15 minutos") { recordatorios.posponer(e) { $0.pospuesto(15, ahora: .now) } }
            Button("4 horas") { recordatorios.posponer(e) { $0.pospuesto(240, ahora: .now) } }
            if conDias {
                Divider()
                ForEach([("Mañana", 1), ("Dentro de una semana", 7)], id: \.1) { nombre, n in
                    Button(nombre) { recordatorios.posponer(e) { var x = $0; x.pasar(al: cal.date(byAdding: .day, value: n, to: hoy)!); return x } }
                }
            }
        }
    }
}

/// El evento que hay bajo el ratón. Va aparte para no volver a pintar el calendario cada vez que cambia.
@MainActor @Observable final class Bajo { var e: Elemento? }

struct MenuBajo: View {
    let modelo: Modelo
    let bajo: Bajo

    var body: some View {
        if let e = bajo.e { MenuElemento(modelo: modelo, e: e) } else { Button("Crear") { modelo.abrir(.crear("")) } }
    }
}
