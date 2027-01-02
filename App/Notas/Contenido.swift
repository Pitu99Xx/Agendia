import AppKit
import Nucleo
import SwiftUI

// Lo que no es texto: las tablas, los archivos y las plantillas.

extension Cuaderno {
    // MARK: Tablas

    struct MenuTabla: Equatable {
        enum Eje { case fila, columna }
        var bloque: UUID
        var eje: Eje
        var id: UUID
    }
    func cerrarMenuTabla() { withAnimation(.easeOut(duration: 0.14)) { menuTabla = nil } }

    func tabla(_ id: UUID) -> Tabla? { pagina?.bloques.first { $0.id == id }?.tabla }
    func cambiar(tabla id: UUID, _ curva: Animation? = .vivo, _ f: (inout Tabla) -> Void) {
        cambiar(curva) { n in if let i = n.bloques.firstIndex(where: { $0.id == id }), var t = n.bloques[i].tabla { f(&t); n.bloques[i].tabla = t } }
    }

    func insertarTabla(en id: UUID) {
        let t = Tabla()
        cambiar { _ = $0.insertar(Bloque(.tabla, tabla: t), en: id) }
        if let b = pagina?.bloques.first(where: { $0.tabla == t }), let s = t.sitio(0, 0) { pedir(.celda(b.id, s)) }
    }

    /// El tabulador y las flechas a los lados. Con `creando`, al final de la última fila sale otra.
    func pasarCelda(_ id: UUID, _ s: Tabla.Sitio, _ n: Int, creando: Bool = false) -> Bool {
        guard let t = tabla(id) else { return true }
        if let v = t.siguiente(s, n) { pedir(.celda(id, v), n > 0 ? .principio : .final); return true }
        guard n > 0, creando else { return saltar(.celda(id, s), n, x: nil) }
        cambiar(tabla: id) { $0.anadirFila() }
        if let t = tabla(id), let v = t.sitio(t.filas.count - 1, 0) { pedir(.celda(id, v)) }
        return true
    }
    func subirCelda(_ id: UUID, _ s: Tabla.Sitio, _ n: Int, x: Double?) -> Bool {
        guard let v = tabla(id)?.vecina(s, n) else { return saltar(.celda(id, s), n, x: x) }
        pedir(.celda(id, v), x.map { .linea(x: $0, arriba: n > 0) } ?? .final)
        return true
    }
    /// Intro baja una fila, y la añade si es la última. En una vacía al final, sale de la tabla: como en las listas.
    func introCelda(_ id: UUID, _ s: Tabla.Sitio) {
        guard let t = tabla(id) else { return }
        if let v = t.vecina(s, 1) { return pedir(.celda(id, v)) }
        if t.filas.count > 2, t.filas.last?.vacia == true {
            cambiar { n in
                guard let i = n.bloques.firstIndex(where: { $0.id == id }) else { return }
                n.bloques[i].tabla?.quitar(fila: s.fila)
                if !n.bloques.indices.contains(i + 1) || !n.bloques[i + 1].clase.escribe { n.bloques.insert(Bloque(), at: i + 1) }
            }
            if let b = pagina?.bloques, let i = b.firstIndex(where: { $0.id == id }) { pedir(.bloque(b[i + 1].id), .principio) }
            return
        }
        cambiar(tabla: id) { $0.anadirFila() }
        if let v = tabla(id)?.vecina(s, 1) { pedir(.celda(id, v)) }
    }

    // MARK: Archivos

    /// En una línea, que se aprovecha si está vacía, o delante de un bloque. Sin bloque, al final.
    enum Destino { case en(UUID), antes(UUID?) }

    /// La primera vez hay que elegir la carpeta; lo que se iba a hacer espera.
    func conCarpeta(_ f: @escaping () -> Void) {
        if carpeta.url != nil { return f() }
        luego = f
        NSApp.keyWindow?.makeFirstResponder(nil)
        withAnimation(.suave) { preguntaCarpeta = true }
    }
    func pedirCarpeta() { conCarpeta {} }
    func responderCarpeta(_ si: Bool) {
        if si, !carpeta.elegir() { return }
        let f = luego
        luego = nil
        withAnimation(.suave) { preguntaCarpeta = false }
        if si { f?() }
    }
    func cambiarCarpeta() {
        let antes = carpeta.url
        guard carpeta.elegir(), let antes else { return }
        let usados = Set((lista + plantillas).flatMap { $0.adjuntos.map(\.archivo) })
        Task { await carpeta.traer(usados, de: antes); avisar(Aviso(texto: "Tus archivos se guardan en «\(carpeta.nombre)»")) }
    }

