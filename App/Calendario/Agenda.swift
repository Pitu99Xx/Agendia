import Foundation
import Nucleo
import Observation
import SwiftUI

/// Lo que se ve en Calendario y todo lo que lo cambia. No sabe de qué servicio vienen los eventos.
@MainActor @Observable
final class Agenda {
    enum Modo: String, CaseIterable { case dia = "Día", semana = "Semana" }

    struct Pregunta: Identifiable {
        struct Opcion: Identifiable { let id = UUID(); var texto: String; var destruye = false; var accion: @MainActor () -> Void }
        let id = UUID()
        var titulo: String
        var detalle: String
        var opciones: [Opcion]
    }

    struct Aviso: Identifiable { let id = UUID(); var texto: String; var deshacer: (@MainActor () throws -> Void)? }

    static let idBorrador = "borrador"

    private let fuente: any FuenteAgenda
    var modo = Modo.semana
    private(set) var elegido = Calendar.current.startOfDay(for: .now)
    private(set) var rejilla: Rejilla
    private(set) var calendarios: [Coleccion] = []
    /// 1 si se avanza, -1 si se retrocede: decide por qué lado entra lo nuevo.
    private(set) var sentido = 1
    /// El evento que se está pintando o editando, antes de guardarlo.
    private(set) var borrador: Elemento?
    private(set) var original: Elemento?
    var edicion: Elemento?
    private(set) var ficha: Pieza.ID?
    var pregunta: Pregunta?
    private(set) var aviso: Aviso?
    private var ultimo: Aviso?
    private var elementos: [Elemento] = []
    private(set) var seleccion: (elemento: Elemento, pieza: String)?
    private(set) var ocultos = Set(UserDefaults.standard.stringArray(forKey: "calendariosOcultos") ?? []) {
        didSet { UserDefaults.standard.set(Array(ocultos), forKey: "calendariosOcultos") }
    }

    var puedeDeshacer: Bool { ultimo?.deshacer != nil }
    var editables: [Coleccion] { calendarios.filter(\.editable) }

    init(fuente: any FuenteAgenda) {
        self.fuente = fuente
        rejilla = Rejilla(semanaDe: .now, elementos: [])
    }

    // MARK: Moverse

    func recargar() {
        calendarios = fuente.colecciones().filter { $0.tipo == .calendario }
        elementos = fuente.eventos(desde: rejilla.dias[0], hasta: rejilla.fin).filter { !ocultos.contains($0.coleccion.id) }
        if let s = seleccion {
            let vivo = elementos.first { $0.id == s.elemento.id }
            seleccion = vivo.map { ($0, s.pieza) }
        }
        pintar()
    }

    func refrescar() { animar(.suave) { recargar() } }

    // MARK: Calendarios

    func alternar(_ c: Coleccion) {
        if ocultos.remove(c.id) == nil { ocultos.insert(c.id) }
        animar(.vivo) { recargar() }
    }
    func mostrarSolo(_ c: Coleccion) { ocultos = Set(calendarios.map(\.id)).subtracting([c.id]); animar(.vivo) { recargar() } }
    func mostrarTodos() { ocultos = []; animar(.vivo) { recargar() } }

    func colorear(_ c: Coleccion, _ tinte: Tinte) {
        intentar {
            try fuente.colorear(c, tinte)
            avisar("Color cambiado") { [fuente] in try fuente.colorear(c, c.tinte) }
        }
    }

    // MARK: Selección

    func seleccionar(_ e: Elemento, en pieza: String) {
        guard e.id != Self.idBorrador else { return }
        withAnimation(.vivo) { seleccion = (e, pieza) }
    }
    func soltar() { if seleccion != nil { withAnimation(.vivo) { seleccion = nil } } }

    func eliminarSeleccion() {
        guard let e = seleccion?.elemento else { return }
        guard e.modificable else { return avisar("Este evento es de solo lectura.") }
        eliminar(e)
    }
    func abrirSeleccion() { if let s = seleccion { abrirFicha(s.elemento, en: s.pieza) } }

    func ir(a fecha: Date) {
        let d = Calendar.current.startOfDay(for: fecha)
        guard d != elegido else { return }
        cerrarFicha()
        soltar()
        sentido = d > elegido ? 1 : -1
        let cambiaSemana = Rejilla.comienzo(de: d) != rejilla.dias[0]
        // La dirección tiene que estar puesta antes de que salga lo antiguo.
        Task {
            await Task.yield()
            animar(.amplio) {
                elegido = d
                if cambiaSemana {
                    rejilla = Rejilla(semanaDe: d, elementos: [])
                    recargar()
                }
            }
        }
    }

    func avanzar(_ n: Int) { ir(a: Calendar.current.date(byAdding: .day, value: modo == .dia ? n : n * 7, to: elegido)!) }

    func abrirDia(_ d: Date) {
        ir(a: d)
        withAnimation(.amplio) { modo = .dia }
    }

    private func pintar() { rejilla = Rejilla(semanaDe: rejilla.dias[0], elementos: elementos + [borrador].compactMap { $0 }) }

    // MARK: Crear

    func pintarBorrador(_ hueco: (inicio: Date, fin: Date)) {
        if borrador == nil {
            cerrarFicha()
            let guardado = UserDefaults.standard.string(forKey: "calendario")
            guard let c = editables.first(where: { $0.id == guardado }) ?? fuente.calendarioHabitual ?? editables.first else {
                return avisar("No hay ningún calendario en el que se pueda escribir.")
            }
            borrador = Elemento(id: Self.idBorrador, tipo: .evento, titulo: "", coleccion: c)
            borrador?.zona = TimeZone.current.identifier
            soltar()
        }
        borrador?.inicio = hueco.inicio
        borrador?.fin = hueco.fin
        pintar()
    }

