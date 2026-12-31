import AppKit
import Nucleo
import Observation
import SwiftUI

/// Lo que se ve en Recordatorios y en las listas de la barra lateral, y todo lo que lo cambia.
@MainActor @Observable
final class Recordatorios {
    /// Una línea de la pantalla. Se sabe dónde cae, así la marca de selección puede deslizarse hasta ella.
    struct Linea: Identifiable, Equatable {
        enum Cosa: Equatable { case titulo(String, Tinte?), seccion(Apartado, Int), elemento(Elemento), pie }
        var id: String
        var cosa: Cosa
        var y: Double
        var alto: Double { switch cosa { case .titulo: 38; case .seccion: 42; case .elemento: 40; case .pie: 52 } }
        var elemento: Elemento? { if case .elemento(let e) = cosa { e } else { nil } }
    }

    /// Qué se está viendo.
    enum Vista: Equatable { case todo, lista(String), etiquetas([String]), filtro(UUID) }

    /// Lo borrado desaparece ya, pero se borra de verdad al irse el aviso: hasta entonces, deshacer lo deja intacto.
    private struct Borrado { var ids: Set<String> = []; var lista: String?; var hacer: @MainActor () throws -> Void }

    private let fuente: any FuenteRecordatorios
    let anexos = Anexos()
    let apartados = Apartados()
    let filtros = Filtros()
    private(set) var listas: [Coleccion] = []
    /// Lo pendiente y lo completado hoy.
    private var todos: [Elemento] = []
    /// Lo completado antes de hoy. Solo se carga si se pide.
    private var antiguos: [Elemento] = []
    private(set) var conAntiguos = false
    private(set) var lineas: [Linea] = []
    private(set) var pendientes: [String: Int] = [:]
    /// Cuántos pendientes hay en cada lista inteligente.
    private(set) var filtrados: [UUID: Int] = [:]
    /// Las etiquetas que lleva algún recordatorio.
    private(set) var usadas: [String] = []
    /// Y las que se han visto desde que se abrió: así, al quitar la última, se puede volver a poner.
    private(set) var conocidas: [String] = []
    /// Pendientes a la vista.
    private(set) var total = 0
    private(set) var vista = Vista.todo
    /// La lista inteligente que se está creando o cambiando: mientras tanto se ve lo que saldría en ella.
    private(set) var borrador: Filtro?
    /// La sección cuyo nombre se está escribiendo.
    private(set) var escribiendo: Apartado?
    @ObservationIgnored private var porExterno: [String: Anexo] = [:]
    @ObservationIgnored private var porLocal: [String: Anexo] = [:]
    private(set) var orden = Agrupacion.lista
    private(set) var seleccion: String?
    /// Lo elegido, con lo que se está escribiendo en el panel.
    private(set) var edicion: Elemento?
    /// Cómo está guardado.
    private(set) var original: Elemento?
    private(set) var aviso: Aviso?
    private(set) var cargado = false
    /// Cambian para pedir a la vista que ponga el cursor en un sitio o lo quite.
    private(set) var pideTitulo = 0
    private(set) var cierra = 0
    /// Se está viendo desde Hoy: sigue elegido aunque la lista que hay aquí no lo tenga.
    @ObservationIgnored private var mirando = false
    /// Lo que se acaba de completar se queda un momento a la vista antes de volver a leer.
    @ObservationIgnored private(set) var calma = Date.distantPast
    @ObservationIgnored private var borrado: Borrado?
    /// Cambia con cada cosa que se toca: una lectura que empezó antes ya no sirve.
    @ObservationIgnored private var cambios = 0
    @ObservationIgnored private var guardado: Task<Void, Never>?
    /// Para que Hoy se entere de lo que se borra o se recupera aquí.
    @ObservationIgnored var alCambiar: () -> Void = {}
    /// Cada vez que se recolocan, para que las alarmas estén al día.
    @ObservationIgnored var alColocar: () -> Void = {}