    func elegirArchivos(_ d: Destino) {
        conCarpeta { [self] in
            let p = NSOpenPanel()
            p.allowsMultipleSelection = true; p.canChooseDirectories = false; p.prompt = "Añadir"
            guard p.runModal() == .OK else { if case .en(let id) = d { pedir(.bloque(id)) }; return }
            meter(p.urls.map { .archivo($0) }, d)
        }
    }

    /// Copia lo que llega a la carpeta y lo pone en la página en la que se estaba.
    func meter(_ cosas: [Portapapeles.Cosa], _ d: Destino) {
        guard !cosas.isEmpty, pagina?.base == nil, let nota = pagina?.id else { return }
        conCarpeta { [self] in
            Task {
                let lento = Task { try await Task.sleep(for: .seconds(1)); avisar(Aviso(texto: "Copiando…")) }
                var nuevos: [Bloque] = [], fallan = 0
                for c in cosas {
                    do {
                        let a = switch c { case .archivo(let u): try await carpeta.guardar(u); case .datos(let x, let n): try await carpeta.guardar(x, nombre: n) }
                        nuevos.append(Bloque(a.ancho > 0 ? .imagen : .archivo, adjunto: a))
                    } catch { fallan += 1 }
                }
                lento.cancel()
                if fallan > 0 { avisar(Aviso(texto: fallan == 1 ? "Un archivo no se ha podido copiar" : "\(fallan) archivos no se han podido copiar")) }
                if !nuevos.isEmpty { poner(nuevos, en: nota, d) }
            }
        }
    }

    private func poner(_ nuevos: [Bloque], en id: UUID, _ d: Destino) {
        guard pagina?.id == id else {
            // Se ha ido a otra página mientras se copiaba.
            if var n = nota(id) { n.meter(nuevos, antesDe: nil); n.cambiada = Date(timeIntervalSince1970: Date.now.timeIntervalSince1970.rounded()); paginas.guardar(n) }
            return
        }
        cambiar(.suave) { n in
            guard case .en(let b) = d, let i = n.bloques.firstIndex(where: { $0.id == b }) else {
                if case .antes(let b) = d { n.meter(nuevos, antesDe: b) } else { n.meter(nuevos, antesDe: nil) }
                return
            }
            let sigue = n.bloques.indices.contains(i + 1) ? n.bloques[i + 1].id : nil
            // Si es la última, la línea vacía se queda detrás para seguir escribiendo.
            if n.bloques[i].vacio, sigue != nil { n.bloques.remove(at: i) }
            n.meter(nuevos, antesDe: sigue)
        }
        if case .en = d, let b = pagina?.bloques, let i = b.lastIndex(where: { x in nuevos.contains { $0.id == x.id } }), b.indices.contains(i + 1), b[i + 1].clase.escribe { pedir(.bloque(b[i + 1].id), .principio) }
    }

    // MARK: Borrarlos también de la carpeta

    struct PreguntaBorrar {
        var titulo: String, detalle: String, todo: String, solo: String
        var archivos: [Adjunto]
        /// Con los archivos que se borran de la carpeta.
        var hacer: ([Adjunto]) -> Void
    }

    /// Si con esto se van archivos que no usa nadie más, antes se pregunta qué hacer con ellos.
    func preguntar(_ quitados: [Adjunto], quedan: [Nota], nota: String? = nil, varios: Bool = false, solo: String? = nil, _ hacer: @escaping ([Adjunto]) -> Void) {
        let a = carpeta.url == nil ? [] : Adjunto.sobran(quitados, quedan: quedan).filter { x in carpeta.archivos.map { $0[x.archivo] != nil } ?? true }
        guard let x = a.first else { return hacer([]) }
        let donde = carpeta.enNube ? "iCloud Drive" : "la carpeta «\(carpeta.nombre)»"
        let peso = Int64(a.reduce(0) { $0 + (carpeta.archivos?[$1.archivo]?.bytes ?? $1.bytes) }).formatted(.byteCount(style: .file))
        let titulo = if let nota { "¿Eliminar «\(nota)»?" } else if varios { "¿Eliminar lo elegido?" } else { x.ancho > 0 ? "¿Eliminar la imagen?" : "¿Eliminar el archivo?" }
        let detalle = a.count == 1 ? "«\(x.archivo)» ocupa \(peso) en \(donde) y no se usa en ninguna otra nota." : "Sus \(a.count) archivos ocupan \(peso) en \(donde) y no se usan en ninguna otra nota."
        preguntaBorrar = PreguntaBorrar(titulo: titulo, detalle: detalle + (a.count == 1 ? " Si lo eliminas, irá a la Papelera." : " Si los eliminas, irán a la Papelera."),
                                        todo: "Eliminar también de \(donde)", solo: solo ?? (nota == nil ? "Solo de la nota" : "Solo la nota"), archivos: a, hacer: hacer)
    }

