import Foundation
import Nucleo
import Observation

@MainActor @Observable
final class Cuenta {
    enum Estado: Equatable { case abriendo, fuera, dentro(SesionGuardada) }

    private(set) var estado = Estado.abriendo
    private(set) var aviso: String?
    private let firebase = Firebase()
    private var pase: (valor: String, caduca: Date)?

    var sesion: SesionGuardada? { if case .dentro(let s) = estado { s } else { nil } }

    /// Con una sesión guardada se entra aunque no haya internet: el día se lee del Mac.
    func abrir() async {
        guard estado == .abriendo else { return }
        // El llavero puede preguntar al usuario, y eso no debe congelar la ventana.
        let guardada = await Task.detached { Llavero.leer() }.value
        estado = guardada.map(Estado.dentro) ?? .fuera
        if guardada != nil { _ = try? await paseVigente() }
    }

    func entrar(correo: String, clave: String) async throws { await recibir(try await firebase.entrar(correo: correo, clave: clave), correo) }
    func crear(correo: String, clave: String) async throws { await recibir(try await firebase.crear(correo: correo, clave: clave), correo) }
    func entrar(google pase: String) async throws { await recibir(try await firebase.entrar(google: pase), "") }
    func recuperar(correo: String) async throws { try await firebase.recuperar(correo: correo) }

    func salir(aviso: String? = nil) {
        Llavero.borrar()
        pase = nil
        self.aviso = aviso
        estado = .fuera
    }

    /// El pase de Firebase dura una hora; se renueva cuando hace falta.
    func paseVigente() async throws -> String {
        guard let s = sesion else { throw ErrorAcceso.sesionCaducada }
        if let pase, pase.caduca > .now { return pase.valor }
        do {
            let r = try await firebase.renovar(s.renovacion)
            // Mientras llegaba la respuesta se ha podido cerrar la sesión.
            guard sesion?.usuario == s.usuario else { throw ErrorAcceso.sesionCaducada }
            await recibir(r, s.correo)
            return r.pase
        } catch ErrorAcceso.sesionCaducada {
            if sesion?.usuario == s.usuario { salir(aviso: ErrorAcceso.sesionCaducada.texto) }
            throw ErrorAcceso.sesionCaducada
        }
    }

    private func recibir(_ r: RespuestaAcceso, _ correo: String) async {
        let s = SesionGuardada(usuario: r.usuario, correo: r.correo ?? correo, renovacion: r.renovacion)
        pase = (r.pase, .now.addingTimeInterval(r.segundos - 300))
        aviso = nil
        if sesion != s { await Task.detached { _ = Llavero.guardar(s) }.value }
        estado = .dentro(s)
    }
}