    init(fuente: any FuenteRecordatorios) {
        self.fuente = fuente
        let recolocar = { [weak self] in
            guard let self, cargado else { return }
            withAnimation(.suave) { self.componer() }
        }
        anexos.alCambiar = recolocar; apartados.alCambiar = recolocar; filtros.alCambiar = recolocar
    }

    /// La lista que se está viendo, si es una sola.
    var lista: String? { if case .lista(let l) = vista { l } else { nil } }
    var etiquetasVistas: [String]? { if case .etiquetas(let t) = vista { t } else { nil } }
    /// La lista inteligente que se está viendo, con los cambios que se le estén haciendo.
    var filtro: Filtro? { if let borrador { borrador } else if case .filtro(let id) = vista { filtros.lista.first { $0.id == id } } else { nil } }
    var listaActual: Coleccion? { listas.first { $0.id == lista } }
    /// Dónde irá lo que se cree.
    var destino: Coleccion? { listaActual ?? habitual }
    /// La que el Mac usa si no se dice otra.
    var habitual: Coleccion? { listas.first { $0.id == fuente.listaHabitual?.id } ?? listas.first(where: \.editable) }
    /// Las que más se usan al crear, la última primero.
    var recientes: [Coleccion] {
        (UserDefaults.standard.stringArray(forKey: "listasUsadas") ?? []).compactMap { id in listas.first { $0.id == id && $0.editable } }
    }
    var puedeDeshacer: Bool { aviso?.deshacer != nil }
    /// Las secciones de la lista que se está viendo, si se está ordenando por ellas.
    var secciones: [Apartado] { orden == .lista && borrador == nil ? listaActual.map(apartados(de:)) ?? [] : [] }
    func apartados(de l: Coleccion) -> [Apartado] { apartados.lista.filter { $0.es(de: l, entre: listas) } }

    // MARK: Leer

    func recargar() async {
        listas = fuente.listas().filter { $0.id != borrado?.lista }
        if let lista, !listas.contains(where: { $0.id == lista }) { vista = .todo }
        while !Task.isCancelled {
            let antes = cambios
            let nuevos = await fuente.recordatorios()
            var viejos: [Elemento] = []
            if conAntiguos { viejos = await fuente.completados(en: lista, limite: 100) }
            guard antes == cambios else { continue }
            let mismo = nuevos == todos && viejos == antiguos
            todos = nuevos; antiguos = viejos
            // Lo que se está escribiendo manda sobre lo leído.
            if let e = edicion, let original, e != original { poner(e) } else if let v = vivo(seleccion) { edicion = v; original = v }
            if mismo, cargado { componer() } else { withAnimation(cargado ? .suave : nil) { componer() } }
            cargado = true
            return
        }
    }

    func oculto(_ e: Elemento) -> Bool { borrado.map { $0.ids.contains(e.id) || $0.lista == e.coleccion.id } ?? false }

    private func vivo(_ id: String?) -> Elemento? { todos.first { $0.id == id } ?? antiguos.first { $0.id == id } }

    private func poner(_ e: Elemento) {
        todos = todos.map { $0.id == e.id ? e : $0 }
        antiguos = antiguos.map { $0.id == e.id ? e : $0 }
    }

