import AppKit
import Foundation
import Nucleo
import Observation
import SwiftUI

/// Un mensaje breve al pie, con un botón si se puede volver atrás.
struct Aviso: Identifiable { let id = UUID(); var texto: String; var deshacer: (@MainActor () throws -> Void)?; var boton = "Deshacer" }

/// Lo que se ve en Calendario y todo lo que lo cambia. No sabe de qué servicio vienen los eventos.
@MainActor @Observable
final class Agenda {
    enum Modo: String, CaseIterable { case dia = "Día", semana = "Semana", mes = "Mes", ano = "Año" }

    struct Pregunta: Identifiable {
        struct Opcion: Identifiable { let id = UUID(); var texto: String; var destruye = false; var accion: @MainActor () -> Void }
        let id = UUID()
        var titulo: String
        var detalle: String
        var opciones: [Opcion]
    }

    static let idBorrador = "borrador"

    private let fuente: any FuenteAgenda
    private(set) var camara: Camara
    /// Desde dónde está colocado cada evento. Al pasar de semana o de mes no se recoloca ninguno: se corre la
    /// hoja entera y, al llegar, se vuelve a colocar todo sin que se note.
    private(set) var ancla: Camara
    /// Lo que se ha corrido la hoja, en días y en semanas.
    private(set) var corrido = CGSize.zero
    /// El año solo existe mientras se ve o está yéndose.
    private(set) var conAno = false
    private(set) var rejilla: Rejilla
    /// Días que asoman mientras se desplaza con el trackpad, antes de soltar.
    private(set) var asomo = 0
    /// Cambia cuando se salta lejos: en vez de recorrerlo todo, entra una hoja nueva.
    private(set) var hoja = 0
    @ObservationIgnored let desliz = Desliz()
    /// Desplazamiento vertical del día por horas.
    @ObservationIgnored private(set) var altura = 8 * Medidas.hora
    /// El que había al pasar al mes: sus semanas se pintan a partir de ahí.
    private(set) var alturaMes = 8 * Medidas.hora
    /// Pide a la vista que se desplace hasta una hora.
    private(set) var subirA = (veces: 0, y: 0.0)
    @ObservationIgnored private var destino: Camara?
    @ObservationIgnored private var rango: ClosedRange<Int>
    private(set) var calendarios: [Coleccion] = []
    /// 1 si se avanza, -1 si se retrocede: decide por qué lado entra lo nuevo.
    private(set) var sentido = 1
    /// El evento que se está pintando o editando, antes de guardarlo.
    private(set) var borrador: Elemento?
    private(set) var original: Elemento?
    var edicion: Elemento?
    /// El último contenido de la ficha, para que no se vacíe mientras se recoge.
    private(set) var fantasma: Elemento?
    private(set) var ficha: String?
    var pregunta: Pregunta?
    /// Cambia al pulsar Esc, para lo que se cierra y no es la ficha de un evento.
    private(set) var cierra = 0
    func escapar() { edicion == nil ? (cierra += 1) : terminarFicha() }
    /// Para que Hoy se entere de lo que se cambia aquí.
    @ObservationIgnored var alCambiar: () -> Void = {}
    private(set) var aviso: Aviso?
    private var ultimo: Aviso?
    private var elementos: [Elemento] = []
    private(set) var seleccion: (elemento: Elemento, pieza: String)?
    private(set) var ocultos = Set(UserDefaults.standard.stringArray(forKey: "calendariosOcultos") ?? []) {
        didSet { UserDefaults.standard.set(Array(ocultos), forKey: "calendariosOcultos") }
    }

    var puedeDeshacer: Bool { ultimo?.deshacer != nil }
    var editables: [Coleccion] { calendarios.filter(\.editable) }
    /// Los que más se usan al crear, el último primero.
    var recientes: [Coleccion] {
        (UserDefaults.standard.stringArray(forKey: "calendariosUsados") ?? []).compactMap { id in editables.first { $0.id == id } }
    }