    func quitar(_ ids: Set<UUID>) {
        guard var p = pagina else { return }
        let fuera = p.bloques.filter { ids.contains($0.id) }
        p.bloques.removeAll { ids.contains($0.id) }
        preguntar(fuera.compactMap(\.adjunto), quedan: (lista + plantillas).filter { $0.id != p.id } + [p], varios: fuera.count > 1) { [self] a in
            guard pagina?.id == p.id else { return }
            let n = min(atras.count, 199)
            eliminar(bloques: ids)
            guard !a.isEmpty else { return }
            avisar(Aviso(texto: a.count == 1 ? "«\(a[0].archivo)» está en la Papelera" : "\(a.count) archivos están en la Papelera", deshacer: { [self] in
                guard pagina?.id == p.id else { return }
                while atras.count > n { deshacer() }
            }))
            tirar(a)
        }
    }

    func tirar(_ a: [Adjunto]) {
        guard !a.isEmpty else { return }
        let t = carpeta.tirar(a.map(\.archivo))
        Task { let n = await t.value; if n > 0 { avisar(Aviso(texto: n == 1 ? "Un archivo no se ha podido eliminar de la carpeta" : "\(n) archivos no se han podido eliminar de la carpeta")) } }
    }
    /// Lo que vuelve a la nota vuelve también a la carpeta.
    func rescatar(_ n: Nota) {
        let a = Set(n.adjuntos.map(\.archivo))
        guard carpeta.tirado(a) else { return }
        let t = carpeta.rescatar(a)
        Task { if let f = await t.value.first { avisar(Aviso(texto: "«\(f)» sigue en la Papelera: sácalo desde el Finder")) } }
    }

    func abrirArchivo(_ b: Bloque) { if let a = b.adjunto, let u = carpeta.lista(a.archivo) { NSWorkspace.shared.open(u) } else if let a = b.adjunto { carpeta.bajar(a.archivo) } }
    func ensenarEnFinder(_ a: Adjunto) { if let u = carpeta.ruta(a.archivo) { NSWorkspace.shared.activateFileViewerSelecting([u]) } }
    /// La barra espaciadora, con un archivo elegido.
    func verRapido(_ b: Bloque? = nil) {
        guard let a = (b ?? pagina?.bloques.first { elegidos.contains($0.id) })?.adjunto else { return }
        if let u = carpeta.lista(a.archivo) { vistaRapida = u } else { carpeta.bajar(a.archivo) }
    }
    /// Todos los de la página: en la vista rápida se pasa de uno a otro.
    var paraVer: [URL] { pagina?.bloques.compactMap { $0.adjunto.flatMap { carpeta.lista($0.archivo) } } ?? [] }

    /// Ha cambiado de nombre o de sitio: se dice cuál es.
    func buscarArchivo(_ b: Bloque) {
        guard let nota = pagina?.id else { return }
        conCarpeta { [self] in
            let p = NSOpenPanel()
            p.canChooseDirectories = false; p.prompt = "Es este"; p.directoryURL = carpeta.url
            guard p.runModal() == .OK, let u = p.url else { return }
            Task {
                guard var a = try? await carpeta.guardar(u) else { return avisar(Aviso(texto: "El archivo no se ha podido copiar")) }
                guard pagina?.id == nota else { return }
                a.tamano = b.adjunto?.tamano ?? a.tamano
                cambiar { n in if let i = n.bloques.firstIndex(where: { $0.id == b.id }) { n.bloques[i].adjunto = a; n.bloques[i].clase = a.ancho > 0 ? .imagen : .archivo } }
            }
        }
    }
    func medir(_ id: UUID, _ t: Adjunto.Tamano) { cambiar(.amplio) { n in if let i = n.bloques.firstIndex(where: { $0.id == id }) { n.bloques[i].adjunto?.tamano = t } } }

    // MARK: Lo que se arrastra desde fuera y lo que se pega

    /// `y`, en la ventana y hacia abajo.
    func apuntar(_ y: Double) {
        guard let b = pagina?.bloques else { return }
        var i = 0, arriba = techo
        for x in b { let h = altos[x.id] ?? 28; if y < arriba + h / 2 { break }; arriba += h; i += 1 }
        if hueco != i { if hueco != nil { Toque.dia() }; withAnimation(.vivo) { hueco = i } }
    }
    func dejarDeApuntar() { if hueco != nil { withAnimation(.easeOut(duration: 0.15)) { hueco = nil } } }
    func soltar(_ p: NSPasteboard) -> Bool {
        let c = Portapapeles.leer(p), b = pagina?.bloques ?? [], i = hueco ?? b.count
        dejarDeApuntar()
        guard !c.isEmpty else { return false }
        meter(c, .antes(b.indices.contains(i) ? b[i].id : nil))
        return true
    }