    /// Coloca cada línea en su sitio y comprueba que lo elegido sigue a la vista.
    private func componer() {
        porExterno = Dictionary(anexos.lista.compactMap { a in a.externo.map { ($0, a) } }) { a, _ in a }
        porLocal = Dictionary(anexos.lista.map { ($0.local, $0) }) { a, _ in a }
        let vivos = todos.filter { !oculto($0) }, faltan = vivos.filter { !$0.hecho }
        let ahora = Date.now
        pendientes = Dictionary(grouping: faltan, by: \.coleccion.id).mapValues(\.count)
        filtrados = Dictionary(uniqueKeysWithValues: filtros.lista.map { f in (f.id, faltan.count { f.entra($0, etiquetas: etiquetas($0), ahora: ahora) }) })
        usadas = Set(faltan.flatMap(etiquetas)).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        if case let nuevas = usadas.filter({ !conocidas.contains($0) }), !nuevas.isEmpty { conocidas = (conocidas + nuevas).sorted { $0.localizedStandardCompare($1) == .orderedAscending } }
        if case .filtro(let id) = self.vista, !filtros.lista.contains(where: { $0.id == id }) { self.vista = .todo }
        if let t = etiquetasVistas, t.contains(where: { !usadas.contains($0) }) {
            let quedan = t.filter(usadas.contains)
            self.vista = quedan.isEmpty ? .todo : .etiquetas(quedan)
        }
        let actual = filtro, vista = self.vista
        let mio = { [self] (e: Elemento) -> Bool in
            if let actual { return actual.entra(e, etiquetas: etiquetas(e), ahora: ahora) }
            switch vista {
            case .lista(let l): return e.coleccion.id == l
            case .etiquetas(let t): return t.isEmpty ? !etiquetas(e).isEmpty : t.allSatisfy(etiquetas(e).contains)
            default: return true
            }
        }
        total = faltan.count(where: mio)
        var l: [Linea] = [], y = 0.0
        func anadir(_ id: String, _ c: Linea.Cosa) { l.append(Linea(id: id, cosa: c, y: y)); y += l.last!.alto }
        let grupos = GrupoRecordatorios.agrupar(vivos.filter(mio), por: orden, listas: listas, ahora: ahora)
        var partes = secciones
        if let s = escribiendo, partes.allSatisfy({ $0.id != s.id }) { partes.append(s) }
        if partes.isEmpty {
            for g in grupos {
                anadir(g.id, .titulo(g.titulo, g.lista?.tinte))
                for e in g.elementos { anadir(e.id, .elemento(e)) }
            }
        } else {
            // Primero lo que no está en ninguna; después, cada sección con lo suyo.
            let deCada = Dictionary(grouping: grupos.flatMap(\.elementos)) { e in anexo(e)?.apartado.flatMap { id in partes.contains { $0.id == id } ? id : nil } }
            for e in deCada[nil] ?? [] { anadir(e.id, .elemento(e)) }
            for s in partes {
                let suyos = deCada[s.id] ?? []
                anadir(s.id.uuidString, .seccion(s, suyos.count { !$0.hecho }))
                if !s.plegado { for e in suyos { anadir(e.id, .elemento(e)) } }
            }
        }
        if conAntiguos {
            let v = antiguos.filter { a in !oculto(a) && mio(a) && !vivos.contains { $0.id == a.id } }
            if !v.isEmpty { anadir("completados", .titulo("Completados antes de hoy", nil)) }
            for e in v { anadir(e.id, .elemento(e)) }
        }
        anadir("pie", .pie)
        lineas = l
        if !mirando, !l.contains(where: { $0.id == seleccion && $0.elemento != nil }) { tomar(l.first { $0.elemento != nil }?.id) }
        alColocar()
    }

    /// Lo que busca el texto, lo pendiente y lo más próximo primero.
    func buscar(_ texto: String) -> [Elemento] {
        let t = texto.sencillo
        return GrupoRecordatorios.agrupar((todos + antiguos).filter { !oculto($0) && ($0.titulo.sencillo.contains(t) || $0.notas?.sencillo.contains(t) == true) }, por: .fecha, listas: listas, ahora: .now)
            .flatMap(\.elementos).sorted { !$0.hecho && $1.hecho }
    }
    /// Los que tienen hora y aún no ha llegado.
    var proximos: [Elemento] { todos.filter { !oculto($0) && !$0.hecho && !$0.sinHora && ($0.inicio ?? .distantPast) > .now } }

    /// El que está vinculado a una nota.
    func encontrar(_ v: Vinculo) -> Elemento? {
        let vivos = todos.filter { !oculto($0) }
        return vivos.first { v.es($0) } ?? antiguos.first { v.es($0) } ?? v.parecido(en: vivos)
    }

    // MARK: Moverse

    func ver(lista id: String?) { ver(id.map(Vista.lista) ?? .todo) }

