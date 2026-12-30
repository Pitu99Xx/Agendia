import CryptoKit
import Foundation
import Nucleo
import Security

/// Identifican el proyecto; no son secretos. Lo que protege los datos son las reglas de `firestore.rules`.
enum Proyecto {
    static let id = "agendia-3cca7"
    static let clave = "AIzaSyBC8CU8DEn7YLcT90LOZ2S-GINWFDIbdlE"
    /// Cliente de Google para esta app. Sin él, el botón de Google no aparece.
    static let clienteGoogle: String? = "405497061502-jbfgn0feesqqnah1mktkcamma2pkv1is.apps.googleusercontent.com"
}

/// Firebase a través de su interfaz web, para no necesitar «Keychain Sharing».
struct Firebase: Sendable {
    func entrar(correo: String, clave: String) async throws -> RespuestaAcceso {
        try await acceso("signInWithPassword", ["email": correo, "password": clave, "returnSecureToken": true])
    }

    func crear(correo: String, clave: String) async throws -> RespuestaAcceso {
        let r: RespuestaAcceso = try await acceso("signUp", ["email": correo, "password": clave, "returnSecureToken": true])
        // Sin correo verificado, entrar después con Google sustituiría la contraseña.
        _ = try? await datos(peticion("accounts:sendOobCode", ["requestType": "VERIFY_EMAIL", "idToken": r.pase]))
        return r
    }

    func recuperar(correo: String) async throws {
        _ = try await datos(peticion("accounts:sendOobCode", ["requestType": "PASSWORD_RESET", "email": correo]))
    }

    func entrar(google pase: String) async throws -> RespuestaAcceso {
        try await acceso("signInWithIdp", ["postBody": "id_token=\(pase)&providerId=google.com",
                                           "requestUri": "http://localhost", "returnSecureToken": true])
    }

    func renovar(_ renovacion: String) async throws -> RespuestaAcceso {
        var r = URLRequest(url: URL(string: "https://securetoken.googleapis.com/v1/token?key=\(Proyecto.clave)")!)
        r.formulario(["grant_type": "refresh_token", "refresh_token": renovacion])
        return try JSONDecoder().decode(RespuestaAcceso.self, from: try await datos(r))
    }

    /// Llama a Firestore y devuelve el código de la respuesta, sin tratar un «no» como un fallo.
    func documento(_ ruta: String, metodo: String = "GET", campos: [String: Any]? = nil, pase: String) async throws -> (codigo: Int, cuerpo: Data) {
        var r = URLRequest(url: URL(string: "https://firestore.googleapis.com/v1/projects/\(Proyecto.id)/databases/(default)/documents/\(ruta)")!)
        r.httpMethod = metodo
        r.setValue("Bearer \(pase)", forHTTPHeaderField: "Authorization")
        if let campos {
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = try JSONSerialization.data(withJSONObject: ["fields": campos])
        }
        return try await enviar(r)
    }

    private func acceso(_ metodo: String, _ cuerpo: [String: Any]) async throws -> RespuestaAcceso {
        try JSONDecoder().decode(RespuestaAcceso.self, from: try await datos(peticion("accounts:\(metodo)", cuerpo)))
    }

    private func peticion(_ metodo: String, _ cuerpo: [String: Any]) throws -> URLRequest {
        var r = URLRequest(url: URL(string: "https://identitytoolkit.googleapis.com/v1/\(metodo)?key=\(Proyecto.clave)")!)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("es", forHTTPHeaderField: "X-Firebase-Locale")
        r.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        return r
    }

    private func datos(_ r: URLRequest) async throws -> Data {
        let (codigo, cuerpo) = try await enviar(r)
        guard codigo == 200 else { throw ErrorAcceso(cuerpo: cuerpo) }
        return cuerpo
    }

    private func enviar(_ r: URLRequest) async throws -> (codigo: Int, cuerpo: Data) {
        do {
            let (cuerpo, respuesta) = try await URLSession.shared.data(for: r)
            return ((respuesta as? HTTPURLResponse)?.statusCode ?? 0, cuerpo)
        } catch is URLError {
            throw ErrorAcceso.sinConexion
        }
    }
}

/// El paso por la página de Google: OAuth con PKCE, sin ningún secreto dentro de la app.
struct Google: Sendable {
    let cliente: String
    private let verificador = Google.azar()
    private let estado = Google.azar()

    var esquema: String { cliente.split(separator: ".").reversed().joined(separator: ".") }
    private var regreso: String { "\(esquema):/oauth2redirect" }

    var pagina: URL {
        var u = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        u.queryItems = [
            .init(name: "client_id", value: cliente), .init(name: "redirect_uri", value: regreso),
            .init(name: "response_type", value: "code"), .init(name: "scope", value: "openid email"),
            .init(name: "code_challenge", value: Data(SHA256.hash(data: Data(verificador.utf8))).base64URL),
            .init(name: "code_challenge_method", value: "S256"), .init(name: "state", value: estado),
            .init(name: "prompt", value: "select_account"),
        ]
        return u.url!
    }

    func pase(de vuelta: URL) async throws -> String {
        let q = URLComponents(url: vuelta, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard q.first(where: { $0.name == "state" })?.value == estado,
              let codigo = q.first(where: { $0.name == "code" })?.value else { throw ErrorAcceso.otro("respuesta de Google") }
        var r = URLRequest(url: URL(string: "https://oauth2.googleapis.com/token")!)
        r.formulario(["grant_type": "authorization_code", "code": codigo, "client_id": cliente,
                      "redirect_uri": regreso, "code_verifier": verificador])
        struct Pase: Decodable { var id_token: String }
        do {
            let (cuerpo, _) = try await URLSession.shared.data(for: r)
            guard let p = try? JSONDecoder().decode(Pase.self, from: cuerpo) else { throw ErrorAcceso.otro("pase de Google") }
            return p.id_token
        } catch is URLError {
            throw ErrorAcceso.sinConexion
        }
    }

    private static func azar() -> String {
        SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }.base64URL
    }
}

/// La sesión, en el llavero normal del Mac.
enum Llavero {
    private static let base: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                              kSecAttrService as String: "Agendia", kSecAttrAccount as String: "sesion"]

    static func leer() -> SesionGuardada? {
        var r: CFTypeRef?
        guard SecItemCopyMatching(base.merging([kSecReturnData as String: true]) { $1 } as CFDictionary, &r) == errSecSuccess,
              let d = r as? Data else { return nil }
        return try? JSONDecoder().decode(SesionGuardada.self, from: d)
    }

    @discardableResult
    static func guardar(_ s: SesionGuardada) -> Bool {
        guard let d = try? JSONEncoder().encode(s) else { return false }
        let cambio = SecItemUpdate(base as CFDictionary, [kSecValueData as String: d] as CFDictionary)
        if cambio == errSecSuccess { return true }
        return SecItemAdd(base.merging([kSecValueData as String: d]) { $1 } as CFDictionary, nil) == errSecSuccess
    }

    static func borrar() { SecItemDelete(base as CFDictionary) }
}

private extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

private extension URLRequest {
    mutating func formulario(_ campos: [String: String]) {
        let libres = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        httpMethod = "POST"
        setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        httpBody = Data(campos.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: libres)!)" }.joined(separator: "&").utf8)
    }
}
