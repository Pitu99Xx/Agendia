import Foundation
import Testing
@testable import Nucleo

private let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: "Europe/Madrid")!
    return c
}()
private func f(_ d: Int, _ h: Int = 0, _ m: Int = 0) -> Date {
    cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))!
}
private let col = Coleccion(id: "c", nombre: "Personal", cuenta: "Gmail", tipo: .calendario,
                            tinte: Tinte(rojo: 0, verde: 0, azul: 1), editable: true)
private func ev(_ t: String, _ a: Date, _ b: Date?, _ tipo: Elemento.Tipo = .evento, sinHora: Bool = false, hecho: Bool = false) -> Elemento {
    Elemento(id: t, tipo: tipo, titulo: t, coleccion: col, inicio: a, fin: b, sinHora: sinHora, hecho: hecho)
}

@Suite struct DiaTests {
    let dia = Dia(fecha: f(30), elementos: [
        ev("Pádel", f(30, 20), f(30, 21)),
        ev("Reunión", f(30, 10), f(30, 11)),
        ev("Taller", f(30, 12), nil, .recordatorio),
        ev("Correr", f(30, 8), nil, .recordatorio, hecho: true),
        ev("Billetes", f(30), nil, .recordatorio, sinHora: true),
        ev("Seguro", f(29, 9), nil, .recordatorio),
        ev("Festivo", f(30), f(31), sinHora: true),
    ], calendario: cal)

    @Test func reparte() {
        #expect(dia.conHora.map(\.titulo) == ["Correr", "Reunión", "Taller", "Pádel"])
        #expect(dia.sinHora.map(\.titulo) == ["Seguro", "Billetes"])
        #expect(dia.todoElDia.map(\.titulo) == ["Festivo"])
    }
    @Test func linea() {
        let t = dia.tramos(ahora: f(30, 10, 35)).map { tramo -> String in
            switch tramo {
            case .parte(let p): p.nombre
            case .hueco(_, let m): Texto.libre(m)
            case .elemento(let e): e.titulo
            }
        }
        #expect(t == ["Mañana", "Correr", "Reunión", "1 h libre", "Taller", "7 h 30 min libres", "Noche", "Pádel"])
    }
    @Test func unDiaPasadoNoTieneHuecos() {
        let huecos = dia.tramos(ahora: f(31, 9)).filter { if case .hueco = $0 { true } else { false } }
        #expect(huecos.isEmpty)
    }
    @Test func enCurso() {
        #expect(dia.ahora(f(30, 10, 35))?.titulo == "Reunión")
        #expect(dia.ahora(f(30, 11)) == nil)
        #expect(dia.ahora(f(30, 12, 5)) == nil)
    }
    @Test func resumen() {
        #expect(dia.resumen(ahora: f(30, 10, 35)) == "Te quedan 2 eventos y 3 recordatorios.")
        #expect(Dia(fecha: f(30), elementos: [], calendario: cal).resumen(ahora: f(30)) == "Nada pendiente.")
        #expect(Dia(fecha: f(30), elementos: [ev("A", f(30, 9), f(30, 10))], calendario: cal).resumen(ahora: f(30)) == "Te queda 1 evento.")
    }
    @Test func solapados() {
        let d = Dia(fecha: f(30), elementos: [ev("Largo", f(30, 9), f(30, 13)), ev("Corto", f(30, 10), f(30, 10, 30)), ev("Luego", f(30, 13, 30), f(30, 14))], calendario: cal)
        #expect(!d.tramos(ahora: f(30, 7)).contains { if case .hueco(let h, _) = $0 { h > f(30, 9) } else { false } })
    }
    @Test func vieneDeAyer() {
        let d = Dia(fecha: f(30), elementos: [ev("Guardia", f(29, 22), f(30, 8))], calendario: cal)
        #expect(d.tramos(ahora: f(30, 7)).first == .parte(.manana))
    }
}

@Suite struct HuellaTests {
    func h(_ id: String, ext: String? = nil, _ t: String = "Tutorías", _ d: Date = f(28, 9), bloque: UUID? = nil) -> Huella {
        Huella(idLocal: id, idExterno: ext, titulo: t, inicio: d, coleccion: "c", bloque: bloque)
    }
    @Test func cambiaElIdentificadorLocal() {
        let nuevo = h("b", ext: "X", "Otro título")
        #expect(h("a", ext: "X").buscar(en: [nuevo, h("z", ext: "Y")]) == .seguro(nuevo))
    }
    @Test func repetidosPorFecha() {
        let s1 = h("a", ext: "X", "T", f(21, 9)), s2 = h("a", ext: "X", "T", f(28, 9))
        #expect(s2.buscar(en: [s1, s2]) == .seguro(s2))
        #expect(h("a", ext: "X", "Movido", f(29, 9)).buscar(en: [s1, s2]) == .perdido)
    }
    @Test func bloqueMarcado() {
        let id = UUID(), movido = h("nuevo", "Gestiones", f(31, 18), bloque: id)
        #expect(MarcaBloque.id(en: MarcaBloque.url(id)) == id)
        #expect(MarcaBloque.id(en: URL(string: "https://example.com/bloque")) == nil)
        #expect(h("viejo", "Gestiones", bloque: id).buscar(en: [movido]) == .seguro(movido))
    }
    @Test func parecidoNoEsSeguro() {
        let p = h("b")
        #expect(h("a").buscar(en: [p]) == .probable(p))
        #expect(h("a").buscar(en: [p, h("c")]) == .perdido)
        #expect(h("a").buscar(en: []) == .perdido)
    }
}

@Suite struct AccesoTests {
    @Test func leeLasDosFormasDeRespuesta() throws {
        let entrar = try JSONDecoder().decode(RespuestaAcceso.self, from: Data(#"{"localId":"u","email":"a@b.c","idToken":"p","refreshToken":"r","expiresIn":"3600"}"#.utf8))
        #expect(entrar.usuario == "u" && entrar.correo == "a@b.c" && entrar.pase == "p" && entrar.segundos == 3600)
        let renovar = try JSONDecoder().decode(RespuestaAcceso.self, from: Data(#"{"user_id":"u","id_token":"p2","refresh_token":"r2","expires_in":"1800"}"#.utf8))
        #expect(renovar.usuario == "u" && renovar.correo == nil && renovar.renovacion == "r2" && renovar.segundos == 1800)
    }

    @Test func traduceLosErrores() {
        #expect(ErrorAcceso(cuerpo: Data(#"{"error":{"code":400,"message":"INVALID_LOGIN_CREDENTIALS"}}"#.utf8)) == .credenciales)
        #expect(ErrorAcceso(codigo: "WEAK_PASSWORD : Password should be at least 6 characters") == .claveCorta)
        #expect(ErrorAcceso(codigo: "TOKEN_EXPIRED") == .sesionCaducada)
        #expect(ErrorAcceso(cuerpo: Data("<html>".utf8)) == .otro("desconocido"))
    }
}