    func ver(_ v: Vista) {
        guard v != vista || borrador != nil else { return }
        alSoltarTexto { [self] in
            guardarYa()
            withAnimation(.amplio) { vista = v; borrador = nil; escribiendo = nil; conAntiguos = false; antiguos = []; componer() }
        }
    }

    /// Las etiquetas se combinan: salen los recordatorios que las tienen todas. Sin ninguna, se vuelve a ver todo.
    func alternar(etiqueta t: String) {
        let puestas = etiquetasVistas ?? []
        let nuevas = puestas.contains(t) ? puestas.filter { $0 != t } : puestas + [t]
        ver(nuevas.isEmpty ? .todo : .etiquetas(nuevas))
    }

    func ver(_ o: Agrupacion) {
        guard o != orden else { return }
        guardarYa()
        withAnimation(.amplio) { orden = o; componer() }
    }

    func alternarAntiguos() {
        if conAntiguos { return withAnimation(.suave) { conAntiguos = false; antiguos = []; componer() } }
        conAntiguos = true
        Task { await recargar() }
    }

    func elegir(_ id: String?) {
        guard id != seleccion else { return }
        alSoltarTexto { [self] in
            guardarYa()
            withAnimation(.vivo) { tomar(id) }
        }
    }

    // MARK: Desde Hoy

    /// Lo elige para verlo y cambiarlo fuera de aquí. Dice si sigue existiendo.
    func mirar(_ id: String) -> Bool {
        guardarYa()
        guard vivo(id) != nil else { return false }
        mirando = true
        tomar(id)
        return true
    }
    func dejarDeMirar() { guardarYa(); mirando = false }
    /// Al volver a esta sección, lo elegido tiene que estar en lo que se ve.
    func asentar() { if !mirando, !lineas.contains(where: { $0.id == seleccion }) { componer() } }

    private func tomar(_ id: String?) {
        seleccion = id
        edicion = vivo(id); original = edicion
    }

    func mover(_ n: Int) {
        let e = lineas.compactMap { $0.elemento?.id }
        guard !e.isEmpty else { return }
        let i = e.firstIndex { $0 == seleccion } ?? (n > 0 ? -1 : e.count)
        elegir(e[min(max(i + n, 0), e.count - 1)])
    }

    func escribirTitulo() { if edicion != nil { pideTitulo += 1 } }
    func escapar() { cierra += 1; soltarTexto() }
    private var conCursor: Bool { NSApp.keyWindow?.firstResponder is NSText }
    private func soltarTexto() { if conCursor { NSApp.keyWindow?.makeFirstResponder(nil) } }

    /// Un campo a medio escribir anota lo suyo al perder el cursor: hay que dejarle antes de cambiar de recordatorio.
    func alSoltarTexto(_ accion: @escaping @MainActor () -> Void) {
        guard conCursor else { return accion() }
        soltarTexto()
        trasPintar(accion)
    }

    // MARK: Cambiar

    /// Se ve al momento y se guarda al parar un instante.
    func editar(_ cambio: (inout Elemento) -> Void) {
        guard var e = edicion, e.modificable else { return }
        cambio(&e)
        guard e != edicion else { return }
        let recoloca = e.inicio != edicion?.inicio || e.sinHora != edicion?.sinHora || e.coleccion != edicion?.coleccion || e.prioridad != edicion?.prioridad
        cambios += 1
        withAnimation(.suave) {
            edicion = e
            poner(e)
            if recoloca || e.titulo == original?.titulo { componer() } else { escribir(e) }
        }
        guardado?.cancel()
        guardado = Task {
            try? await Task.sleep(for: .milliseconds(700))
            if !Task.isCancelled { guardar(final: false) }
        }
    }

    /// Mientras se escribe el título, la línea no cambia de sitio aunque cambie el orden alfabético.
    private func escribir(_ e: Elemento) {
        if let i = lineas.firstIndex(where: { $0.id == e.id }) { lineas[i].cosa = .elemento(e) }
    }

    func guardarYa() { guardar(final: true) }

