import AppKit
import Nucleo
import Observation
import SwiftUI

/// Las páginas de notas: cuáles hay, la que está abierta y todo lo que la cambia.
@MainActor @Observable
final class Cuaderno {
    enum Campo: Hashable {
        case titulo, bloque(UUID), celda(UUID, Tabla.Sitio)
        /// El bloque en el que está.
        var dueno: UUID? { switch self { case .titulo: nil; case .bloque(let id), .celda(let id, _): id } }
    }
    /// Dónde hay que poner el cursor. `vez` cambia con cada petición.
    struct Foco: Equatable {
        enum Punto: Equatable { case principio, final, en(Int), trozo(NSRange), linea(x: Double, arriba: Bool) }
        var campo: Campo
        var punto = Punto.final
        var vez = 0
    }
    /// El menú que sale al escribir «/».
    struct Insercion: Equatable {
        var bloque: UUID
        /// Dónde está la barra dentro del texto.
        var barra: Int
        var filtro = ""
        var indice = 0
        var sitio = CGPoint.zero
        var arriba = false
        var paso = Paso.menu
        enum Paso: Equatable { case menu, vinculo, pagina }
    }
    struct Hallazgo: Equatable { var campo: Campo; var sitio: NSRange }
    enum Muestra: String, CaseIterable { case todas = "Todas", vinculadas = "Vinculadas", sueltas = "Sueltas" }
    struct ParaHoy: Identifiable, Equatable { var nota: Nota; var elemento: Elemento; var id: UUID { nota.id } }

    let paginas = Paginas()
    let carpeta = Carpeta()
    /// Todas, con lo que se esté escribiendo en la abierta.
    private(set) var lista: [Nota] = []
    private(set) var ramas: [Rama] = []
    /// Las páginas que solo sirven para empezar otras. No salen con las demás.
    private(set) var plantillas: [Nota] = []
    private(set) var paraHoy: [ParaHoy] = []
    /// La abierta, con lo que se está escribiendo.
    private(set) var pagina: Nota?
    /// La última que se vio: al cerrarse se sigue viendo mientras se recoge.
    private(set) var ultima: Nota?
    /// La de antes, que se aparta mientras llega la nueva.
    private(set) var previa: Nota?
    /// Las páginas que son bases de datos.
    private(set) var bases: Set<UUID> = []
    /// Lo que se está eligiendo de una base: sus propiedades, un dato o los filtros.
    var panelBase: PanelBase?
    @ObservationIgnored var panelCerrado: (que: PanelBase.Que, cuando: Date)?
    /// Dónde está cada ficha en su base, y cómo es su título.
    @ObservationIgnored var huecos: [UUID: Hueco] = [:]
    /// La tarjeta de la que nace la página.
    private(set) var origen: CGRect?
    private(set) var foco: Foco?
    /// La última petición cumplida, cuándo se hizo la que falta y lo tecleado mientras tanto.
    @ObservationIgnored var atendido = 0
    @ObservationIgnored private var pedido = Date.distantPast
    @ObservationIgnored var cola: [NSEvent] = []
    /// Donde está el cursor.
    private(set) var activo: Campo?
    var insercion: Insercion?
    /// Se está eligiendo con qué vincular la página.
    var vinculando = false
    private(set) var elegidos: Set<UUID> = []
    private(set) var muestra = Muestra.todas
    /// Lo que hay en el Mac de cada vínculo.
    private(set) var vivos: [UUID: Elemento] = [:]
    private(set) var resueltos = false
    /// Lo que se busca dentro de la página.
    private(set) var busca: String?
    private(set) var halla = 0

    /// El menú de una fila o de una columna.
    var menuTabla: MenuTabla?
    /// Si lo que se borra de la nota se borra también de la carpeta.
    var preguntaBorrar: PreguntaBorrar?
    /// Hace falta la carpeta y no se ha elegido.
    var preguntaCarpeta = false
    /// Lo que se hará en cuanto la haya.
    @ObservationIgnored var luego: (() -> Void)?
    var vistaRapida: URL?
    /// Delante de qué bloque caería lo que se está arrastrando desde fuera.
    var hueco: Int?
    /// Lo que mide cada bloque, y dónde empieza el primero en la ventana.
    @ObservationIgnored var altos: [UUID: Double] = [:]
    @ObservationIgnored var techo = 0.0

    /// Dónde está cada tarjeta y cada fila de la portada.
    @ObservationIgnored var marcos: [UUID: CGRect] = [:]
    @ObservationIgnored var hoy: [Elemento] = [] { didSet { if hoy != oldValue { componer() } } }
    @ObservationIgnored var encontrar: (Vinculo) -> Elemento? = { _ in nil }
    @ObservationIgnored var externo: (Elemento) -> String? = { _ in nil }
    @ObservationIgnored var avisar: (Aviso) -> Void = { _ in }
    @ObservationIgnored private var nueva: UUID?
    /// Con qué ha nacido la nueva: si solo tiene eso, no deja rastro.
    @ObservationIgnored private var deNueva: [UUID: Dato] = [:]
    @ObservationIgnored private var guardado: Task<Void, Never>?
    @ObservationIgnored private var resolviendo: Task<Void, Never>?
    @ObservationIgnored private(set) var atras: [(nota: Nota, foco: Foco?)] = []
    @ObservationIgnored private var adelante: [(nota: Nota, foco: Foco?)] = []
    @ObservationIgnored private var racha: (campo: Campo, hora: Date)?
    @ObservationIgnored private var extremo: UUID?

    init() {
        paginas.alCambiar = { [weak self] in self?.alLeer() }
    }