    init(fuente: any FuenteAgenda) {
        self.fuente = fuente
        let hoy = Almanaque.hoy
        let c = Camara(modo: .semana, elegido: hoy, primero: Almanaque.actual.comienzoSemana(hoy))
        camara = c; ancla = c; rango = c.rango
        rejilla = Rejilla(dias: c.rango, elementos: [])
        desliz.agenda = self
    }

    // MARK: Moverse

    func recargar() {
        calendarios = fuente.colecciones().filter { $0.tipo == .calendario }
        elementos = fuente.eventos(desde: Almanaque.actual.fecha(rango.lowerBound), hasta: Almanaque.actual.fecha(rango.upperBound + 1)).filter { !ocultos.contains($0.coleccion.id) }.sinRepetidos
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
    /// Todos los de una cuenta a la vez.
    func alternar(_ c: Cuentas) {
        let ids = Set(c.colecciones.map(\.id))
        if ids.isSubset(of: ocultos) { ocultos.subtract(ids) } else { ocultos.formUnion(ids) }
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

    /// Mueve la cámara. Antes de animar se cargan los días de salida y los de llegada, para que los eventos
    /// ya estén en su sitio de partida y solo tengan que deslizarse.
    private func mirar(_ nueva: Camara) {
        let pedida = destino ?? camara
        guard nueva != pedida else { return }
        cerrarFicha()
        if nueva.elegido != pedida.elegido { soltar() }
        let punto = { (c: Camara) in c.modo == .semana && nueva.modo == pedida.modo ? c.primero : c.elegido }
        sentido = punto(nueva) >= punto(pedida) ? 1 : -1
        destino = nueva
        let antes = camara
        if antes.lienzo != .mes, alturaMes != altura { alturaMes = altura }
        // Detrás del año, el mes cambia sin que se vea: así crece desde su propia casilla.
        if antes.modo == .ano, nueva.modo != .ano { camara.elegido = nueva.elegido; ancla.elegido = nueva.elegido }
        if nueva.modo == .ano { conAno = true }
        let lejos = nueva.modo != .ano && antes.modo != .ano && Self.lejos(antes, nueva)
        let corre = !lejos && antes.modo == nueva.modo && nueva.modo != .ano && (nueva.modo != .mes || nueva.mes.filas == ancla.mes.filas)
        if corre {
            rango = ancla.rango.unido(antes.rango).unido(nueva.rango)
            recargar()
        } else if !lejos, antes.modo != nueva.modo {
            // Al cambiar de vista solo viaja lo que se ve; lo demás aparece directamente en su sitio.
            rango = ancla.visibles
            recargar()
        }
        Task {
            await Task.yield()
            guard destino == nueva else { return }
            destino = nil
            withAnimation(.amplio) {
                camara = nueva
                if corre {
                    corrido = nueva.modo == .mes ? CGSize(width: 0, height: (nueva.mes.inicio - ancla.mes.inicio) / 7)
                        : CGSize(width: nueva.modo == .dia ? nueva.elegido - ancla.elegido : nueva.primero - ancla.primero, height: 0)
                } else {
                    ancla = nueva; corrido = .zero
                }
                desliz.centrar()
                if lejos { hoja += 1 }
                if !corre { rango = nueva.rango; recargar() }
            } completion: { [self] in
                guard camara == nueva, destino == nil else { return }
                asentar()
            }
        }
    }

    /// Coloca cada cosa en su sitio definitivo. En pantalla no se mueve nada.
    func asentar() {
        sinAnimar {
            ancla = camara; corrido = .zero
            conAno = camara.modo == .ano
            rango = camara.rango
            recargar()
        }
    }

    private func sinAnimar(_ accion: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, accion)
    }

    /// De dónde se parte: si se estaba desplazando, el día más cercano.
    private var salida: Camara {
        desliz.anular()
        return destino ?? camara
    }

    private static func lejos(_ a: Camara, _ b: Camara) -> Bool {
        let x = a.visibles, y = b.visibles
        return max(y.lowerBound - x.upperBound, x.lowerBound - y.upperBound) > (a.lienzo == .mes || b.lienzo == .mes ? 14 : 10)
    }

    func ir(a dia: Int) {
        var c = salida
        c.elegido = dia
        if c.modo == .semana, dia != camara.elegido || !(c.primero...(c.primero + 6)).contains(dia) || dia == Almanaque.hoy { c.primero = Almanaque.actual.comienzoSemana(dia) }
        mirar(c)
    }

    func avanzar(_ n: Int) {
        let alm = Almanaque.actual
        var c = salida
        switch c.modo {
        case .dia: c.elegido += n
        case .semana:
            // Si la semana no empezaba en lunes, la flecha la endereza.
            let lunes = alm.comienzoSemana(c.primero), nuevo = lunes + (lunes != c.primero && n < 0 ? n + 1 : n) * 7
            c.elegido += nuevo - c.primero
            c.elegido = min(max(c.elegido, nuevo), nuevo + 6)
            c.primero = nuevo
        case .mes, .ano:
            let hoy = Almanaque.hoy, primero = alm.sumar(meses: c.modo == .ano ? n * 12 : n, a: c.mes.primero), mes = alm.mes(de: primero)
            c.elegido = mes.dias.contains(hoy) ? hoy : primero
        }
        mirar(c)
    }

    func ver(_ modo: Modo) {
        var c = salida
        c.modo = modo
        if modo == .semana, !(c.primero...(c.primero + 6)).contains(c.elegido) { c.primero = Almanaque.actual.comienzoSemana(c.elegido) }
        mirar(c)
    }

    func abrir(_ dia: Int, en modo: Modo) {
        var c = salida
        c.elegido = dia; c.modo = modo
        mirar(c)
    }

    // MARK: Desplazar

    func anotar(altura y: Double) {
        altura = y
        // Mientras el mes se encoge hacia el año, la medida tiembla: no cuenta.
        if camara.modo == .mes, abs(alturaMes - y) > 0.5 { alturaMes = y }
    }

    /// Si la hoja aún se estaba corriendo, se da por llegada.
    func empezarADesplazar() { if ancla != camara || corrido != .zero { asentar() } }

    func asomar(dias: Int) { if asomo != dias { asomo = dias } }

    /// Mientras se desplaza, el origen salta unos días y se cargan los que faltan. En pantalla no cambia nada.
    func recolocar(dias: Int) {
        asomo -= dias
        camara.elegido += dias
        camara.primero += dias
        asentar()
    }

    private func pintar() { rejilla = Rejilla(dias: rango, elementos: elementos + [borrador].compactMap { $0 }) }

    // MARK: Crear

    func pintarBorrador(_ hueco: (inicio: Date, fin: Date)) {
        if borrador == nil {
            cerrarFicha()
            guard let c = calendarioPropuesto else {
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

    /// En el mes no hay horas: el evento nace a las 9:00 y se ajusta en la ficha.
    func crear(en dia: Int) {
        pintarBorrador(rejilla.hueco(dia: dia, de: 540, a: 600))
        terminarBorrador()
    }

    func terminarBorrador() {
        guard let borrador else { return }
        edicion = borrador
        ficha = rejilla.piezas.first { $0.elemento.id == Self.idBorrador }?.id
    }

    // MARK: Ficha

    /// Desde Hoy se abre sin elegirlo: allí no hay nada que señalar en el calendario.
    func abrirFicha(_ e: Elemento, en id: String, eligiendo: Bool = true) {
        guard e.id != Self.idBorrador else { return }
        cerrarFicha()
        if eligiendo { seleccionar(e, en: id) }
        original = e
        edicion = e
        ficha = id
    }

    /// Una hora a medio escribir se anota al perder el cursor: hay que quitárselo antes de cerrar.
    func terminarFicha() {
        guard let v = NSApp.keyWindow, v.firstResponder is NSText else { return cerrarFicha() }
        let id = ficha
        v.makeFirstResponder(nil)
        trasPintar { [self] in if ficha == id { cerrarFicha() } }
    }

    /// Cerrar guarda. Un evento nuevo sin título se descarta.
    func cerrarFicha(descartar: Bool = false) {
        guard var e = edicion else { return }
        let antes = original
        fantasma = e
        ficha = nil; edicion = nil; original = nil
        e.titulo = e.titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        if e.lugar?.trimmingCharacters(in: .whitespaces).isEmpty == true { e.sitio = nil }
        if let antes {
            if e.titulo.isEmpty { e.titulo = antes.titulo }
            if !descartar { cambiar(antes, a: e) }
            return
        }
        borrador = nil
        guard !descartar, !e.titulo.isEmpty else { return withAnimation(.suave) { pintar() } }
        intentar { avisarDe(creado: try crear(e)) }
    }

    /// El calendario en el que nace un evento si no se dice otro: el último que se usó.
    var calendarioPropuesto: Coleccion? {
        let guardado = UserDefaults.standard.string(forKey: "calendario")
        return editables.first { $0.id == guardado } ?? fuente.calendarioHabitual ?? editables.first
    }

    func crear(_ e: Elemento) throws -> Elemento {
        let creado = try fuente.crear(e)
        UserDefaults.standard.set(e.coleccion.id, forKey: "calendario")
        let usados = (UserDefaults.standard.stringArray(forKey: "calendariosUsados") ?? []).filter { $0 != e.coleccion.id }
        UserDefaults.standard.set(Array(([e.coleccion.id] + usados).prefix(3)), forKey: "calendariosUsados")
        // Lo que se acaba de crear tiene que verse.
        ocultos.remove(e.coleccion.id)
        return creado
    }
    func avisarDe(creado e: Elemento) {
        avisar("Evento creado") { [fuente] in _ = try fuente.borrar(e, alcance: e.repetido ? .siguientes : .este) }
    }

    /// Lleva el calendario hasta el evento. En el mes y en el año no se ve bien: se pasa a la semana.
    func ensenar(_ e: Elemento) {
        guard let d = e.inicio else { return }
        ocultos.remove(e.coleccion.id)
        var c = salida
        c.elegido = Almanaque.actual.numero(d)
        if c.modo != .dia { c.modo = .semana }
        if !(c.primero...(c.primero + 6)).contains(c.elegido) { c.primero = Almanaque.actual.comienzoSemana(c.elegido) }
        if !e.sinHora { subirA = (subirA.veces + 1, max(0, (Calendar.current.dateComponents([.hour, .minute], from: d).hour.map(Double.init) ?? 8) - 2) * Medidas.hora) }
        mirar(c)
    }

    /// Los eventos de un año antes a un año después, para buscar. De cada serie, solo el siguiente.
    func paraBuscar() -> [Elemento] {
        let cal = Calendar.current, ahora = Date.now
        let todos = fuente.eventos(desde: cal.date(byAdding: .year, value: -1, to: ahora)!, hasta: cal.date(byAdding: .year, value: 1, to: ahora)!)
            .filter { !ocultos.contains($0.coleccion.id) && $0.inicio != nil }.sinRepetidos
        let vienen = todos.filter { ($0.fin ?? $0.inicio!) >= ahora }.sorted { $0.inicio! < $1.inicio! }
        var series = Set<Substring>()
        return (vienen + todos.filter { ($0.fin ?? $0.inicio!) < ahora }.sorted { $0.inicio! > $1.inicio! }).filter { !$0.repetido || series.insert($0.id.prefix { $0 != "|" }).inserted }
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
        alCambiar()
    }

    /// Un evento que reaparece animado puede no recibir clics hasta que la vista se refresca:
    /// se refresca siempre al terminar.
    private func animar(_ curva: Animation, _ accion: () -> Void) {
        withAnimation(curva, accion) { [self] in recargar() }
    }

    // MARK: Avisos

    func avisar(_ texto: String, deshacer: (@MainActor () throws -> Void)? = nil) {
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