    private func guardar(final: Bool) {
        guardado?.cancel()
        guard let e = edicion, let antes = original else { return }
        var limpio = e
        limpio.titulo = e.titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        if limpio.titulo.isEmpty { limpio.titulo = antes.titulo }
        if limpio.notas?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == true { limpio.notas = nil }
        if final, limpio != e { edicion = limpio; poner(limpio); escribir(limpio) }
        guard limpio != antes else { return }
        cambios += 1
        do {
            let hecho = try fuente.guardarRecordatorio(limpio, original: antes)
            limpio.id = hecho.id; limpio.externo = hecho.externo
            original = limpio
        } catch { fallar(error) }
    }

    /// Lo devuelve ya cambiado, para que Hoy lo pinte igual.
    func completar(_ e: Elemento) -> Elemento {
        if e.id == edicion?.id { guardarYa() }
        let antes = vivo(e.id) ?? e
        guard antes.modificable else { avisar("Esa lista es de solo lectura."); return antes }
        var nuevo = antes
        nuevo.hecho.toggle()
        nuevo.completado = nuevo.hecho ? .now : nil
        cambios += 1
        calma = .now + 0.9
        withAnimation(.vivo) {
            poner(nuevo)
            if edicion?.id == nuevo.id { edicion = nuevo; original = nuevo }
            componer()
        }
        do { _ = try fuente.guardarRecordatorio(nuevo, original: antes) } catch { fallar(error); return antes }
        return nuevo
    }

    @discardableResult func crear(_ e: Elemento, etiquetas t: [String] = [], alarma: Bool = false) throws -> Elemento {
        guardarYa()
        let e = try fuente.crearRecordatorio(e)
        let usadas = (UserDefaults.standard.stringArray(forKey: "listasUsadas") ?? []).filter { $0 != e.coleccion.id }
        UserDefaults.standard.set(Array(([e.coleccion.id] + usadas).prefix(3)), forKey: "listasUsadas")
        cambios += 1
        withAnimation(.suave) { todos.append(e); tomar(e.id); componer() }
        if !t.isEmpty || alarma { cambiarAnexo(e) { a in a.etiquetas = t.map(normal); a.alarma = alarma } }
        alCambiar()
        return e
    }

    // MARK: Planificar

    /// Escribe de una vez lo planificado y devuelve cómo deshacerlo. Si algo falla, lo ya escrito vuelve a como estaba.
    func planificar(_ c: [(antes: Elemento, despues: Elemento, minutos: Int, bloque: UUID?)]) throws -> @MainActor () throws -> Void {
        guardarYa()
        var hechos: [(antes: Elemento, ahora: Elemento, anexo: Anexo?)] = []
        let volver: @MainActor ([(antes: Elemento, ahora: Elemento, anexo: Anexo?)]) throws -> Void = { [self] lista in
            guardarYa()
            for h in lista {
                try sustituir(h.ahora, por: h.antes)
                cambiarAnexo(h.antes) { $0.minutos = h.anexo?.minutos; $0.bloque = h.anexo?.bloque }
            }
            withAnimation(.suave) { componer() }
        }
        do {
            for x in c {
                let antes = vivo(x.antes.id) ?? x.antes, anexo = anexo(antes)
                var nuevo = antes
                nuevo.inicio = x.despues.inicio; nuevo.sinHora = x.despues.sinHora; nuevo.avisos = x.despues.avisos
                nuevo = try sustituir(antes, por: nuevo)
                hechos.append((antes, nuevo, anexo))
                cambiarAnexo(nuevo) { $0.minutos = x.minutos; $0.bloque = x.bloque }
            }
        } catch { try? volver(hechos); throw error }
        withAnimation(.suave) { componer() }
        return { [hechos] in try volver(hechos) }
    }

    @discardableResult private func sustituir(_ antes: Elemento, por nuevo: Elemento) throws -> Elemento {
        var n = nuevo
        cambios += 1
        let h = try fuente.guardarRecordatorio(nuevo, original: antes)
        n.id = h.id; n.externo = h.externo
        poner(n)
        if edicion?.id == n.id { edicion = n; original = n }
        return n
    }