    func usar(usuario: String?, nube: Nube<Nota>?) {
        // Lo de otra persona no se guarda en la cuenta de esta.
        guardado?.cancel(); pagina = nil; ultima = nil; previa = nil; nueva = nil; panelBase = nil; vivos = [:]
        paginas.usar(usuario: usuario, nube: nube)
    }

    func nota(_ id: UUID?) -> Nota? { id.flatMap { x in lista.first { $0.id == x } ?? plantillas.first { $0.id == x } } }
    var nombres: (UUID) -> String? { { [lista] id in lista.first { $0.id == id }?.nombre } }

    private func alLeer() {
        if let p = pagina, p.id != nueva {
            if let g = paginas.lista.first(where: { $0.id == p.id }) {
                // Ha cambiado en otro equipo y aquí no se ha tocado.
                if g.cambiada > p.cambiada, guardado == nil { pagina = conSitio(g); ultima = pagina }
            } else { cerrar(guardando: false) }
        }
        withAnimation(.suave) { componer() }
        resolver()
    }

    private func componer() {
        var t = paginas.lista
        if let p = pagina {
            if let i = t.firstIndex(where: { $0.id == p.id }) { t[i] = p } else { t.append(p) }
        }
        let p = t.filter(\.plantilla)
        if p != plantillas { plantillas = p }
        t.removeAll(where: \.plantilla)
        if t != lista { lista = t }
        let b = Set(t.filter { $0.base != nil }.map(\.id))
        if b != bases { bases = b }
        let r = Rama.visibles(t)
        if r != ramas { ramas = r }
        var ya = Set<UUID>()
        let h = hoy.flatMap { e in notas(de: e).map { ParaHoy(nota: $0, elemento: e) } }.filter { ya.insert($0.id).inserted }
        if h != paraHoy { paraHoy = h }
    }

    // MARK: Portada

    func ver(_ m: Muestra) { withAnimation(.suave) { muestra = m } }

    /// Las que no están ya arriba, la última tocada primero.
    var resto: [Nota] {
        let ya = muestra == .todas ? Set(paraHoy.map(\.id)) : []
        return lista.filter { n in
            guard !ya.contains(n.id) else { return false }
            // Las fichas están en su base.
            switch muestra { case .todas: return !esFicha(n); case .vinculadas: return !vinculosVivos(n).isEmpty; case .sueltas: return !esFicha(n) && n.base == nil && vinculosVivos(n).isEmpty }
        }
        .sorted { ($0.cambiada, $1.id.uuidString) > ($1.cambiada, $0.id.uuidString) }
    }

    // MARK: Abrir y cerrar

    /// Siempre tiene una línea en la que escribir.
    private func conSitio(_ n: Nota) -> Nota {
        var n = n
        if n.bloques.isEmpty { n.bloques = [Bloque()] }
        return n
    }

    /// Con `desde`, la página crece desde esa tarjeta.
    func abrir(_ id: UUID, desde: CGRect? = nil) {
        guard pagina?.id != id, let n = nota(id) else { return }
        soltarPagina()
        poner(n, desde)
    }

    private func poner(_ n: Nota, _ desde: CGRect?) {
        origen = desde; previa = ultima
        pagina = conSitio(n); ultima = pagina
        atras = []; adelante = []; racha = nil
        carpeta.mirar()
        withAnimation(.vivo) { componer() }
    }

    /// Lo escrito se guarda. Una página nueva en la que no se ha escrito nada no deja rastro.
    private func soltarPagina() {
        guard let p = pagina else { return }
        guardarYa()
        if sinEstrenar(p), !paginas.lista.contains(where: { $0.id == p.id }) { ultima = p }
        nueva = nil; insercion = nil; vinculando = false; menuTabla = nil; panelBase = nil; elegidos = []; busca = nil
        pagina = nil; activo = nil
    }

    func cerrar(guardando: Bool = true) {
        guard pagina != nil else { return }
        if guardando { soltarPagina() } else { guardado?.cancel(); guardado = nil; pagina = nil; nueva = nil; insercion = nil; vinculando = false; menuTabla = nil; panelBase = nil; elegidos = []; busca = nil }
        withAnimation(.vivo) { componer() }
    }

    /// La subpágina queda también como enlace al final de la que la contiene.
    @discardableResult func crear(en madre: UUID? = nil, titulo: String = "", vinculo: Vinculo? = nil, desde: CGRect? = nil, abriendo: Bool = true, plantilla: Bool = false, base: Base? = nil) -> UUID {
        let n = Nota(titulo: titulo, madre: madre, vinculos: [vinculo].compactMap { $0 }, plegada: base != nil, plantilla: plantilla, base: base)
        if let madre {
            enlazar(n.id, en: madre)
            desplegar(madre)
        }
        if abriendo { soltarPagina() }
        if madre != nil || vinculo != nil || !titulo.isEmpty { paginas.guardar(n) } else { nueva = n.id; deNueva = [:] }
        if abriendo {
            poner(n, desde)
            pedir(.titulo)
        }
        return n.id
    }

    private func sinEstrenar(_ p: Nota) -> Bool { p.id == nueva && p.vacia && p.datos == deNueva }

    // MARK: Fichas de una base

    func esFicha(_ n: Nota) -> Bool { n.madre.map(bases.contains) ?? false }
    /// La base de la que es ficha.
    func baseDe(_ n: Nota?) -> Nota? { n.flatMap { esFicha($0) ? nota($0.madre) : nil } }
    /// Con una ficha abierta, su base sigue debajo.
    var debajo: UUID? { baseDe(pagina)?.id }
    func fichas(de id: UUID) -> [Nota] { lista.filter { $0.madre == id } }

