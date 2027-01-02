import AppKit
import ImageIO
import Nucleo
import Observation
import UniformTypeIdentifiers

/// La carpeta en la que se guardan las imágenes y los archivos de las notas. Se elige una vez; de lo demás no se ve nada.
@MainActor @Observable
final class Carpeta {
    enum Estado: Equatable { case esta, enLaNube, bajando }
    struct Archivo: Equatable, Sendable { var estado: Estado; var bytes: Int; var cambiado: Date }

    private(set) var url: URL?
    /// Lo que hay dentro, por su nombre. Mientras no se ha mirado, no se sabe.
    private(set) var archivos: [String: Archivo]?
    @ObservationIgnored private var bajando: Set<String> = []
    @ObservationIgnored private var mirando = false
    @ObservationIgnored private var otraVez = false
    @ObservationIgnored private let vistas = NSCache<NSString, NSImage>()
    /// Lo que se ha llevado a la Papelera desde que se abrió la app, por si se deshace.
    @ObservationIgnored private var tirados: [String: URL] = [:]
    @ObservationIgnored private var tirando: Set<String> = []
    /// Tirar y devolver van en orden: se puede deshacer antes de que se haya terminado de tirar.
    @ObservationIgnored private var turno: Task<Void, Never>?
    private static let clave = "carpetaDeArchivos"

    init() {
        guard let d = UserDefaults.standard.data(forKey: Self.clave) else { return }
        var vieja = false
        guard let u = try? URL(resolvingBookmarkData: d, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &vieja), u.startAccessingSecurityScopedResource() else { return }
        url = u
        if vieja { recordar(u) }
    }

    var nombre: String { url.map { FileManager.default.displayName(atPath: $0.path) } ?? "" }
    func ruta(_ archivo: String) -> URL? { url?.appending(path: archivo, directoryHint: .notDirectory) }
    var enNube: Bool { url.map { u in Self.nube.map { u.standardizedFileURL.path.hasPrefix($0.standardizedFileURL.path) } ?? false } ?? false }
    /// Está, y se puede abrir ya.
    func lista(_ archivo: String) -> URL? { archivos?[archivo]?.estado == .esta ? ruta(archivo) : nil }

    // MARK: Elegir