    /// Cambia la hora o el día sin elegirlo, y dice hasta cuándo.
    func posponer(_ e: Elemento, _ cambio: (Elemento) -> Elemento) {
        guard e.modificable else { return avisar("Esa lista es de solo lectura.") }
        guardarYa(); zanjar()
        guard let antes = vivo(e.id) else { return }
        do {
            let n = try withAnimation(.suave) { let n = try sustituir(antes, por: cambio(antes)); componer(); return n }
            alCambiar()
            mostrar(Aviso(texto: "Pospuesto: \(Cuando.texto(n.inicio ?? .now, conHora: !n.sinHora, ahora: .now).lowercased())") { [self] in try sustituir(n, por: antes); componer() })
        } catch { fallar(error) }
    }

    /// Lo borra ya, sin preguntar ni avisar.
    func quitar(_ e: Elemento) throws {
        try fuente.borrarRecordatorio(e)
        cambios += 1
        withAnimation(.suave) { todos.removeAll { $0.id == e.id }; if seleccion == e.id { tomar(nil) }; componer() }
        alCambiar()
    }

    func eliminar(_ e: Elemento, _ texto: String = "Recordatorio eliminado", alVolver: @escaping @MainActor () -> Void = {}) {
        guard e.modificable else { return avisar("Esa lista es de solo lectura.") }
        guardarYa()
        let visibles = lineas.compactMap { $0.elemento?.id }, i = visibles.firstIndex(of: e.id) ?? 0
        let vecino = visibles.indices.contains(i + 1) ? visibles[i + 1] : i > 0 ? visibles[i - 1] : nil
        aplazar(Borrado(ids: [e.id]) { [self] in
            try fuente.borrarRecordatorio(e)
            anexos.lista.filter { $0.es(de: e) }.forEach { anexos.borrar($0) }
        }, texto, vecino: e.id == seleccion ? vecino : seleccion) { [self] in alVolver(); tomar(e.id) }
    }

    func eliminarSeleccion() { if let e = edicion { eliminar(e) } }

    // MARK: Listas

    /// Devuelve la lista creada, o nada si no se ha podido.
    func crearLista(_ nombre: String, _ tinte: Tinte) -> Coleccion? {
        do {
            let l = try fuente.crearLista(nombre: nombre, tinte: tinte)
            listas = fuente.listas().filter { $0.id != borrado?.lista }
            return l
        } catch { fallar(error); return nil }
    }

    func guardarLista(_ l: Coleccion) {
        guard let antes = listas.first(where: { $0.id == l.id }), antes != l else { return }
        guardarYa()
        do {
            try fuente.guardarLista(l)
            cambios += 1
            withAnimation(.suave) {
                listas = fuente.listas().filter { $0.id != borrado?.lista }
                let vestir = { (e: Elemento) -> Elemento in
                    var e = e
                    if e.coleccion.id == l.id { e.coleccion = l }
                    return e
                }
                todos = todos.map(vestir); antiguos = antiguos.map(vestir)
                tomar(seleccion); componer()
            }
            alCambiar()
        } catch { fallar(error) }
    }

    func eliminarLista(_ l: Coleccion) {
        guard listas.count > 1 else { return avisar("Es tu única lista. Crea otra antes de eliminarla.") }
        guard l.editable else { return avisar("Esa lista no se puede eliminar.") }
        guardarYa()
        let n = pendientes[l.id] ?? 0, era = lista == l.id
        let suyos = (todos + antiguos).filter { $0.coleccion.id == l.id }
        aplazar(Borrado(lista: l.id) { [self] in
            try fuente.borrarLista(l)
            anexos.lista.filter { a in suyos.contains { a.es(de: $0) } }.forEach { anexos.borrar($0) }
        }, n == 0 ? "Lista eliminada" : "Lista eliminada, con \(n) \(n == 1 ? "recordatorio" : "recordatorios")", vecino: seleccion) { [self] in
            listas = fuente.listas()
            if era { vista = .lista(l.id) }
        }
    }