    func crearFicha(en id: UUID, opcion: UUID? = nil, dia: Int? = nil, desde: CGRect? = nil) {
        guard let b = nota(id)?.base else { return }
        let n = Nota(madre: id, datos: b.datosNuevos(opcion: opcion, dia: dia))
        soltarPagina()
        nueva = n.id; deNueva = n.datos
        poner(n, desde)
        pedir(.titulo)
    }

    /// Desde la base se cambian sus fichas sin abrirlas, y se deshace igual.
    func cambiar(ficha id: UUID, _ curva: Animation? = .vivo, _ f: (inout Nota) -> Void) {
        guard pagina?.id != id else { return cambiar(curva, f) }
        guard let antes = nota(id) else { return }
        var n = antes
        f(&n)
        guard n != antes else { return }
        n.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded())
        if pagina != nil { atras.append((antes, nil)); adelante = []; racha = nil; if atras.count > 200 { atras.removeFirst() } }
        paginas.guardar(n)
        rescatar(n)
    }
    /// Cómo se mira (la vista, los filtros, el orden) no se deshace ni cuenta como un cambio de la página.
    func cambiar(base id: UUID, mirando: Bool = false, _ curva: Animation? = .vivo, _ f: (inout Base) -> Void) {
        guard mirando else { return cambiar(ficha: id, curva) { n in if var b = n.base { f(&b); n.base = b } } }
        if pagina?.id == id {
            guard var b = pagina?.base else { return }
            f(&b)
            withAnimation(curva) { pagina?.base = b; ultima = pagina; componer() }
            guardarLuego()
        } else if var n = nota(id), var b = n.base { f(&b); n.base = b; paginas.guardar(n) }
    }

    private func enlazar(_ id: UUID, en madre: UUID) {
        // En una base ya se ve: es una ficha.
        guard nota(madre)?.base == nil else { return }
        if pagina?.id == madre {
            if pagina?.bloques.contains(where: { $0.pagina == id }) != true { cambiar { n in n = n.limpia; n.bloques.append(Bloque(.pagina, pagina: id)) } }
        } else if var m = nota(madre) {
            m.bloques.append(Bloque(.pagina, pagina: id)); m.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded())
            paginas.guardar(m)
        }
    }

    private func desplegar(_ id: UUID) { if let n = nota(id), n.plegada, n.base == nil { plegar(id) } }

    func plegar(_ id: UUID) {
        if pagina?.id == id { pagina?.plegada.toggle(); ultima = pagina }
        guard var n = paginas.lista.first(where: { $0.id == id }) else { return }
        n.plegada.toggle()
        paginas.guardar(n)
    }

    /// Dentro de otra página, o suelta.
    func mover(_ id: UUID, a madre: UUID?) {
        guard madre != id, madre.map({ !Rama.descendencia(id, en: lista).contains($0) }) ?? true else { return }
        if pagina?.id == id { pagina?.madre = madre; ultima = pagina }
        if var n = paginas.lista.first(where: { $0.id == id }) { n.madre = madre; paginas.guardar(n) }
        if let madre { enlazar(id, en: madre); desplegar(madre) }
    }

    /// Al irse a otra sección o abrir un panel: guarda y suelta el cursor, pero la página sigue abierta.
    func dejar() {
        guardarYa()
        insercion = nil; vinculando = false; menuTabla = nil; panelBase = nil
        if activo != nil { NSApp.keyWindow?.makeFirstResponder(nil) }
    }

    func eliminar(_ id: UUID) {
        guard let n = nota(id) else { return }
        guardarYa()
        let ids = Rama.descendencia(id, en: lista), suyas = paginas.lista.filter { ids.contains($0.id) }
        preguntar(suyas.flatMap(\.adjuntos), quedan: (lista + plantillas).filter { !ids.contains($0.id) }, nota: n.nombre) { [self] in eliminar(n, suyas, archivos: $0) }
    }

    private func eliminar(_ n: Nota, _ suyas: [Nota], archivos: [Adjunto]) {
        let ids = Set(suyas.map(\.id) + [n.id]), suya = baseDe(n)
        if let p = pagina, ids.contains(p.id) {
            cerrar(guardando: false)
            // De una ficha se vuelve a su base.
            if let suya, !ids.contains(suya.id) { poner(suya, nil) }
        }
        suyas.forEach { paginas.borrar($0) }
        guard !suyas.isEmpty else { return }
        let m = suyas.count - 1, que = n.base != nil ? ("ficha", "fichas") : ("subpágina", "subpáginas")
        avisar(Aviso(texto: m == 0 ? "«\(n.nombre)» eliminada" : "«\(n.nombre)» eliminada, con \(m) \(m == 1 ? que.0 : que.1)", deshacer: { [self] in suyas.forEach { paginas.guardar($0); rescatar($0) } }))
        tirar(archivos)
    }

    func duplicar(_ id: UUID) {
        guard let n = nota(id)?.limpia else { return }
        guardarYa()
        func copia(_ n: Nota, _ titulo: String, _ madre: UUID?) -> Nota { Nota(titulo: titulo, madre: madre, bloques: n.bloques.map { var b = $0; b.id = UUID(); return b }, plegada: n.plegada, base: n.base, datos: n.datos) }
        var nueva = copia(n, n.nombre + " (copia)", n.madre)
        // Una base se copia con sus fichas, y siguen en el mismo orden.
        if let b = n.base {
            let f = b.aMano(fichas(de: id)).map { copia($0, $0.titulo, nueva.id) }
            nueva.base?.puestos = f.map(\.id)
            f.forEach { paginas.guardar($0) }
        }
        paginas.guardar(nueva)
    }

    // MARK: Guardar

    private func guardarLuego() {
        guardado?.cancel()
        guardado = Task {
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { guardarYa() }
        }
    }

    func guardarYa() {
        guardado?.cancel(); guardado = nil
        guard let p = pagina, !sinEstrenar(p) else { return }
        let n = p.limpia
        var g = paginas.lista.first { $0.id == p.id }
        g?.cambiada = n.cambiada
        if g != n { paginas.guardar(n); nueva = nil }
        resolver()
    }

    // MARK: Cambiar

    /// Todo lo que cambia la página pasa por aquí. Lo que se teclea seguido en un sitio se deshace de una vez.
    func cambiar(tecleando campo: Campo? = nil, _ curva: Animation? = .vivo, _ f: (inout Nota) -> Void) {
        guard var n = pagina else { return }
        let antes = n
        f(&n)
        guard n != antes else { return }
        if campo == nil || racha?.campo != campo || (racha?.hora.timeIntervalSinceNow ?? -9) < -1.5 {
            atras.append((antes, activo.map { Foco(campo: $0) }))
            if atras.count > 200 { atras.removeFirst() }
        }
        racha = campo.map { ($0, .now) }
        adelante = []
        if n.bloques.isEmpty { n.bloques = [Bloque()] }
        n.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded())
        withAnimation(curva) { pagina = n; ultima = n; if campo == nil || campo == .titulo { componer() } }
        if campo == nil { rescatar(n) }
        guardarLuego()
    }

    func deshacer() { volver(&atras, &adelante) }
    func rehacer() { volver(&adelante, &atras) }
    var puedeDeshacer: Bool { pagina != nil }

    private func volver(_ de: inout [(nota: Nota, foco: Foco?)], _ a: inout [(nota: Nota, foco: Foco?)]) {
        guard let p = pagina, let x = de.popLast() else { return }
        racha = nil; insercion = nil; menuTabla = nil; panelBase = nil; elegidos = []
        if x.nota.id != p.id {
            // Una ficha que se cambió desde su base, o al revés.
            guard let hay = nota(x.nota.id) else { return }
            a.append((hay, nil))
            var n = x.nota
            n.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded())
            paginas.guardar(n)
            return rescatar(n)
        }
        a.append((p, activo.map { Foco(campo: $0) }))
        var n = x.nota
        n.plegada = p.plegada; n.madre = p.madre
        if let b = p.base, b.empezada, n.base?.empezada == true { n.base?.vista = b.vista; n.base?.orden = b.orden; n.base?.alReves = b.alReves; n.base?.grupo = b.grupo; n.base?.dia = b.dia; n.base?.filtros = b.filtros }
        n.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded())
        withAnimation(.vivo) { pagina = n; ultima = n; componer() }
        rescatar(n)
        if let f = x.foco { pedir(f.campo, f.punto) }
        guardarLuego()
    }

    func pedir(_ c: Campo, _ p: Foco.Punto = .final) { foco = Foco(campo: c, punto: p, vez: (foco?.vez ?? 0) + 1); pedido = .now; cola = [] }
    func enCamino(desde c: Campo) -> Bool { foco.map { $0.vez > atendido && $0.campo != c } == true && pedido.timeIntervalSinceNow > -0.4 }
    /// Lo dice el propio campo.
    func entrar(_ c: Campo) { if activo != c { activo = c }; if !elegidos.isEmpty { elegidos = [] }; if panelBase != nil { cerrarPanelBase() }; if menuTabla != nil { cerrarMenuTabla() } }
    func salir(_ c: Campo) { if activo == c { activo = nil } }

    // MARK: Escribir

    func escribir(_ t: String, en c: Campo) {
        switch c {
        case .celda(let id, let s): cambiar(tecleando: c, nil) { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { n.bloques[i].tabla?[s] = t } }
        case .titulo: cambiar(tecleando: c, nil) { $0.titulo = t.replacingOccurrences(of: "\n", with: " ") }
        case .bloque(let id):
            guard let b = pagina?.bloques.first(where: { $0.id == id }), b.texto != t else { return }
            // «# » o «- » al principio dicen qué es la línea.
            if b.clase == .texto, t.count > b.texto.count, let a = Bloque.atajo(t), Bloque.atajo(b.texto) == nil {
                cambiar { n in
                    let i = n.bloques.firstIndex { $0.id == id }!
                    n.bloques[i].texto = a.resto
                    guard a.clase == .separador else { n.bloques[i].clase = a.clase; n.bloques[i].hecha = a.hecha; return }
                    n.bloques[i].clase = .separador
                    if n.bloques.indices.contains(i + 1), n.bloques[i + 1].clase.escribe { return }
                    n.bloques.insert(Bloque(), at: i + 1)
                }
                if a.clase == .separador, let n = pagina, let i = n.bloques.firstIndex(where: { $0.id == id }), n.bloques.indices.contains(i + 1) { pedir(.bloque(n.bloques[i + 1].id), .principio) } else { pedir(c, .principio) }
                return
            }
            cambiar(tecleando: c, nil) { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { n.bloques[i].texto = t } }
        }
    }

    /// Intro. Dice si se ha encargado.
    func intro(_ c: Campo, _ r: NSRange) -> Bool {
        // Una base no tiene texto debajo del título.
        if pagina?.base != nil { NSApp.keyWindow?.makeFirstResponder(nil); return true }
        guard case .bloque(let id) = c else {
            guard let b = pagina?.bloques.first else { return true }
            // Del título se pasa a la primera línea, o a una nueva si allí ya hay algo.
            if b.vacio { pedir(.bloque(b.id)) } else {
                let nuevo = Bloque()
                cambiar { $0.bloques.insert(nuevo, at: 0) }
                pedir(.bloque(nuevo.id))
            }
            return true
        }
        guard let b = pagina?.bloques.first(where: { $0.id == id }) else { return false }
        if b.clase == .imagen {
            // Del pie se sale debajo.
            if let t = pagina?.bloques, let i = t.firstIndex(where: { $0.id == id }), t.indices.contains(i + 1), t[i + 1].vacio { pedir(.bloque(t[i + 1].id)); return true }
            let nuevo = Bloque()
            cambiar { n in n.bloques.insert(nuevo, at: n.bloques.firstIndex { $0.id == id }! + 1) }
            pedir(.bloque(nuevo.id))
            return true
        }
        if b.clase == .codigo {
            // Dos veces Intro al final sale del código.
            guard b.texto.hasSuffix("\n"), NSMaxRange(r) == (b.texto as NSString).length else { return false }
            let nuevo = Bloque()
            cambiar { n in
                let i = n.bloques.firstIndex { $0.id == id }!
                n.bloques[i].texto.removeLast(); n.bloques.insert(nuevo, at: i + 1)
            }
            pedir(.bloque(nuevo.id))
            return true
        }
        var va: UUID?
        cambiar { va = $0.partir(id, en: r.location, quitando: r.length) }
        if let va { pedir(.bloque(va), .principio) }
        return true
    }

    func retroceso(_ c: Campo) -> Bool {
        guard case .bloque(let id) = c else { return false }
        var va: (id: UUID, en: Int)?
        guard let p = pagina, let i = p.bloques.firstIndex(where: { $0.id == id }) else { return false }
        if i == 0, p.bloques[i].clase == .texto, p.bloques[i].nivel == 0 {
            // Desde la primera línea, vacía o no, se vuelve al título.
            pedir(.titulo)
            return true
        }
        if p.bloques[i].clase == .imagen { if p.bloques[i].texto.isEmpty { elegir([id]) }; return true }
        cambiar { va = $0.juntar(id) }
        guard let va, let b = pagina?.bloques.first(where: { $0.id == va.id }) else { return true }
        if b.clase.escribe { pedir(.bloque(va.id), .en(va.en)) } else { elegir([va.id]) }
        return true
    }

    /// Suprimir al final trae la línea siguiente.
    func suprimir(_ c: Campo) -> Bool {
        guard case .bloque(let id) = c, let b = pagina?.bloques, let i = b.firstIndex(where: { $0.id == id }), b.indices.contains(i + 1) else { return false }
        if b[i].clase == .imagen { return true }
        let n = (b[i].texto as NSString).length, s = b[i + 1]
        if s.clase.conCuerpo { elegir([s.id]); return true }
        cambiar { x in
            if s.clase.escribe { x.bloques[i].texto += s.texto }
            x.bloques.remove(at: i + 1)
        }
        pedir(c, .en(n))
        return true
    }

    func sangrar(_ c: Campo, _ n: Int) -> Bool {
        guard case .bloque(let id) = c, let b = pagina?.bloques, let i = b.firstIndex(where: { $0.id == id }) else { return true }
        guard b[i].clase.anida else { return b[i].clase != .codigo }
        let tope = i > 0 && b[i - 1].clase.anida ? min(b[i - 1].nivel + 1, Bloque.nivelMaximo) : 0
        cambiar { $0.bloques[i].nivel = max(0, min(b[i].nivel + n, tope)) }
        return true
    }

    /// Las flechas saltan de una línea a otra sin perder la columna.
    func saltar(_ c: Campo, _ n: Int, x: Double?) -> Bool {
        guard pagina?.base == nil, let b = pagina?.bloques else { return false }
        let i = c.dueno.flatMap { id in b.firstIndex { $0.id == id } } ?? -1
        var j = i + n
        while b.indices.contains(j), !b[j].clase.escribe, b[j].clase != .tabla { j += n }
        let punto: Foco.Punto = x.map { .linea(x: $0, arriba: n > 0) } ?? (n > 0 ? .principio : .final)
        if b.indices.contains(j), let t = b[j].tabla, let s = t.sitio(n > 0 ? 0 : t.filas.count - 1, 0) { pedir(.celda(b[j].id, s), punto); return true }
        if b.indices.contains(j) { pedir(.bloque(b[j].id), punto); return true }
        if j < 0, c != .titulo { pedir(.titulo, punto); return true }
        return false
    }

    func pegar(_ t: String, en c: Campo, _ r: NSRange) -> Bool {
        if case .celda(let id, let s) = c, let x = Tabla.leer(t) {
            var va: Tabla.Sitio?
            cambiar { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { va = n.bloques[i].tabla?.pegar(x, en: s) } }
            if let va { pedir(.celda(id, va)) }
            return true
        }
        guard t.contains(where: \.isNewline) else { return false }
        return pegar(Bloque.partir(t), en: c, r)
    }
    func pegar(_ nuevos: [Bloque], en c: Campo, _ r: NSRange) -> Bool {
        guard case .bloque(let id) = c, let clase = pagina?.bloques.first(where: { $0.id == id })?.clase, clase.escribe, clase != .codigo, !nuevos.isEmpty else { return false }
        var va: (id: UUID, en: Int)?
        cambiar { va = $0.pegar(nuevos, en: id, r.location, quitando: r.length) }
        if let va { pedir(.bloque(va.id), .en(va.en)) }
        return true
    }

    /// Pulsar debajo de lo escrito sigue escribiendo.
    func seguir() {
        guard pagina?.base == nil, let u = pagina?.bloques.last else { return }
        if u.clase.escribe, u.texto.isEmpty { return pedir(.bloque(u.id)) }
        let nuevo = Bloque()
        cambiar(nil) { $0.bloques.append(nuevo) }
        pedir(.bloque(nuevo.id))
    }

    func marcar(_ id: UUID) { cambiar { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { n.bloques[i].hecha.toggle() } } }

    // MARK: Bloques enteros

    func elegir(_ ids: Set<UUID>) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        activo = nil
        extremo = ids.first
        withAnimation(.easeOut(duration: 0.12)) { elegidos = ids }
    }
    func elegirTodo() { elegir(Set(pagina?.bloques.map(\.id) ?? [])); extremo = pagina?.bloques.last?.id }

    /// Las flechas con bloques elegidos. Con mayúsculas se alarga.
    func moverEleccion(_ n: Int, alargando: Bool) {
        guard let b = pagina?.bloques, let e = extremo, let i = b.firstIndex(where: { $0.id == e }), b.indices.contains(i + n) else { return }
        let s = b[i + n].id
        withAnimation(.easeOut(duration: 0.12)) {
            if !alargando { elegidos = [s] } else if elegidos.contains(s) { elegidos.remove(e) } else { elegidos.insert(s) }
        }
        extremo = s
    }

    func alargar(desde c: Campo, _ n: Int) {
        guard let id = c.dueno else { return }
        elegir([id]); moverEleccion(n, alargando: true)
    }

    /// Lo que se corta es para pegarlo en otro sitio: no se pregunta por sus archivos.
    func eliminarElegidos(cortando: Bool = false) {
        let ids = elegidos
        if cortando { eliminar(bloques: ids) } else { quitar(ids) }
    }
    func eliminar(bloques ids: Set<UUID>) {
        guard let b = pagina?.bloques, let i = b.firstIndex(where: { ids.contains($0.id) }) else { return }
        cambiar { $0.bloques.removeAll { ids.contains($0.id) } }
        elegidos = []
        if let q = pagina?.bloques { let j = min(max(i - 1, 0), q.count - 1); if q[j].clase.escribe { pedir(.bloque(q[j].id)) } }
    }

    func escribirElegido() {
        guard let b = pagina?.bloques.first(where: { elegidos.contains($0.id) && ($0.clase.escribe || $0.clase.conCuerpo) }) else { return }
        if b.adjunto != nil { return abrirArchivo(b) }
        if let s = b.tabla?.sitio(0, 0) { elegidos = []; return pedir(.celda(b.id, s)) }
        elegidos = []
        pedir(.bloque(b.id))
    }

    func copiar() {
        guard let b = pagina?.bloques else { return }
        let num = Nota.numeros(b), suyos = b.filter { elegidos.contains($0.id) }
        Portapapeles.poner(suyos, texto: suyos.map { $0.suelto(numero: num[$0.id] ?? 1, paginas: nombres) }.joined(separator: "\n"), archivos: suyos.compactMap { $0.adjunto.flatMap { carpeta.lista($0.archivo) } })
    }

    func mover(_ ids: Set<UUID>, _ n: Int) { cambiar { $0.mover(ids, n) } }
    func convertir(_ id: UUID, en c: Bloque.Clase) {
        cambiar { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { n.bloques[i].clase = c; if !c.anida { n.bloques[i].nivel = 0 }; n.bloques[i].hecha = false } }
    }
    func duplicar(bloque id: UUID) {
        cambiar { n in
            guard let i = n.bloques.firstIndex(where: { $0.id == id }) else { return }
            var b = n.bloques[i]; b.id = UUID(); b.vinculo?.id = UUID()
            n.bloques.insert(b, at: i + 1)
        }
    }
    /// Al soltar lo que se arrastra.
    func colocar(_ orden: [Bloque]) { cambiar(nil) { $0.bloques = orden } }

    // MARK: Menú «/»

    struct Opcion: Identifiable, Equatable { var id: String { nombre }; var icono: String; var nombre: String; var clase: Bloque.Clase; var otros = "" }
    static let opciones = [
        Opcion(icono: "textformat", nombre: "Texto", clase: .texto, otros: "parrafo"), Opcion(icono: "textformat.size.larger", nombre: "Encabezado", clase: .encabezado, otros: "titulo"),
        Opcion(icono: "textformat.size.smaller", nombre: "Encabezado pequeño", clase: .apartado, otros: "titulo apartado"), Opcion(icono: "checkmark.square", nombre: "Lista de tareas", clase: .tarea, otros: "casilla pendiente"),
        Opcion(icono: "list.bullet", nombre: "Lista", clase: .punto, otros: "puntos viñetas"), Opcion(icono: "list.number", nombre: "Lista numerada", clase: .numero, otros: "numeros"),
        Opcion(icono: "lightbulb", nombre: "Aviso", clase: .aviso, otros: "nota destacado"), Opcion(icono: "text.quote", nombre: "Cita", clase: .cita), Opcion(icono: "chevron.left.forwardslash.chevron.right", nombre: "Código", clase: .codigo),
        Opcion(icono: "tablecells", nombre: "Tabla", clase: .tabla, otros: "filas columnas cuadro"), Opcion(icono: "photo", nombre: "Imagen o archivo", clase: .archivo, otros: "foto adjunto pdf documento"),
        Opcion(icono: "minus", nombre: "Separador", clase: .separador, otros: "raya linea"), Opcion(icono: "calendar", nombre: "Evento o recordatorio", clase: .vinculo, otros: "vincular enlace"),
        Opcion(icono: "doc.badge.plus", nombre: "Subpágina", clase: .pagina, otros: "pagina nueva"), Opcion(icono: "rectangle.split.3x1", nombre: "Base de datos", clase: .pagina, otros: "fichas tablero proyectos bibliografia propiedades"), Opcion(icono: "doc.text", nombre: "Enlace a otra página", clase: .pagina, otros: "vincular"),
    ]

    var opciones: [Opcion] {
        let t = insercion?.filtro.sencillo ?? ""
        return t.isEmpty ? Self.opciones : Self.opciones.filter { $0.nombre.sencillo.contains(t) || $0.otros.sencillo.split(separator: " ").contains { $0.hasPrefix(t) } }
    }

    /// Lo llama el campo cada vez que cambia el texto o el cursor.
    func seguirBarra(_ c: Campo, _ t: String, cursor: Int, escrita: Bool, sitio: CGPoint, debajo: Double) {
        guard case .bloque(let id) = c else { return }
        let s = t as NSString
        if var i = insercion, i.bloque == id, i.paso == .menu {
            guard cursor > i.barra, i.barra < s.length, s.character(at: i.barra) == 47 else { return cerrarBarra() }
            i.filtro = s.substring(with: NSRange(location: i.barra + 1, length: cursor - i.barra - 1))
            if i.filtro != insercion?.filtro { i.indice = 0 }
            insercion = i
            if opciones.isEmpty || i.filtro.count > 22 { cerrarBarra() }
        } else if escrita, cursor > 0, s.character(at: cursor - 1) == 47, cursor == 1 || [32, 10].contains(s.character(at: cursor - 2)), let b = pagina?.bloques.first(where: { $0.id == id }), b.clase.escribe, b.clase != .codigo {
            withAnimation(.vivo) { insercion = Insercion(bloque: id, barra: cursor - 1, sitio: sitio, arriba: debajo < MenuBloques.alto + 40) }
        }
    }
    func cerrarBarra() { if insercion != nil { withAnimation(.easeOut(duration: 0.12)) { insercion = nil } } }
    func moverBarra(_ n: Int) { let k = opciones.count; if k > 0, let i = insercion?.indice { insercion?.indice = (i + n + k) % k } }

    /// Quita «/lo que sea» del texto.
    private func sinBarra(_ i: Insercion) {
        cambiar { n in
            guard let k = n.bloques.firstIndex(where: { $0.id == i.bloque }) else { return }
            let t = n.bloques[k].texto as NSString, r = NSRange(location: i.barra, length: min((i.filtro as NSString).length + 1, t.length - i.barra))
            if i.barra < t.length { n.bloques[k].texto = t.replacingCharacters(in: r, with: "") }
        }
    }

    func elegirOpcion(_ o: Opcion? = nil) {
        guard var i = insercion, let o = o ?? (opciones.indices.contains(i.indice) ? opciones[i.indice] : nil) else { return }
        sinBarra(i)
        if o.clase == .vinculo || o.nombre == "Enlace a otra página" {
            i.paso = o.clase == .vinculo ? .vinculo : .pagina
            withAnimation(.suave) { insercion = i }
            return
        }
        cerrarBarra()
        if o.clase == .pagina {
            let m = pagina?.id, base = o.nombre == "Base de datos", n = Nota(madre: m, plegada: base, base: base ? Base() : nil)
            paginas.guardar(n)
            insertar(Bloque(.pagina, pagina: n.id), en: i.bloque)
            if let m { desplegar(m) }
            abrir(n.id)
            return pedir(.titulo)
        }
        if o.clase == .archivo { return elegirArchivos(.en(i.bloque)) }
        if o.clase == .tabla { return insertarTabla(en: i.bloque) }
        insertar(Bloque(o.clase), en: i.bloque)
    }

    private func insertar(_ b: Bloque, en id: UUID) {
        var va: UUID?
        cambiar { va = $0.insertar(b, en: id) }
        if let va { pedir(.bloque(va)) }
    }

    func insertar(vinculo v: Vinculo) {
        if let i = insercion { cerrarBarra(); insertar(Bloque(.vinculo, vinculo: v), en: i.bloque) } else {
            withAnimation(.suave) { vinculando = false }
            guard pagina?.vinculos.contains(where: { $0.local == v.local && $0.serie == v.serie && $0.inicio == v.inicio }) != true else { return }
            cambiar(.suave) { $0.vinculos.append(v) }
        }
        resolver()
    }
    func insertar(pagina id: UUID) {
        guard let i = insercion else { return }
        cerrarBarra()
        insertar(Bloque(.pagina, pagina: id), en: i.bloque)
    }

    // MARK: Vínculos

    /// En este Mac puede tener otro identificador que en el que se vinculó.
    private func es(_ v: Vinculo, _ e: Elemento) -> Bool {
        if v.es(e) { return true }
        guard let x = vivos[v.id], x.base != v.local else { return false }
        var w = v
        w.local = x.base
        return w.es(e)
    }
    func notas(de e: Elemento) -> [Nota] { lista.filter { n in n.todosVinculos.contains { es($0, e) } } }
    func vinculosVivos(_ n: Nota) -> [Vinculo] { n.todosVinculos.filter { !resueltos || vivos[$0.id] != nil } }

    func vinculo(_ e: Elemento, serie: Bool = false) -> Vinculo { Vinculo(e, externo: externo(e), serie: serie) }

    func vincular(_ id: UUID, con v: Vinculo) {
        if pagina?.id == id { cambiar(.suave) { $0.vinculos.append(v) }; guardarYa() } else if var n = nota(id) { n.vinculos.append(v); paginas.guardar(n) }
        resolver()
    }

    func desvincular(_ id: UUID, de e: Elemento) { quitar(en: id) { [self] v in es(v, e) } }
    func desvincular(_ v: Vinculo) { cambiar(.suave) { n in n.vinculos.removeAll { $0.id == v.id } } }

    private func quitar(en id: UUID, _ sobra: @escaping (Vinculo) -> Bool) {
        let f = { (n: inout Nota) in
            n.vinculos.removeAll(where: sobra)
            n.bloques.removeAll { $0.vinculo.map(sobra) == true }
        }
        if pagina?.id == id { cambiar(.suave, f); guardarYa() } else if var n = nota(id) { f(&n); paginas.guardar(n) }
    }

    /// Un recordatorio que pasa a ser evento, o al revés, se lleva sus notas.
    func traspasar(de a: Elemento, a b: Elemento) {
        for n in notas(de: a) {
            quitar(en: n.id) { [self] v in es(v, a) }
            vincular(n.id, con: vinculo(b))
        }
    }

    /// Busca en el Mac lo vinculado y anota su nombre y su hora actuales.
    func resolver() {
        resolviendo?.cancel()
        resolviendo = Task {
            try? await Task.sleep(for: .milliseconds(250))
            guard !Task.isCancelled else { return }
            var v: [UUID: Elemento] = [:], cambian: [UUID: Vinculo] = [:]
            for x in lista.flatMap(\.todosVinculos) where v[x.id] == nil {
                guard let e = encontrar(x) else { continue }
                v[x.id] = e
                var y = x
                y.alDia(e, externo: x.externo ?? externo(e))
                // Cada Mac tiene los suyos: no se pisan mientras el del servidor sea el mismo.
                if y.externo != nil, y.externo == x.externo { y.local = x.local }
                if y != x { cambian[x.id] = y }
            }
            resueltos = true
            if v != vivos { withAnimation(.suave) { vivos = v } }
            if !cambian.isEmpty {
                let f = { (n: inout Nota) in
                    n.vinculos = n.vinculos.map { cambian[$0.id] ?? $0 }
                    n.bloques = n.bloques.map { b in var b = b; if let v = b.vinculo { b.vinculo = cambian[v.id] ?? v }; return b }
                }
                for var n in paginas.lista where n.todosVinculos.contains(where: { cambian[$0.id] != nil }) { f(&n); paginas.guardar(n) }
                if var p = pagina { f(&p); if p != pagina { pagina = p; ultima = p } }
            }
            withAnimation(.suave) { componer() }
        }
    }

    /// Cómo se enseña: con lo que hay ahora en el Mac o, si ya no está, con lo último que se supo.
    struct Visto { var icono: String; var titulo: String; var cuando: String; var elemento: Elemento?; var perdido: Bool; var texto: String { cuando.isEmpty ? titulo : titulo + " · " + cuando } }
    func visto(_ v: Vinculo) -> Visto {
        let e = vivos[v.id], perdido = resueltos && e == nil, sinHora = e?.sinHora ?? v.sinHora
        let cuando = perdido ? "ya no está" : v.serie ? "se repite" : (e?.inicio ?? v.inicio).map { Cuando.texto($0, conHora: !sinHora, ahora: .now).lowercased() } ?? ""
        return Visto(icono: v.tipo == .evento ? "calendar" : e?.hecho == true ? "checkmark.square" : "square", titulo: e?.titulo ?? v.titulo, cuando: cuando, elemento: e, perdido: perdido)
    }

    // MARK: Buscar en la página

    func escribirBusca(_ t: String) { if busca != nil { busca = t; halla = 0 } }
    func buscar(_ t: String?) { withAnimation(.vivo) { busca = t }; halla = 0 }

    var hallazgos: [Hallazgo] {
        guard let t = busca, !t.isEmpty, let b = pagina?.bloques else { return [] }
        let donde = b.flatMap { x -> [(campo: Campo, texto: String)] in
            guard let t = x.tabla else { return x.clase.escribe || x.clase == .imagen ? [(.bloque(x.id), x.texto)] : [] }
            return t.filas.flatMap { f in zip(t.columnas, f.celdas).map { (.celda(x.id, .init(f.id, $0.id)), $1) } }
        }
        return donde.flatMap { x in
            let s = x.texto as NSString
            var r: [Hallazgo] = [], desde = 0
            while desde < s.length {
                let y = s.range(of: t, options: [.caseInsensitive, .diacriticInsensitive], range: NSRange(location: desde, length: s.length - desde))
                guard y.location != NSNotFound, y.length > 0 else { break }
                r.append(Hallazgo(campo: x.campo, sitio: y)); desde = NSMaxRange(y)
            }
            return r
        }
    }
    func hallar(_ n: Int) {
        let h = hallazgos
        guard !h.isEmpty else { return }
        halla = halla == 0 ? (n > 0 ? 1 : h.count) : (halla - 1 + n + h.count) % h.count + 1
        pedir(h[halla - 1].campo, .trozo(h[halla - 1].sitio))
    }

    // MARK: Esc

    /// De dentro hacia fuera: el menú, el texto, lo elegido y la página.
    func escapar() {
        if preguntaBorrar != nil { preguntaBorrar = nil; return }
        if preguntaCarpeta { return responderCarpeta(false) }
        if panelBase != nil { return cerrarPanelBase() }
        if menuTabla != nil { return cerrarMenuTabla() }
        if insercion != nil { if insercion?.paso != .menu, let b = insercion?.bloque { pedir(.bloque(b)) }; return cerrarBarra() }
        if vinculando { return withAnimation(.suave) { vinculando = false } }
        if busca != nil { return buscar(nil) }
        if let id = activo?.dueno { return elegir([id]) }
        if activo == .titulo || NSApp.keyWindow?.firstResponder is NSText { NSApp.keyWindow?.makeFirstResponder(nil); return }
        if !elegidos.isEmpty { return withAnimation(.easeOut(duration: 0.12)) { elegidos = [] } }
        if let b = debajo { return abrir(b) }
        cerrar()
    }
}