    func terminarBorrador() {
        guard let borrador else { return }
        edicion = borrador
        ficha = rejilla.piezas.first { $0.elemento.id == Self.idBorrador }?.id
    }

    // MARK: Ficha

    func abrirFicha(_ e: Elemento, en id: String) {
        guard e.id != Self.idBorrador else { return }
        cerrarFicha()
        seleccionar(e, en: id)
        original = e
        edicion = e
        ficha = id
    }

    /// Cerrar guarda. Un evento nuevo sin título se descarta.
    func cerrarFicha(descartar: Bool = false) {
        guard var e = edicion else { return }
        let antes = original
        ficha = nil; edicion = nil; original = nil
        e.titulo = e.titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        if e.lugar?.trimmingCharacters(in: .whitespaces).isEmpty == true { e.lugar = nil }
        if let antes {
            if e.titulo.isEmpty { e.titulo = antes.titulo }
            if !descartar { cambiar(antes, a: e) }
            return
        }
        borrador = nil
        guard !descartar, !e.titulo.isEmpty else { return withAnimation(.suave) { pintar() } }
        UserDefaults.standard.set(e.coleccion.id, forKey: "calendario")
        // Lo que se acaba de crear tiene que verse.
        ocultos.remove(e.coleccion.id)
        intentar {
            let creado = try fuente.crear(e)
            avisar("Evento creado") { [fuente] in _ = try fuente.borrar(creado, alcance: creado.repetido ? .siguientes : .este) }
        }
    }

    // MARK: Cambiar y borrar

    func cambiar(_ antes: Elemento, a nuevo: Elemento) {
        guard antes != nuevo else { return }
        guard antes.modificable else { return avisar("Este evento es de solo lectura.") }
        // Se enseña ya en su sitio; si se cancela o falla, vuelve.
        withAnimation(.suave) {
            elementos = elementos.map { $0.id == antes.id ? nuevo : $0 }
            pintar()
        }
        preguntarSiHaceFalta(antes, verbo: "Cambiar", destruye: false, soloSerie: antes.repetido && antes.repeticion != nuevo.repeticion) { [self] alcance in
            intentar {
                let hecho = try fuente.guardar(nuevo, original: antes, alcance: alcance)
                let texto = antes.inicio == nuevo.inicio && antes.fin != nuevo.fin ? "Duración cambiada" : antes.inicio != nuevo.inicio ? "Evento movido" : "Evento cambiado"
                guard alcance == .este else { return avisar("Serie cambiada") }
                avisar(texto) { [fuente] in
                    var vuelta = antes
                    vuelta.id = hecho.id
                    _ = try fuente.guardar(vuelta, original: hecho, alcance: .este)
                }
            }
        }
    }

    func eliminar(_ e: Elemento) {
        cerrarFicha(descartar: true)
        guard e.id != Self.idBorrador else { return }
        preguntarSiHaceFalta(e, verbo: "Eliminar", destruye: true) { [self] alcance in
            intentar { avisar("Evento eliminado", deshacer: try fuente.borrar(e, alcance: alcance)) }
        }
    }

    private func preguntarSiHaceFalta(_ e: Elemento, verbo: String, destruye: Bool, soloSerie: Bool = false, _ hacer: @escaping @MainActor (Alcance) -> Void) {
        guard e.repetido || e.conInvitados else { return hacer(.este) }
        var detalle: [String] = []
        if e.conInvitados { detalle.append("Tiene invitados y es posible que reciban un aviso.") }
        if destruye { detalle.append("No se podrá deshacer.") } else if e.repetido { detalle.append("El cambio en «este y los siguientes» no se podrá deshacer.") }
        let serie = Pregunta.Opcion(texto: "Este y los siguientes", destruye: destruye) { hacer(.siguientes) }
        let opciones: [Pregunta.Opcion] = e.repetido
            ? (soloSerie ? [] : [.init(texto: "Solo este", destruye: destruye) { hacer(.este) }]) + [serie]
            : [.init(texto: verbo, destruye: destruye) { hacer(.este) }]
        pregunta = Pregunta(titulo: e.repetido ? "«\(e.titulo)» se repite" : "¿\(verbo) «\(e.titulo)»?", detalle: detalle.joined(separator: " "), opciones: opciones)
    }

    /// Al cancelar una pregunta, todo vuelve a como está guardado.
    func cancelarPregunta() { refrescar() }

    private func intentar(_ accion: () throws -> Void) {
        animar(.suave) {
            do { try accion() } catch { avisar(error.localizedDescription) }
            recargar()
        }
    }

    /// Un evento que reaparece animado puede no recibir clics hasta que la vista se refresca:
    /// se refresca siempre al terminar.
    private func animar(_ curva: Animation, _ accion: () -> Void) {
        withAnimation(curva, accion) { [self] in recargar() }
    }

    // MARK: Avisos

    private func avisar(_ texto: String, deshacer: (@MainActor () throws -> Void)? = nil) {
        let a = Aviso(texto: texto, deshacer: deshacer)
        withAnimation(.suave) { aviso = a }
        ultimo = a
        Task {
            try? await Task.sleep(for: .seconds(5))
            if aviso?.id == a.id { withAnimation(.suave) { aviso = nil } }
        }
    }

    func deshacer() {
        guard let accion = ultimo?.deshacer else { return }
        ultimo = nil
        aviso = nil
        intentar { try accion() }
    }
}
