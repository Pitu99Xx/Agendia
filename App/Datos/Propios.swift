import Foundation
import Nucleo
import Observation

typealias Periodos = Propios<Periodo>
typealias Anexos = Propios<Anexo>
typealias Apartados = Propios<Apartado>
typealias Filtros = Propios<Filtro>
typealias Paginas = Propios<Nota>

/// Lo que es solo de Agendia. Se guarda en el Mac al momento y sube a Firebase cuando hay conexión.
@MainActor @Observable
final class Propios<Cosa: Propio> {
    private struct Copia: Codable { var lista: [Cosa] = []; var porSubir: Set<UUID> = []; var porBorrar: Set<UUID> = [] }

    private(set) var lista: [Cosa] = []
    @ObservationIgnored private var copia = Copia()
    @ObservationIgnored private var clave: String?
    @ObservationIgnored private var nube: Nube<Cosa>?
    @ObservationIgnored private var enCurso = false
    @ObservationIgnored private var otraVez = false
    /// Falta leer lo que haya en Firebase, además de subir lo propio.
    @ObservationIgnored private var porLeer = false
    @ObservationIgnored var alCambiar: () -> Void = {}

    /// Cada persona tiene los suyos: al salir, desaparecen de la pantalla.
    func usar(usuario: String?, nube: Nube<Cosa>?) {
        clave = usuario.map { "\(Cosa.coleccion).\($0)" }
        self.nube = nube
        copia = clave.flatMap(leido).flatMap { try? JSONDecoder().decode(Copia.self, from: $0) } ?? Copia()
        lista = copia.lista
        alCambiar()
        sincronizar()
    }

    func guardar(_ p: Cosa) {
        copia.lista.removeAll { $0.id == p.id }
        copia.lista.append(p)
        copia.porSubir.insert(p.id); copia.porBorrar.remove(p.id)
        anotar(); subir()
    }

    func borrar(_ p: Cosa) {
        copia.lista.removeAll { $0.id == p.id }
        copia.porSubir.remove(p.id); copia.porBorrar.insert(p.id)
        anotar(); subir()
    }

    /// Lo que se escribe a menudo sube sin volver a leerlo todo.
    private func subir() { sincronizar(leyendo: !Cosa.enArchivo) }

    private func leido(_ clave: String) -> Data? { Cosa.enArchivo ? try? Data(contentsOf: Self.archivo(clave)) : UserDefaults.standard.data(forKey: clave) }
    private func escribir(_ d: Data, _ clave: String) {
        guard Cosa.enArchivo else { return UserDefaults.standard.set(d, forKey: clave) }
        let u = Self.archivo(clave)
        try? FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? d.write(to: u, options: .atomic)
    }
    private static func archivo(_ clave: String) -> URL { URL.applicationSupportDirectory.appending(path: "Agendia/\(clave).json") }

    private func anotar() {
        copia.lista.sort(by: Cosa.antes)
        if let clave, let d = try? JSONEncoder().encode(copia) { escribir(d, clave) }
        if lista != copia.lista { lista = copia.lista; alCambiar() }
    }

    /// Primero sube lo que falta y después lee. Lo que aún no ha subido manda sobre lo leído.
    func sincronizar(leyendo: Bool = true) {
        if leyendo { porLeer = true }
        guard let nube, let clave else { return }
        guard !enCurso else { otraVez = true; return }
        enCurso = true; otraVez = false
        Task {
            defer {
                enCurso = false
                if otraVez { sincronizar(leyendo: false) }
            }
            do {
                for id in copia.porBorrar {
                    try await nube.borrar(id)
                    guard self.clave == clave else { otraVez = true; return }
                    copia.porBorrar.remove(id); anotar()
                }
                for p in copia.lista where copia.porSubir.contains(p.id) {
                    try await nube.guardar(p)
                    guard self.clave == clave else { otraVez = true; return }
                    // Si ha cambiado mientras subía, tiene que volver a subir.
                    if copia.lista.contains(p) { copia.porSubir.remove(p.id); anotar() }
                }
                guard porLeer else { return }
                let leidos = try await nube.leer()
                porLeer = false
                guard self.clave == clave else { otraVez = true; return }
                copia.lista = leidos.filter { !copia.porBorrar.contains($0.id) && !copia.porSubir.contains($0.id) } + copia.lista.filter { copia.porSubir.contains($0.id) }
                anotar()
            } catch {
                // Sin conexión no se pierde nada: queda pendiente para la próxima vez.
            }
        }
    }
}

/// Una colección de Firebase dentro de lo de cada persona.
@MainActor
struct Nube<Cosa: Propio> {
    let cuenta: Cuenta
    let usuario: String
    private var ruta: String { "usuarios/\(usuario)/\(Cosa.coleccion)" }

    func leer() async throws -> [Cosa] {
        var todos: [Cosa] = [], pagina: String?
        repeat {
            let mas = pagina.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) }.map { "&pageToken=\($0)" } ?? ""
            let r = try Cosa.leer(try await pedir("\(ruta)?pageSize=300\(mas)"))
            todos += r.lista; pagina = r.siguiente
        } while pagina != nil
        return todos
    }
    func guardar(_ p: Cosa) async throws { _ = try await pedir("\(ruta)/\(p.id.uuidString)", "PATCH", p.campos) }
    func borrar(_ id: UUID) async throws { _ = try await pedir("\(ruta)/\(id.uuidString)", "DELETE") }

    private func pedir(_ ruta: String, _ metodo: String = "GET", _ campos: [String: Any]? = nil) async throws -> Data {
        let pase = try await cuenta.paseVigente()
        guard cuenta.sesion?.usuario == usuario else { throw ErrorAcceso.sesionCaducada }
        let r = try await Firebase().documento(ruta, metodo: metodo, campos: campos, pase: pase)
        guard r.codigo == 200 else { throw ErrorAcceso.otro("\(Cosa.coleccion) \(r.codigo)") }
        return r.cuerpo
    }
}