    /// Lo que no es texto corriente. Dice si se ha encargado.
    func pegar(_ p: NSPasteboard, en c: Campo, _ r: NSRange) -> Bool {
        if let b = Portapapeles.bloques(p) { return pegar(b, en: c, r) }
        let x = Portapapeles.leer(p)
        guard !x.isEmpty else { return false }
        if let id = c.dueno { meter(x, .en(id)) } else { meter(x, .antes(pagina?.bloques.first?.id)) }
        return true
    }
    /// Con bloques elegidos, debajo del último.
    func pegarDetras() {
        guard let b = pagina?.bloques, let i = b.lastIndex(where: { elegidos.contains($0.id) }) else { return }
        let sigue = b.indices.contains(i + 1) ? b[i + 1].id : nil, p = NSPasteboard.general, x = Portapapeles.leer(p)
        if Portapapeles.bloques(p) == nil, !x.isEmpty { return meter(x, .antes(sigue)) }
        let nuevos = Portapapeles.bloques(p) ?? p.string(forType: .string).map(Bloque.partir) ?? []
        guard !nuevos.isEmpty else { return }
        cambiar(.suave) { $0.meter(nuevos, antesDe: sigue) }
        elegir(Set(nuevos.map(\.id)))
    }

    // MARK: Plantillas

    /// Todavía no se ha escrito nada: se puede empezar con una plantilla.
    var enBlanco: Bool { pagina.map { !$0.plantilla && $0.base == nil && !esFicha($0) && $0.titulo.isEmpty && $0.bloques.allSatisfy(\.vacio) && insercion == nil } ?? false }

    func usar(_ p: Plantilla) {
        guard let id = pagina?.id else { return }
        let n = atras.count
        cambiar(.suave) { $0.titulo = p.titulo(.now); $0.bloques = p.copia }
        if let b = pagina?.bloques.first(where: { $0.clase.escribe && $0.texto.isEmpty }) { pedir(.bloque(b.id)) } else { pedir(.titulo) }
        avisar(Aviso(texto: "Plantilla «\(p.nombre)»", deshacer: { [self] in
            guard pagina?.id == id else { return }
            while atras.count > n { deshacer() }
            pedir(.titulo)
        }))
    }
    func guardarComoPlantilla(_ id: UUID) {
        guard let n = nota(id)?.limpia else { return }
        guardarYa()
        let p = Nota(titulo: n.nombre, bloques: Plantilla(n).copia, plantilla: true)
        paginas.guardar(p)
        avisar(Aviso(texto: "«\(p.nombre)» ya es una plantilla", deshacer: { [self] in paginas.borrar(p) }))
    }
}

/// Lo que se copia de una página y lo que llega de otras apps.
@MainActor
enum Portapapeles {
    enum Cosa { case archivo(URL), datos(Data, String) }
    static let propio = NSPasteboard.PasteboardType("app.agendia.bloques")
    static let admite: [NSPasteboard.PasteboardType] = [.fileURL, .png, .tiff]

    /// En Agendia se pega tal cual; en otra app, el texto o los archivos.
    static func poner(_ b: [Bloque], texto: String, archivos: [URL]) {
        let p = NSPasteboard.general, i = NSPasteboardItem()
        i.setString(texto, forType: .string)
        if let d = try? JSONEncoder().encode(b) { i.setData(d, forType: propio) }
        let solo = archivos.count == b.count ? archivos : []
        if let u = solo.first { i.setString(u.absoluteString, forType: .fileURL) }
        p.clearContents()
        p.writeObjects([i] + solo.dropFirst().map { $0 as NSURL })
    }
    static func bloques(_ p: NSPasteboard) -> [Bloque]? {
        guard let d = p.data(forType: propio), let b = try? JSONDecoder().decode([Bloque].self, from: d), !b.isEmpty else { return nil }
        return b.map { var x = $0; x.id = UUID(); x.vinculo?.id = UUID(); return x }
    }

    /// Hay algo que no es texto. Muchas apps añaden una imagen de lo que se copia: si hay texto, manda el texto.
    static func trae(_ p: NSPasteboard) -> Bool {
        if p.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) { return true }
        guard p.availableType(from: [.png, .tiff]) != nil else { return false }
        return p.string(forType: .string).map { $0.isEmpty || !$0.contains(where: \.isWhitespace) && $0.contains("://") } ?? true
    }
    static func leer(_ p: NSPasteboard) -> [Cosa] {
        guard trae(p) else { return [] }
        let u = (p.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []).filter { u in
            // Las carpetas no; un documento de Pages lo parece, pero no lo es.
            let v = try? u.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
            return v?.isDirectory != true || v?.isPackage == true
        }
        if !u.isEmpty { return u.map { .archivo($0) } }
        guard let d = p.data(forType: .png) ?? p.data(forType: .tiff).flatMap({ NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }) else { return [] }
        return [.datos(d, "Imagen del \(Date.now.formatted(.dateTime.day().month(.wide))).png")]
    }
}
