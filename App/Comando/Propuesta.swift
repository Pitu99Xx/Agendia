import Foundation
import Nucleo

/// Lo que se crearía con lo escrito. Rellena lo que no se ha dicho: un evento necesita día y hora; un recordatorio, no.
struct Propuesta {
    var e: Elemento?
    var coleccion: Coleccion?
    /// Lo que se da por hecho, para enseñarlo.
    var supuesto: String?
    /// Lo supuesto se puede cambiar por la otra opción.
    var cambia = false

    /// `otra` elige todo el día en un evento sin hora, o lo contrario de `paraHoy` en un recordatorio sin día.
    init(_ f: Frase, tipo: Elemento.Tipo, en c: Coleccion?, otra: Bool, paraHoy: Bool, lugar: String = "", notas: String = "", aviso: Int?? = nil) {
        guard let c else { return }
        let cal = Calendar.current, ahora = Date.now, hoy = cal.startOfDay(for: ahora)
        coleccion = c
        var e = Elemento(id: "", tipo: tipo, titulo: f.titulo, coleccion: c)
        e.prioridad = f.prioridad
        // Una hora que ya ha pasado es la de mañana.
        let paso = f.inicio(cal, siNoHayDia: hoy).map { $0 < ahora } ?? false
        let dia = f.dia ?? (f.empieza != nil && paso ? cal.date(byAdding: .day, value: 1, to: hoy)! : hoy)
        func poner(_ m: Int) -> Date { cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: dia) ?? dia }
        func nombre(_ d: Date) -> String { Cuando.texto(d, conHora: false, ahora: ahora) }
        if tipo == .evento {
            cambia = f.empieza == nil
            if f.empieza == nil, otra {
                e.sinHora = true; e.inicio = dia; e.fin = dia
            } else {
                let sola = cal.isDateInToday(dia) ? min(max(660, (cal.component(.hour, from: ahora) + 1) * 60), 1380) : 660, a = f.empieza ?? sola
                e.inicio = poner(a); e.fin = poner(f.termina ?? min(a + 60, 1439)); e.zona = TimeZone.current.identifier
            }
            let texto = [f.dia == nil ? nombre(dia) : nil, f.empieza != nil ? nil : otra ? "Todo el día" : "\(e.inicio!.hora) – \(e.fin!.hora)"].compactMap { $0 }
            supuesto = texto.isEmpty ? nil : texto.joined(separator: ", ")
            let lugar = lugar.trimmingCharacters(in: .whitespaces)
            e.lugar = lugar.isEmpty ? nil : lugar
            (e.notas, e.enlace) = Notas.separar(notas, antes: nil)
        } else {
            let sinDia = f.dia == nil && f.empieza == nil && f.ritmo == .nunca, paraHoy = paraHoy != otra
            e.sinHora = f.empieza == nil
            e.inicio = sinDia && !paraHoy ? nil : f.empieza.map(poner) ?? dia
            cambia = sinDia
            supuesto = f.dia != nil ? nil : sinDia ? (paraHoy ? "Hoy" : "Sin fecha") : nombre(dia)
            // Todo va a las notas: Recordatorios no enseña el campo URL de otras apps.
            e.notas = notas.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notas
        }
        e.repeticion = Repeticion(f.ritmo)
        let suyo: Int? = e.inicio == nil || e.sinHora ? nil : tipo == .evento ? 10 : 0
        e.avisos = [aviso ?? suyo].compactMap { $0 }
        self.e = e
    }
}
