import Foundation
import Nucleo
import Observation

/// Dónde se guardan los periodos fuera del Mac.
@MainActor protocol NubePeriodos {
    func leer() async throws -> [Periodo]
    func guardar(_ p: Periodo) async throws
    func borrar(_ id: UUID) async throws
}

/// Los periodos del año. Se guardan en el Mac al momento y suben a Firebase cuando hay conexión.
@MainActor @Observable
final class Periodos {
    private struct Copia: Codable { var lista: [Periodo] = []; var porSubir: Set<UUID> = []; var porBorrar: Set<UUID> = [] }

    private(set) var lista: [Periodo] = []
    @ObservationIgnored private var copia = Copia()
    @ObservationIgnored private var clave: String?
    @ObservationIgnored private var nube: (any NubePeriodos)?
    @ObservationIgnored private var enCurso = false
    @ObservationIgnored private var otraVez = false

    /// Cada persona tiene los suyos: al salir, desaparecen de la pantalla.
    func usar(usuario: String?, nube: (any NubePeriodos)?) {
        clave = usuario.map { "periodos.\($0)" }
        self.nube = nube
        copia = clave.flatMap { UserDefaults.standard.data(forKey: $0) }.flatMap { try? JSONDecoder().decode(Copia.self, from: $0) } ?? Copia()
        lista = copia.lista
        sincronizar()
    }

    func guardar(_ p: Periodo) {
        copia.lista.removeAll { $0.id == p.id }
        copia.lista.append(p)
        copia.porSubir.insert(p.id); copia.porBorrar.remove(p.id)
        anotar(); sincronizar()
    }

    func borrar(_ p: Periodo) {
        copia.lista.removeAll { $0.id == p.id }
        copia.porSubir.remove(p.id); copia.porBorrar.insert(p.id)
        anotar(); sincronizar()
    }

    private func anotar() {
        copia.lista.sort { ($0.desde, $0.hasta, $0.id.uuidString) < ($1.desde, $1.hasta, $1.id.uuidString) }
        if lista != copia.lista { lista = copia.lista }
        if let clave, let d = try? JSONEncoder().encode(copia) { UserDefaults.standard.set(d, forKey: clave) }
    }

    /// Primero sube lo que falta y después lee. Lo que aún no ha subido manda sobre lo leído.
    func sincronizar() {
        guard let nube, let clave else { return }
        guard !enCurso else { otraVez = true; return }
        enCurso = true; otraVez = false
        Task {
            defer {
                enCurso = false
                if otraVez { sincronizar() }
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
                let leidos = try await nube.leer()
                guard self.clave == clave else { otraVez = true; return }
                copia.lista = leidos.filter { !copia.porBorrar.contains($0.id) && !copia.porSubir.contains($0.id) } + copia.lista.filter { copia.porSubir.contains($0.id) }
                anotar()
            } catch {
                // Sin conexión no se pierde nada: queda pendiente para la próxima vez.
            }
        }
    }
}

struct PeriodosFirebase: NubePeriodos {
    let cuenta: Cuenta
    let usuario: String
    private var ruta: String { "usuarios/\(usuario)/periodos" }

    func leer() async throws -> [Periodo] {
        var todos: [Periodo] = [], pagina: String?
        repeat {
            let mas = pagina.flatMap { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) }.map { "&pageToken=\($0)" } ?? ""
            let r = try Periodo.leer(try await pedir("\(ruta)?pageSize=300\(mas)"))
            todos += r.periodos; pagina = r.siguiente
        } while pagina != nil
        return todos
    }
    func guardar(_ p: Periodo) async throws { _ = try await pedir("\(ruta)/\(p.id.uuidString)", "PATCH", p.campos) }
    func borrar(_ id: UUID) async throws { _ = try await pedir("\(ruta)/\(id.uuidString)", "DELETE") }

    private func pedir(_ ruta: String, _ metodo: String = "GET", _ campos: [String: Any]? = nil) async throws -> Data {
        let pase = try await cuenta.paseVigente()
        guard cuenta.sesion?.usuario == usuario else { throw ErrorAcceso.sesionCaducada }
        let r = try await Firebase().documento(ruta, metodo: metodo, campos: campos, pase: pase)
        guard r.codigo == 200 else { throw ErrorAcceso.otro("periodos \(r.codigo)") }
        return r.cuerpo
    }
}
