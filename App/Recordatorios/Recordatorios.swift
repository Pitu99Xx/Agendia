import AppKit
import Nucleo
import Observation
import SwiftUI

/// Lo que se ve en Recordatorios y en las listas de la barra lateral, y todo lo que lo cambia.
@MainActor @Observable
final class Recordatorios {
    /// Una línea de la pantalla. Se sabe dónde cae, así la marca de selección puede deslizarse hasta ella.
    struct Linea: Identifiable, Equatable {
        enum Cosa: Equatable { case titulo(String, Tinte?), elemento(Elemento), pie }
        var id: String
        var cosa: Cosa
        var y: Double
        var alto: Double { switch cosa { case .titulo: 38; case .elemento: 40; case .pie: 52 } }
        var elemento: Elemento? { if case .elemento(let e) = cosa { e } else { nil } }
    }

    /// Lo borrado desaparece ya, pero se borra de verdad al irse el aviso: hasta entonces, deshacer lo deja intacto.
    private struct Borrado { var ids: Set<String> = []; var lista: String?; var hacer: @MainActor () throws -> Void }

    private let fuente: any FuenteRecordatorios
    let anexos = Anexos()
    private(set) var listas: [Coleccion] = []
    /// Lo pendiente y lo completado hoy.
    private var todos: [Elemento] = []
    /// Lo completado antes de hoy. Solo se carga si se pide.
    private var antiguos: [Elemento] = []
    private(set) var conAntiguos = false
    private(set) var lineas: [Linea] = []
    private(set) var pendientes: [String: Int] = [:]
    /// La lista que se está viendo, o ninguna si se ven todas.
    private(set) var lista: String?
    private(set) var orden = Agrupacion.lista
    private(set) var seleccion: String?
    /// Lo elegido, con lo que se está escribiendo en el panel.
    private(set) var edicion: Elemento?
    /// Cómo está guardado.
    private(set) var original: Elemento?
    private(set) var aviso: Aviso?
    private(set) var cargado = false
    /// Cambian para pedir a la vista que ponga el cursor en un sitio o lo quite.
    private(set) var pideNuevo = 0
    private(set) var pideTitulo = 0
    private(set) var cierra = 0
    /// Lo que se acaba de completar se queda un momento a la vista antes de volver a leer.
    @ObservationIgnored private(set) var calma = Date.distantPast
    @ObservationIgnored private var borrado: Borrado?
    /// Cambia con cada cosa que se toca: una lectura que empezó antes ya no sirve.
    @ObservationIgnored private var cambios = 0
    @ObservationIgnored private var guardado: Task<Void, Never>?
    /// Para que Hoy se entere de lo que se borra o se recupera aquí.
    @ObservationIgnored var alCambiar: () -> Void = {}

    init(fuente: any FuenteRecordatorios) { self.fuente = fuente }

    var total: Int { lista.map { pendientes[$0] ?? 0 } ?? pendientes.values.reduce(0, +) }
    var listaActual: Coleccion? { listas.first { $0.id == lista } }
    /// Dónde irá lo que se cree.
    var destino: Coleccion? { listaActual ?? listas.first { $0.id == fuente.listaHabitual?.id } ?? listas.first(where: \.editable) }
    var puedeDeshacer: Bool { aviso?.deshacer != nil }

    // MARK: Leer

