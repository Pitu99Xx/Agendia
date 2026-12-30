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

    var puedeDeshacer: Bool { ultimo?.deshacer != nil }
    var editables: [Coleccion] { calendarios.filter(\.editable) }

    init(fuente: any FuenteAgenda) {
        self.fuente = fuente
        rejilla = Rejilla(semanaDe: .now, elementos: [])
    }

    // MARK: Moverse

    func recargar() {
        calendarios = fuente.colecciones().filter { $0.tipo == .calendario }
        elementos = fuente.eventos(desde: rejilla.dias[0], hasta: rejilla.fin)
        pintar()
    }

    func ir(a fecha: Date) {
        let d = Calendar.current.startOfDay(for: fecha)
        guard d != elegido else { return }
        cerrarFicha()
        sentido = d > elegido ? 1 : -1
        let cambiaSemana = Rejilla.comienzo(de: d) != rejilla.dias[0]
        // La dirección tiene que estar puesta antes de que salga lo antiguo.
        Task {
            await Task.yield()
            withAnimation(.amplio) {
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
        intentar {
            let creado = try fuente.crear(e)
            avisar("Evento creado") { [fuente] in _ = try fuente.borrar(creado, alcance: .este) }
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
        preguntarSiHaceFalta(antes, verbo: "Cambiar", destruye: false) { [self] alcance in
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

    private func preguntarSiHaceFalta(_ e: Elemento, verbo: String, destruye: Bool, _ hacer: @escaping @MainActor (Alcance) -> Void) {
        guard e.repetido || e.conInvitados else { return hacer(.este) }
        var detalle: [String] = []
        if e.conInvitados { detalle.append("Tiene invitados y es posible que reciban un aviso.") }
        if destruye { detalle.append("No se podrá deshacer.") }
        let opciones: [Pregunta.Opcion] = e.repetido
            ? [.init(texto: "Solo este", destruye: destruye) { hacer(.este) }, .init(texto: "Este y los siguientes", destruye: destruye) { hacer(.siguientes) }]
            : [.init(texto: verbo, destruye: destruye) { hacer(.este) }]
        pregunta = Pregunta(titulo: e.repetido ? "«\(e.titulo)» se repite" : "¿\(verbo) «\(e.titulo)»?", detalle: detalle.joined(separator: " "), opciones: opciones)
    }

    /// Al cancelar una pregunta, todo vuelve a como está guardado.
    func cancelarPregunta() { withAnimation(.suave) { recargar() } }

    private func intentar(_ accion: () throws -> Void) {
        withAnimation(.suave) {
            do { try accion() } catch { avisar(error.localizedDescription) }
            recargar()
        }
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