    // MARK: Subtareas

    func anexo(_ e: Elemento) -> Anexo? {
        if let x = e.externo, let a = porExterno[x] { return a }
        return porLocal[e.id].flatMap { $0.es(de: e) ? $0 : nil }
    }
    func subtareas(_ e: Elemento) -> [Subtarea] { anexo(e)?.subtareas ?? [] }
    func etiquetas(_ e: Elemento) -> [String] { anexo(e)?.etiquetas ?? [] }

    func cambiarAnexo(_ e: Elemento, _ cambio: (inout Anexo) -> Void) {
        var a = anexo(e) ?? Anexo(local: e.id, externo: e.externo)
        let antes = a
        cambio(&a)
        guard a != antes else { return }
        a.local = e.id; a.externo = e.externo ?? a.externo
        withAnimation(.vivo) { a.vacio ? anexos.borrar(a) : anexos.guardar(a) }
    }
    func cambiarSubtareas(_ e: Elemento, _ cambio: (inout [Subtarea]) -> Void) { cambiarAnexo(e) { cambio(&$0.subtareas) } }

    /// Los pendientes que tienen que sonar.
    var conAlarma: [Elemento] { todos.filter { !oculto($0) && !$0.hecho && !$0.sinHora && $0.inicio != nil && anexo($0)?.alarma == true } }

    // MARK: Etiquetas

    /// «#Rápido» y «rápido» son la misma si ya existe una de ellas.
    private func normal(_ t: String) -> String {
        let t = t.trimmingCharacters(in: CharacterSet(charactersIn: "# ").union(.whitespacesAndNewlines))
        return conocidas.first { $0.sencillo == t.sencillo } ?? t
    }

    func alternar(_ etiqueta: String, en e: Elemento) {
        let t = normal(etiqueta)
        guard !t.isEmpty else { return }
        cambiarAnexo(e) { a in if a.etiquetas.contains(t) { a.etiquetas.removeAll { $0 == t } } else { a.etiquetas.append(t) } }
    }
    /// Escribir una que ya tiene no la quita.
    func poner(_ etiqueta: String, en e: Elemento) { if !etiquetas(e).contains(normal(etiqueta)) { alternar(etiqueta, en: e) } }

    func eliminarEtiqueta(_ t: String) {
        let suyos = anexos.lista.filter { $0.etiquetas.contains(t) }
        for var a in suyos { a.etiquetas.removeAll { $0 == t }; a.vacio ? anexos.borrar(a) : anexos.guardar(a) }
        conocidas.removeAll { $0 == t }
        zanjar()
        mostrar(Aviso(texto: "Etiqueta «\(t)» eliminada") { [self] in
            // Mientras tanto pueden haber cambiado: solo se devuelve la etiqueta.
            for antes in suyos {
                var a = anexos.lista.first { $0.id == antes.id } ?? Anexo(id: antes.id, local: antes.local, externo: antes.externo)
                a.etiquetas = antes.etiquetas
                anexos.guardar(a)
            }
        })
    }

    // MARK: Secciones

    func nuevaSeccion() {
        guard let l = listaActual else { return }
        if orden != .lista { ver(.lista) }
        withAnimation(.suave) {
            escribiendo = Apartado(lista: l.id, nombreLista: l.nombre, nombre: "", orden: (secciones.map(\.orden).max() ?? -1) + 1)
            componer()
        }
    }
    func renombrar(_ s: Apartado) { withAnimation(.suave) { escribiendo = s; componer() } }

    /// Sin nombre, una nueva se descarta y una que ya estaba se queda como estaba.
    func terminarSeccion(_ nombre: String) {
        guard var s = escribiendo else { return }
        s.nombre = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        withAnimation(.suave) {
            escribiendo = nil
            if !s.nombre.isEmpty { apartados.guardar(s) }
            componer()
        }
    }
    func plegar(_ s: Apartado) { var s = s; s.plegado.toggle(); guardarYa(); apartados.guardar(s) }