    private func recordar(_ u: URL) {
        if let d = try? u.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) { UserDefaults.standard.set(d, forKey: Self.clave) }
    }

    /// iCloud Drive, si está encendido en este Mac.
    private static var nube: URL? {
        guard let casa = getpwuid(getuid())?.pointee.pw_dir else { return nil }
        return URL(filePath: String(cString: casa) + "/Library/Mobile Documents/com~apple~CloudDocs", directoryHint: .isDirectory)
    }

    /// Al elegir iCloud Drive entero se hace dentro la carpeta «Agendia», y solo se recuerda esa.
    func elegir() -> Bool {
        let p = NSOpenPanel()
        p.canChooseFiles = false; p.canChooseDirectories = true; p.canCreateDirectories = true
        p.prompt = "Elegir"; p.message = "Pulsa «Elegir» para guardar los archivos en una carpeta llamada «Agendia», o elige otra."
        p.directoryURL = url ?? Self.nube
        guard p.runModal() == .OK, var u = p.url else { return false }
        if u.standardizedFileURL.path == Self.nube?.standardizedFileURL.path {
            u.append(path: "Agendia", directoryHint: .isDirectory)
            do { try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true) } catch { return false }
        }
        usar(u)
        recordar(u)
        return true
    }

    func usar(_ u: URL) {
        _ = u.startAccessingSecurityScopedResource()
        url = u; archivos = nil; tirados = [:]; vistas.removeAllObjects()
        mirar()
    }

    /// Al cambiar de carpeta, lo que usan las notas se copia a la nueva. Lo de la antigua se queda donde está.
    func traer(_ nombres: Set<String>, de antigua: URL) async {
        guard let url, antigua.standardizedFileURL != url.standardizedFileURL else { return }
        await Task.detached {
            for n in nombres {
                let a = antigua.appending(path: n), b = url.appending(path: n)
                if FileManager.default.fileExists(atPath: a.path), !FileManager.default.fileExists(atPath: b.path) { try? Self.copiar(a, b) }
            }
        }.value
        mirar()
    }

    // MARK: Mirar

    /// Qué hay en la carpeta, sin bajar nada.
    func mirar() {
        guard let url else { return }
        // Lo que ha cambiado mientras se miraba se vuelve a mirar.
        guard !mirando else { otraVez = true; return }
        mirando = true; otraVez = false
        Task {
            let r = await Task.detached { Self.leer(url) }.value
            mirando = false
            guard self.url == url, !otraVez else { return mirar() }
            poner(r)
            // Lo que se está bajando se mira hasta que llega.
            guard !bajando.isEmpty else { return }
            try? await Task.sleep(for: .milliseconds(700))
            mirar()
        }
    }

    private func poner(_ r: [String: Archivo]) {
        var r = r
        bajando = bajando.filter { r[$0]?.estado == .enLaNube }
        for n in bajando { r[n]?.estado = .bajando }
        if r != archivos { archivos = r }
    }

    private nonisolated static func leer(_ url: URL) -> [String: Archivo] {
        let claves: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isDirectoryKey, .isPackageKey, .ubiquitousItemDownloadingStatusKey]
        var r: [String: Archivo] = [:]
        for u in (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(claves), options: .skipsHiddenFiles)) ?? [] {
            guard let v = try? u.resourceValues(forKeys: claves), v.isDirectory != true || v.isPackage == true else { continue }
            r[u.lastPathComponent] = Archivo(estado: v.ubiquitousItemDownloadingStatus == .notDownloaded ? .enLaNube : .esta, bytes: v.fileSize ?? 0, cambiado: v.contentModificationDate ?? .distantPast)
        }
        return r
    }

    func bajar(_ archivo: String) {
        guard archivos?[archivo]?.estado == .enLaNube, let u = ruta(archivo) else { return }
        do { try FileManager.default.startDownloadingUbiquitousItem(at: u) } catch { return }
        bajando.insert(archivo); archivos?[archivo]?.estado = .bajando
        mirar()
    }

    // MARK: Guardar

    /// Copia el archivo a la carpeta. El original se queda donde estaba.
    func guardar(_ origen: URL) async throws -> Adjunto {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        let r = try await Task.detached { [idos = tirando.union(tirados.keys)] in
            // Si ya está dentro, no hace falta otra copia.
            if origen.deletingLastPathComponent().standardizedFileURL == url.standardizedFileURL { return Self.adjunto(origen) }
            let si = origen.startAccessingSecurityScopedResource()
            defer { if si { origen.stopAccessingSecurityScopedResource() } }
            let b = url.appending(path: Adjunto.libre(origen.lastPathComponent) { idos.contains($0) || FileManager.default.fileExists(atPath: url.appending(path: $0).path) })
            try Self.copiar(origen, b)
            return Self.adjunto(b)
        }.value
        apuntar(r)
        return r
    }

    /// Lo que se pega sin que sea un archivo, como una captura.
    func guardar(_ d: Data, nombre: String) async throws -> Adjunto {
        guard let url else { throw CocoaError(.fileNoSuchFile) }
        let r = try await Task.detached { [idos = tirando.union(tirados.keys)] in
            let b = url.appending(path: Adjunto.libre(nombre) { idos.contains($0) || FileManager.default.fileExists(atPath: url.appending(path: $0).path) })
            try Self.coordinar(b) { try d.write(to: $0) }
            return Self.adjunto(b)
        }.value
        apuntar(r)
        return r
    }

    private func apuntar(_ a: Adjunto) {
        archivos = archivos ?? [:]
        archivos?[a.archivo] = Archivo(estado: .esta, bytes: a.bytes, cambiado: .now)
        mirar()
    }

    private nonisolated static func copiar(_ a: URL, _ b: URL) throws {
        var e: NSError?, falla: Error?
        NSFileCoordinator().coordinate(readingItemAt: a, options: [], writingItemAt: b, options: .forReplacing, error: &e) { x, y in
            do { try FileManager.default.copyItem(at: x, to: y) } catch { falla = error }
        }
        if let falla = falla ?? e { throw falla }
    }
    private nonisolated static func coordinar(_ b: URL, _ f: (URL) throws -> Void) throws {
        var e: NSError?, falla: Error?
        NSFileCoordinator().coordinate(writingItemAt: b, options: .forReplacing, error: &e) { x in do { try f(x) } catch { falla = error } }
        if let falla = falla ?? e { throw falla }
    }

    private nonisolated static func adjunto(_ u: URL) -> Adjunto {
        var a = Adjunto(archivo: u.lastPathComponent, bytes: (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        guard UTType(filenameExtension: u.pathExtension)?.conforms(to: .image) == true, let s = CGImageSourceCreateWithURL(u as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any], let w = p[kCGImagePropertyPixelWidth] as? Int, let h = p[kCGImagePropertyPixelHeight] as? Int else { return a }
        // Las fotos del iPhone vienen tumbadas y con la vuelta apuntada aparte.
        let girada = (p[kCGImagePropertyOrientation] as? Int ?? 1) > 4
        a.ancho = girada ? h : w; a.alto = girada ? w : h
        if a.ancho <= 400 { a.tamano = .pequena }
        return a
    }

    // MARK: Eliminar

    /// A la Papelera. Dice cuántos no se han podido llevar.
    func tirar(_ nombres: [String]) -> Task<Int, Never> {
        guard let url else { return Task { nombres.count } }
        tirando.formUnion(nombres)
        let t = Task { [anterior = turno] () -> Int in
            await anterior?.value
            let r = await Task.detached { nombres.map { n in (n, Self.tirar(url.appending(path: n))) } }.value
            tirando.subtract(nombres)
            guard self.url == url else { return 0 }
            var fallan = 0
            for (n, x) in r { switch x { case .success(let u): tirados[n] = u; archivos?[n] = nil; case .failure: fallan += 1 } }
            mirar()
            return fallan
        }
        turno = Task { _ = await t.value }
        return t
    }

    /// Alguno se ha tirado, o se está tirando.
    func tirado(_ nombres: Set<String>) -> Bool { !tirando.isDisjoint(with: nombres) || tirados.keys.contains(where: nombres.contains) }

    /// Vuelven de la Papelera los que se necesiten otra vez. Dice cuáles no han podido.
    func rescatar(_ nombres: Set<String>) -> Task<[String], Never> {
        guard let url else { return Task { [String]() } }
        let t = Task { [anterior = turno] () -> [String] in
            await anterior?.value
            let suyos = tirados.filter { nombres.contains($0.key) }
            guard !suyos.isEmpty, self.url == url else { return [] }
            var faltan: [String] = []
            let r = await Task.detached { suyos.map { n, u in (n, (try? FileManager.default.moveItem(at: u, to: url.appending(path: n))) != nil) } }.value
            for (n, si) in r { tirados[n] = nil; if !si { faltan.append(n) } }
            mirar()
            return faltan
        }
        turno = Task { _ = await t.value }
        return t
    }

    private nonisolated static func tirar(_ u: URL) -> Result<URL?, Error> {
        var e: NSError?, r: Result<URL?, Error> = .success(nil)
        NSFileCoordinator().coordinate(writingItemAt: u, options: .forDeleting, error: &e) { x in
            guard FileManager.default.fileExists(atPath: x.path) else { return }
            var va: NSURL?
            do { try FileManager.default.trashItem(at: x, resultingItemURL: &va); r = .success(va as URL?) } catch { r = .failure(error) }
        }
        return e.map { .failure($0) } ?? r
    }

    // MARK: Ver

    /// Reducida a lo que se llega a ver, para no tener en memoria la foto entera.
    func vista(_ archivo: String) async -> NSImage? {
        guard let u = lista(archivo), let f = archivos?[archivo]?.cambiado else { return nil }
        let clave = "\(archivo)|\(f.timeIntervalSince1970)" as NSString
        if let x = vistas.object(forKey: clave) { return x }
        let i = await Task.detached { () -> CGImage? in
            var i: CGImage?, e: NSError?
            NSFileCoordinator().coordinate(readingItemAt: u, options: .withoutChanges, error: &e) { x in
                guard let s = CGImageSourceCreateWithURL(x as CFURL, nil) else { return }
                i = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 1800, kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
            }
            return i
        }.value
        guard let i else { return nil }
        let x = NSImage(cgImage: i, size: NSSize(width: i.width, height: i.height))
        vistas.setObject(x, forKey: clave)
        return x
    }
    func yaVista(_ archivo: String) -> NSImage? { archivos?[archivo].flatMap { vistas.object(forKey: "\(archivo)|\($0.cambiado.timeIntervalSince1970)" as NSString) } }
}
