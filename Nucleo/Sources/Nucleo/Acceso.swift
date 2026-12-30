import Foundation

/// Lo que se guarda en el llavero para no tener que entrar cada vez.
public struct SesionGuardada: Codable, Equatable, Sendable {
    public var usuario: String
    public var correo: String
    public var renovacion: String

    public init(usuario: String, correo: String, renovacion: String) {
        self.usuario = usuario; self.correo = correo; self.renovacion = renovacion
    }
}

/// Respuesta de Firebase al entrar o al renovar. Cada servicio nombra los campos a su manera.
public struct RespuestaAcceso: Decodable, Equatable, Sendable {
    public var usuario: String
    public var correo: String?
    public var pase: String
    public var renovacion: String
    public var segundos: Double

    enum Entrar: String, CodingKey { case localId, email, idToken, refreshToken, expiresIn }
    enum Renovar: String, CodingKey { case user_id, id_token, refresh_token, expires_in }

    public init(from decoder: Decoder) throws {
        let e = try decoder.container(keyedBy: Entrar.self)
        if e.contains(.idToken) {
            usuario = try e.decode(String.self, forKey: .localId)
            correo = try e.decodeIfPresent(String.self, forKey: .email)
            pase = try e.decode(String.self, forKey: .idToken)
            renovacion = try e.decode(String.self, forKey: .refreshToken)
            segundos = Double(try e.decode(String.self, forKey: .expiresIn)) ?? 3600
        } else {
            let r = try decoder.container(keyedBy: Renovar.self)
            usuario = try r.decode(String.self, forKey: .user_id)
            correo = nil
            pase = try r.decode(String.self, forKey: .id_token)
            renovacion = try r.decode(String.self, forKey: .refresh_token)
            segundos = Double(try r.decode(String.self, forKey: .expires_in)) ?? 3600
        }
    }
}

public enum ErrorAcceso: Error, Equatable, Sendable {
    case credenciales, correoNoValido, yaExiste, claveCorta, demasiados, sinConexion, sesionCaducada, altasCerradas
    case otro(String)

    /// Firebase añade a veces una explicación tras el código: «WEAK_PASSWORD : Password should be…».
    public init(codigo: String) {
        switch codigo.prefix(while: { $0 != " " }) {
        case "INVALID_LOGIN_CREDENTIALS", "EMAIL_NOT_FOUND", "INVALID_PASSWORD": self = .credenciales
        case "INVALID_EMAIL", "MISSING_EMAIL": self = .correoNoValido
        case "EMAIL_EXISTS": self = .yaExiste
        case "WEAK_PASSWORD", "MISSING_PASSWORD", "PASSWORD_DOES_NOT_MEET_REQUIREMENTS": self = .claveCorta
        case "TOO_MANY_ATTEMPTS_TRY_LATER": self = .demasiados
        case "ADMIN_ONLY_OPERATION", "OPERATION_NOT_ALLOWED": self = .altasCerradas
        case "TOKEN_EXPIRED", "USER_DISABLED", "USER_NOT_FOUND", "INVALID_REFRESH_TOKEN": self = .sesionCaducada
        default: self = .otro(codigo)
        }
    }

    /// Lee el código del cuerpo de error de Firebase.
    public init(cuerpo: Data) {
        struct Cuerpo: Decodable { struct E: Decodable { var message: String }; var error: E }
        self.init(codigo: (try? JSONDecoder().decode(Cuerpo.self, from: cuerpo))?.error.message ?? "desconocido")
    }

    public var texto: String {
        switch self {
        case .credenciales: "El correo o la contraseña no coinciden."
        case .correoNoValido: "Escribe un correo válido."
        case .yaExiste: "Ya hay una cuenta con ese correo. Prueba a entrar."
        case .claveCorta: "Usa una contraseña más larga, de al menos 6 caracteres."
        case .demasiados: "Demasiados intentos. Espera unos minutos y vuelve a probar."
        case .sinConexion: "No hay conexión. Comprueba internet y vuelve a probar."
        case .sesionCaducada: "Tu sesión ha terminado. Vuelve a entrar."
        case .altasCerradas: "Agendia no admite cuentas nuevas ahora mismo."
        case .otro(let codigo): "No se ha podido entrar (\(codigo))."
        }
    }
}