    func mover(_ s: Apartado, _ n: Int) {
        var t = secciones
        guard let i = t.firstIndex(where: { $0.id == s.id }), t.indices.contains(i + n) else { return }
        t.swapAt(i, i + n)
        for (k, var x) in t.enumerated() where x.orden != k { x.orden = k; apartados.guardar(x) }
    }

    /// Lo que tenía dentro se queda en la lista, sin sección.
    func eliminar(_ s: Apartado) {
        apartados.borrar(s)
        zanjar()
        mostrar(Aviso(texto: "Sección eliminada") { [self] in apartados.guardar(s) })
    }

    func poner(_ e: Elemento, en s: Apartado?) { cambiarAnexo(e) { $0.apartado = s?.id } }

    // MARK: Listas inteligentes

    /// Sin decir cuál, una nueva.
    func editar(filtro f: Filtro?) {
        guardarYa()
        withAnimation(.amplio) {
            if let f { vista = .filtro(f.id) }
            borrador = f ?? Filtro(color: filtros.lista.count % Periodo.paleta.count, plazo: .semana)
            conAntiguos = false; antiguos = []; componer()
        }
    }
    func cambiar(_ cambio: (inout Filtro) -> Void) {
        guard var f = borrador else { return }
        cambio(&f)
        withAnimation(.suave) { borrador = f; componer() }
    }
    func soltarFiltro() { withAnimation(.amplio) { borrador = nil; componer() } }
    func guardarFiltro() {
        guard var f = borrador, !f.vacio else { return }
        f.nombre = f.nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        if f.nombre.isEmpty { f.nombre = "Lista inteligente" }
        withAnimation(.amplio) { borrador = nil; vista = .filtro(f.id); filtros.guardar(f); componer() }
    }
    func eliminar(_ f: Filtro) {
        let era = vista == .filtro(f.id)
        withAnimation(.amplio) { borrador = nil; filtros.borrar(f); componer() }
        zanjar()
        mostrar(Aviso(texto: "Lista inteligente eliminada") { [self] in
            filtros.guardar(f)
            if era { vista = .filtro(f.id); componer() }
        })
    }

    // MARK: Avisos y deshacer

    private func aplazar(_ b: Borrado, _ texto: String, vecino: String?, alVolver: @escaping @MainActor () -> Void) {
        zanjar()
        cambios += 1
        withAnimation(.suave) {
            borrado = b
            listas.removeAll { $0.id == b.lista }
            if lista == b.lista, b.lista != nil { vista = .todo }
            tomar(vecino)
            componer()
        }
        alCambiar()
        mostrar(Aviso(texto: texto) { [self] in
            borrado = nil
            cambios += 1
            alVolver()
            componer()
        })
    }

    /// Borra de verdad lo que estaba esperando.
    func zanjar() {
        guard let b = borrado else { return }
        borrado = nil
        cambios += 1
        do {
            try b.hacer()
            let quedan = { (e: Elemento) in !b.ids.contains(e.id) && e.coleccion.id != b.lista }
            todos = todos.filter(quedan); antiguos = antiguos.filter(quedan)
        } catch {
            fallar(error)
            alCambiar()
        }
    }

    /// Al cerrar la app o cambiar de cuenta no debe quedar nada a medias.
    func terminar() { guardarYa(); zanjar() }

    private func fallar(_ error: any Error) {
        avisar(error.localizedDescription)
        Task { original = edicion; await recargar() }
    }

    func avisar(_ texto: String) { zanjar(); mostrar(Aviso(texto: texto)) }

    private func mostrar(_ a: Aviso) {
        withAnimation(.suave) { aviso = a }
        Task {
            try? await Task.sleep(for: .seconds(6))
            guard aviso?.id == a.id else { return }
            withAnimation(.suave) { aviso = nil }
            zanjar()
        }
    }

    func deshacer() {
        guard let accion = aviso?.deshacer else { return }
        withAnimation(.suave) { aviso = nil; try? accion() }
        alCambiar()
    }
}