    func recargar() async {
        listas = fuente.listas().filter { $0.id != borrado?.lista }
        if let lista, !listas.contains(where: { $0.id == lista }) { self.lista = nil }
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
        let vivos = todos.filter { !oculto($0) }
        pendientes = Dictionary(grouping: vivos.filter { !$0.hecho }, by: \.coleccion.id).mapValues(\.count)
        let mio = { [lista] (e: Elemento) in lista == nil || e.coleccion.id == lista }
        var l: [Linea] = [], y = 0.0
        func anadir(_ id: String, _ c: Linea.Cosa) { l.append(Linea(id: id, cosa: c, y: y)); y += l.last!.alto }
        for g in GrupoRecordatorios.agrupar(vivos.filter(mio), por: orden, listas: listas, ahora: .now) {
            anadir(g.id, .titulo(g.titulo, g.lista?.tinte))
            for e in g.elementos { anadir(e.id, .elemento(e)) }
        }
        if conAntiguos {
            let v = antiguos.filter { a in !oculto(a) && mio(a) && !vivos.contains { $0.id == a.id } }
            if !v.isEmpty { anadir("completados", .titulo("Completados antes de hoy", nil)) }
            for e in v { anadir(e.id, .elemento(e)) }
        }
        anadir("pie", .pie)
        lineas = l
        if !l.contains(where: { $0.id == seleccion && $0.elemento != nil }) { tomar(l.first { $0.elemento != nil }?.id) }
    }

    // MARK: Moverse

    func ver(lista id: String?) {
        guard id != lista else { return }
        alSoltarTexto { [self] in
            guardarYa()
            withAnimation(.amplio) { lista = id; conAntiguos = false; antiguos = []; componer() }
        }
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

    func escribirNuevo() { pideNuevo += 1 }
    func escribirTitulo() { if edicion != nil { pideTitulo += 1 } }
    func escapar() { cierra += 1; soltarTexto() }
    private var escribiendo: Bool { NSApp.keyWindow?.firstResponder is NSText }
    private func soltarTexto() { if escribiendo { NSApp.keyWindow?.makeFirstResponder(nil) } }

    /// Un campo a medio escribir anota lo suyo al perder el cursor: hay que dejarle antes de cambiar de recordatorio.
    private func alSoltarTexto(_ accion: @escaping @MainActor () -> Void) {
        guard escribiendo else { return accion() }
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

    func crear(_ titulo: String) {
        let t = titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        guard let destino else { return avisar("Primero crea una lista, con el «+» de la barra lateral.") }
        guardarYa()
        var e = Elemento(id: "", tipo: .recordatorio, titulo: t, coleccion: destino, sinHora: true)
        do {
            e = try fuente.crearRecordatorio(e)
            cambios += 1
            withAnimation(.suave) { todos.append(e); tomar(e.id); componer() }
        } catch { fallar(error) }
    }

    func eliminar(_ e: Elemento) {
        guard e.modificable else { return avisar("Esa lista es de solo lectura.") }
        guardarYa()
        let visibles = lineas.compactMap { $0.elemento?.id }, i = visibles.firstIndex(of: e.id) ?? 0
        let vecino = visibles.indices.contains(i + 1) ? visibles[i + 1] : i > 0 ? visibles[i - 1] : nil
        aplazar(Borrado(ids: [e.id]) { [self] in
            try fuente.borrarRecordatorio(e)
            anexos.lista.filter { $0.es(de: e) }.forEach { anexos.borrar($0) }
        }, "Recordatorio eliminado", vecino: e.id == seleccion ? vecino : seleccion) { [self] in tomar(e.id) }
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
            if era { lista = l.id }
        }
    }

    // MARK: Subtareas

    func subtareas(_ e: Elemento) -> [Subtarea] { anexos.lista.first { $0.es(de: e) }?.subtareas ?? [] }

    func cambiarSubtareas(_ e: Elemento, _ cambio: (inout [Subtarea]) -> Void) {
        var a = anexos.lista.first { $0.es(de: e) } ?? Anexo(local: e.id, externo: e.externo)
        let antes = a.subtareas
        cambio(&a.subtareas)
        guard a.subtareas != antes else { return }
        a.local = e.id; a.externo = e.externo ?? a.externo
        withAnimation(.vivo) { a.subtareas.isEmpty ? anexos.borrar(a) : anexos.guardar(a) }
    }

    // MARK: Avisos y deshacer

    private func aplazar(_ b: Borrado, _ texto: String, vecino: String?, alVolver: @escaping @MainActor () -> Void) {
        zanjar()
        cambios += 1
        withAnimation(.suave) {
            borrado = b
            listas.removeAll { $0.id == b.lista }
            if lista == b.lista, b.lista != nil { lista = nil }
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
