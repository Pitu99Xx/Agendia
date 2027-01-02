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

@Suite struct RejillaTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4
        return c
    }()
    let col = Coleccion(id: "c", nombre: "Personal", cuenta: "x", tipo: .calendario, tinte: Tinte(rojo: 0, verde: 0, azul: 1), editable: true)

    func f(_ mes: Int, _ dia: Int, _ h: Int = 0, _ m: Int = 0, ano: Int = 2027) -> Date {
        cal.date(from: DateComponents(year: ano, month: mes, day: dia, hour: h, minute: m))!
    }
    func e(_ id: String, _ a: Date, _ b: Date, entero: Bool = false) -> Elemento {
        Elemento(id: id, tipo: .evento, titulo: id, coleccion: col, inicio: a, fin: b, sinHora: entero)
    }
    var alm: Almanaque { Almanaque(cal) }
    func n(_ mes: Int, _ dia: Int, ano: Int = 2027) -> Int { alm.numero(f(mes, dia, ano: ano)) }
    func rejilla(_ e: [Elemento], _ dia: Date? = nil) -> Rejilla {
        let a = alm.comienzoSemana(alm.numero(dia ?? f(1, 13)))
        return Rejilla(dias: a...(a + 6), elementos: e, almanaque: alm)
    }

    @Test func cuentaLosDias() {
        #expect(n(1, 1, ano: 2001) == 0 && Almanaque.diaDeSemana(n(1, 11)) == 0)
        #expect(alm.comienzoSemana(n(1, 13)) == n(1, 11) && alm.comienzoSemana(n(1, 11)) == n(1, 11))
        #expect(alm.comienzoSemana(n(1, 1)) == n(12, 28, ano: 2026))
        var domingo = cal; domingo.firstWeekday = 1
        #expect(Almanaque(domingo).comienzoSemana(n(1, 13)) == n(1, 10))
        // Ida y vuelta durante diez años, con sus cambios de hora.
        #expect((9000...12650).allSatisfy { alm.numero(alm.fecha($0)) == $0 && cal.component(.hour, from: alm.fecha($0)) == 0 })
    }

    @Test func cuadraLosMeses() {
        let enero = alm.mes(de: n(1, 20))
        #expect(enero.primero == n(1, 1) && enero.ultimo == n(1, 31) && enero.inicio == n(12, 28, ano: 2026) && enero.filas == 5)
        #expect(alm.mes(de: n(2, 1)).filas == 4 && alm.mes(de: n(5, 9)).filas == 6)
        #expect(alm.sumar(meses: 1, a: n(1, 31)) == n(2, 28))
    }

    @Test func ordenaLasCasillasDelMes() {
        let r = Rejilla(dias: n(1, 11)...n(1, 24), elementos: [
            e("viaje", f(1, 15), f(1, 19, 23, 59), entero: true), e("a", f(1, 18, 9), f(1, 18, 10)), e("b", f(1, 18, 12), f(1, 18, 13)),
            e("c", f(1, 18, 15), f(1, 18, 16)), e("d", f(1, 18, 17), f(1, 18, 18)), e("noche", f(1, 12, 23), f(1, 13, 2)),
        ], almanaque: alm)
        #expect(r.barras.map(\.id).sorted() == ["viaje@\(n(1, 11))", "viaje@\(n(1, 18))"])
        #expect(r.barras.first { $0.semana == n(1, 18) }.map { $0.desde == n(1, 18) && $0.hasta == n(1, 19) } == true)
        #expect(["a#0", "b#0", "c#0", "d#0"].map { r.huecos[$0] } == [1, 2, 3, 4])
        #expect(r.huecos["noche#0"] == 0 && r.huecos["noche#1"] == nil)
        #expect(r.escondidos(n(1, 18), maximo: 5) == 0 && r.cabe(4, en: n(1, 18)...n(1, 18), maximo: 5))
        // Con cuatro líneas caben tres y la última dice «2 más».
        #expect(r.escondidos(n(1, 18), maximo: 4) == 2 && r.cabe(2, en: n(1, 18)...n(1, 18), maximo: 4) && !r.cabe(3, en: n(1, 18)...n(1, 18), maximo: 4))
        #expect(r.escondidos(n(1, 19), maximo: 4) == 0)
    }

    @Test func mueveLosDeDiaCompleto() {
        let r = rejilla([]), m = r.mover(e("x", f(3, 27), f(3, 27, 23, 59), entero: true), dias: 2)
        #expect(m.inicio == f(3, 29) && m.fin == f(3, 29, 23, 59))
    }

    @Test func unaSemanaPuedeEmpezarCualquierDia() {
        let r = Rejilla(dias: n(1, 14)...n(1, 20), elementos: [e("a", f(1, 13, 23), f(1, 14, 1)), e("b", f(1, 20, 10), f(1, 20, 11))], almanaque: alm)
        #expect(r.piezas.map(\.dia) == [n(1, 14), n(1, 20)] && r.piezas[0].id == "a#1")
    }

    @Test func reparteLosQueCoinciden() {
        let r = rejilla([e("a", f(1, 12, 10), f(1, 12, 12)), e("b", f(1, 12, 11), f(1, 12, 13)), e("c", f(1, 12, 12), f(1, 12, 13)), e("d", f(1, 12, 13), f(1, 12, 14))])
        let p = Dictionary(uniqueKeysWithValues: r.piezas.map { ($0.elemento.id, $0) })
        #expect(p["a"]!.columnas == 2 && p["a"]!.columna == 0 && p["b"]!.columna == 1 && p["c"]!.columna == 0)
        #expect(p["d"]!.columnas == 1)
    }

    @Test func parteLosQueCruzanMedianoche() {
        let r = rejilla([e("noche", f(1, 12, 23), f(1, 13, 2)), e("justo", f(1, 14, 22), f(1, 15))])
        let n = r.piezas.filter { $0.elemento.id == "noche" }
        #expect(n.map(\.dia) == [self.n(1, 12), self.n(1, 13)] && n[0].hasta == 1440 && n[1].desde == 0 && n[1].hasta == 120)
        #expect(n[0].esInicio && !n[0].esFin && !n[1].esInicio && n[1].esFin)
        let j = r.piezas.filter { $0.elemento.id == "justo" }
        #expect(j.count == 1 && j[0].hasta == 1440 && j[0].esFin)
    }

    @Test func recortaLoQueVieneDeLaSemanaAnterior() {
        let r = rejilla([e("dom", f(1, 10, 23), f(1, 11, 1)), e("viaje", f(1, 9), f(1, 12, 23, 59), entero: true), e("fuera", f(1, 9, 10), f(1, 9, 11))])
        #expect(r.piezas.count == 1 && r.piezas[0].dia == n(1, 11) && r.piezas[0].hasta == 60 && !r.piezas[0].esInicio)
        #expect(r.franjas.count == 1 && r.franjas[0].desde == n(1, 9) && r.franjas[0].hasta == n(1, 12))
    }

    @Test func apilaLosDeDiaCompleto() {
        let r = rejilla([e("x", f(1, 11), f(1, 13, 23, 59), entero: true), e("y", f(1, 12), f(1, 12, 23, 59), entero: true), e("z", f(1, 14), f(1, 14, 23, 59), entero: true)])
        #expect(Dictionary(uniqueKeysWithValues: r.franjas.map { ($0.id, $0.fila) }) == ["x": 0, "y": 1, "z": 0])
    }

    @Test func mueveConservandoLaDuracion() {
        let r = rejilla([e("a", f(1, 12, 10, 10), f(1, 12, 11))])
        let p = r.piezas[0]
        #expect(r.mover(p, dias: 0, minutos: 3) == p.elemento)
        let otroDia = r.mover(p, dias: 2, minutos: 0)
        #expect(otroDia.inicio == f(1, 14, 10, 10) && otroDia.fin == f(1, 14, 11))
        let abajo = r.mover(p, dias: 0, minutos: 62)
        #expect(abajo.inicio == f(1, 12, 11, 15) && abajo.fin == f(1, 12, 12, 5))
        #expect(r.mover(p, dias: 99, minutos: 9999).inicio == f(1, 17, 23, 45))
    }

    @Test func alargaYAcortaConUnMinimo() {
        let r = rejilla([e("a", f(1, 12, 10), f(1, 12, 11))])
        #expect(r.alargar(r.piezas[0], minutos: 40).fin == f(1, 12, 11, 45))
        #expect(r.alargar(r.piezas[0], minutos: -500).fin == f(1, 12, 10, 15))
        #expect(r.alargar(r.piezas[0], minutos: 5000).fin == f(1, 13))
    }

    @Test func pintaUnHuecoEnLosDosSentidos() {
        let r = rejilla([])
        let abajo = r.hueco(dia: n(1, 12), de: 607, a: 688), arriba = r.hueco(dia: n(1, 12), de: 688, a: 607)
        #expect(abajo.inicio == f(1, 12, 10) && abajo.fin == f(1, 12, 11, 30))
        #expect(arriba == abajo)
        #expect(r.hueco(dia: n(1, 11), de: 1439, a: 1440).fin == f(1, 12))
    }

    /// El 28 de marzo de 2027, a las 2:00 pasan a ser las 3:00.
    @Test func respetaElCambioDeHora() {
        let r = rejilla([e("a", f(3, 27, 10), f(3, 27, 11))], f(3, 27))
        let m = r.mover(r.piezas[0], dias: 1, minutos: 0)
        #expect(m.inicio == f(3, 28, 10) && m.fin == f(3, 28, 11))
        #expect(r.dias.upperBound == n(3, 28))
    }
}

@Suite struct PeriodoTests {
    @Test func vaYVuelveDeFirestore() throws {
        let alm = Almanaque(), hoy = alm.numero(.now)
        let p = Periodo(nombre: "Exámenes", desde: hoy + 9, hasta: hoy, color: 3)
        #expect(p.desde == hoy && p.dias.count == 10)
        let doc: [String: Any] = ["documents": [["name": "projects/x/databases/(default)/documents/usuarios/u/periodos/\(p.id.uuidString)", "fields": p.campos],
                                                ["name": "a/b/roto", "fields": [:] as [String: Any]]], "nextPageToken": "t"]
        let r = try Periodo.leer(JSONSerialization.data(withJSONObject: doc))
        #expect(r.lista == [p] && r.siguiente == "t")
        #expect(try Periodo.leer(Data("{}".utf8)).lista.isEmpty)
        #expect(Periodo.texto(0) == "2001-01-01" && Periodo.numero("2027-02-28").map(Periodo.texto) == "2027-02-28" && Periodo.numero("2027-13-01") == nil)
    }
}

@Suite struct CuentasTests {
    func c(_ n: String, _ k: String) -> Coleccion { Coleccion(id: n + k, nombre: n, cuenta: k, tipo: .calendario, tinte: Tinte(hex: 0x3E7BFA), editable: true) }

    @Test func agrupaYNombra() {
        #expect(c("a@b.es", "a@b.es").nombreVisible == "Principal" && c("a@b.es", "Google").nombreVisible == "a" && c("Casa", "x").nombreVisible == "Casa")
        let todos = [c("Guardias", "z@b.es"), c("z@b.es", "z@b.es"), c("Clínica", "a@b.es")]
        #expect(Cuentas.agrupar(todos).map(\.nombre) == ["a@b.es", "z@b.es"])
        #expect(Cuentas.agrupar(todos)[1].colecciones.map(\.nombreVisible) == ["Principal", "Guardias"])
        #expect(Cuentas.agrupar(todos, buscando: "clinica").flatMap(\.colecciones).count == 1 && Cuentas.agrupar(todos, buscando: "z@").count == 1)
    }
}

@Suite struct DetallesTests {
    @Test func entiendeLaHoraEscrita() {
        let casos: [(String, Int?)] = [("9", 540), ("930", 570), ("9:30", 570), ("21.05", 1265), (" 0:00 ", 0), ("24", nil), ("9:75", nil), ("hola", nil), ("", nil)]
        for (t, r) in casos { #expect(Texto.hora(t).map { $0.0 * 60 + $0.1 } == r, "\(t)") }
    }

    @Test func nombraLosAvisos() {
        #expect(Antelacion.texto(0, todoElDia: false) == "A la hora")
        #expect(Antelacion.texto(90, todoElDia: false) == "1 h 30 min antes")
        #expect(Antelacion.texto(1440, todoElDia: false) == "1 día antes")
        #expect(Antelacion.texto(2880, todoElDia: false) == "2 días antes")
        #expect(Antelacion.texto(-540, todoElDia: true) == "Ese día a las 9:00")
        #expect(Antelacion.texto(-30, todoElDia: false) == "30 min después")
    }

    @Test func cambiarDeZonaConservaLaHoraDelReloj() {
        let madrid = TimeZone(identifier: "Europe/Madrid")!, ny = TimeZone(identifier: "America/New_York")!
        let f = ISO8601DateFormatter()
        // Las 10:00 de Madrid en enero son las 9:00 UTC; las 10:00 de Nueva York, las 15:00 UTC.
        #expect(Zonas.cambiar(f.date(from: "2027-01-12T09:00:00Z")!, de: madrid, a: ny) == f.date(from: "2027-01-12T15:00:00Z")!)
        #expect(Zonas.cambiar(Zonas.cambiar(.init(timeIntervalSince1970: 1_800_000_000), de: madrid, a: ny), de: ny, a: madrid) == Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test func todasLasZonasExisten() {
        #expect(Zonas.frecuentes.allSatisfy { TimeZone(identifier: $0.id) != nil })
        #expect(Zonas.nombre("America/Port_of_Spain") == "Port of Spain")
    }

    @Test func soloAlgunasReglasSiguenAlDia() {
        #expect(Repeticion(.semanal).sigueAlDia && !Repeticion(.laborables).sigueAlDia && !Repeticion(.propia).sigueAlDia)
        #expect(!Repeticion.Ritmo.elegibles.contains(.propia))
    }
}

@Suite struct RecordatorioTests {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; c.locale = Locale(identifier: "es_ES"); return c }()
    var ahora: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 10, minute: 35))! }
    func l(_ n: String) -> Coleccion { Coleccion(id: n, nombre: n, cuenta: "iCloud", tipo: .lista, tinte: Tinte(hex: 0), editable: true) }
    func r(_ id: String, _ lista: String, dias: Int? = nil, hora: Int? = nil, _ p: Prioridad = .ninguna) -> Elemento {
        var e = Elemento(id: id, tipo: .recordatorio, titulo: id, coleccion: l(lista))
        e.inicio = dias.map { cal.date(byAdding: DateComponents(day: $0, hour: hora ?? 0), to: cal.startOfDay(for: ahora))! }
        e.sinHora = hora == nil; e.prioridad = p
        return e
    }

    @Test func seAgrupanPorListaYPorFecha() {
        let t = [r("d", "Casa"), r("b", "Casa", dias: 1), r("a", "Casa", dias: -3), r("c", "Trabajo", dias: 0, hora: 9), r("e", "Trabajo", dias: 9), r("f", "Casa", dias: 0)]
        let porLista = GrupoRecordatorios.agrupar(t, por: .lista, listas: [l("Trabajo"), l("Vacía"), l("Casa")], ahora: ahora, calendario: cal)
        #expect(porLista.map(\.titulo) == ["Trabajo", "Casa"])
        #expect(porLista[1].elementos.map(\.id) == ["a", "f", "b", "d"])
        let porFecha = GrupoRecordatorios.agrupar(t, por: .fecha, listas: [], ahora: ahora, calendario: cal)
        #expect(porFecha.map(\.titulo) == ["Atrasados", "Hoy", "Mañana", "Más adelante", "Sin fecha"])
        #expect(porFecha[1].elementos.map(\.id) == ["f", "c"])
    }

    @Test func elMismoDiaMandaLaPrioridad() {
        let g = GrupoRecordatorios.agrupar([r("a", "Casa", .baja), r("b", "Casa"), r("c", "Casa", .alta)], por: .fecha, listas: [], ahora: ahora, calendario: cal)
        #expect(g[0].elementos.map(\.id) == ["c", "a", "b"])
        #expect(Prioridad.allCases.allSatisfy { Prioridad(escala: $0.escala) == $0 } && Prioridad(escala: 3) == .alta && Prioridad(escala: 0) == .ninguna)
    }

    @Test func lasFechasSeDicen() {
        func t(_ d: Int, _ h: Int? = nil) -> String { Cuando.texto(r("x", "Casa", dias: d, hora: h).inicio!, conHora: h != nil, ahora: ahora, calendario: cal, idioma: Locale(identifier: "es_ES")) }
        #expect(t(0, 8) == "Hoy, 8:00" && t(-1) == "Ayer" && t(1, 17) == "Mañana, 17:00")
        #expect(t(5) == "Lunes 4")
        #expect(t(-10) == "20 dic" && t(9).hasPrefix("8 ene") && t(9).hasSuffix("2027"))
    }

    @Test func losAnexosVanYVuelven() throws {
        let a = Anexo(local: "L", externo: "E", subtareas: [Subtarea(texto: "Una", hecha: true), Subtarea(texto: "Dos")])
        let doc: [String: Any] = ["documents": [["name": "x/\(a.id.uuidString)", "fields": a.campos], ["name": "x/rota", "fields": a.campos], ["name": "x/\(UUID().uuidString)", "fields": [:]]]]
        #expect(try Anexo.leer(JSONSerialization.data(withJSONObject: doc)).lista == [a])
        var e = r("otro", "Casa"); e.externo = "E"
        #expect(a.es(de: e))
        e.externo = "F"; e.id = "L"
        #expect(!a.es(de: e))
        e.externo = nil
        #expect(a.es(de: e))
    }

    @Test func loCompletadoHoyDeOtroDiaVaSinHora() {
        var manana = r("m", "Casa", dias: 1, hora: 10); manana.hecho = true
        let d = Dia(fecha: ahora, elementos: [manana, r("h", "Casa", dias: 0, hora: 9)], calendario: cal)
        #expect(d.conHora.map(\.id) == ["h"] && d.sinHora.map(\.id) == ["m"])
        var h = d.conHora[0]; h.hecho = true
        #expect(d.cambiando(h).conHora[0].hecho && d.cambiando(h).sinHora == d.sinHora)
    }
}

@Suite struct FraseTests {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; return c }()
    /// Miércoles.
    var ahora: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 30, hour: 10, minute: 35))! }
    let cols = ["Personal", "Trabajo", "Universidad"].map { Coleccion(id: $0, nombre: $0, cuenta: "iCloud", tipo: .lista, tinte: Tinte(hex: 0), editable: true) }
    func f(_ t: String) -> Frase { Frase(t, colecciones: cols, ahora: ahora, calendario: cal) }
    func dice(_ t: String) -> String {
        let x = f(t)
        func h(_ m: Int?) -> String { m.map { String(format: "%d:%02d", $0 / 60, $0 % 60) } ?? "-" }
        let d = x.dia.map { d -> String in let c = cal.dateComponents([.year, .month, .day], from: d); return "\(c.day!)/\(c.month!)/\(c.year!)" } ?? "-"
        return "\(x.titulo) | \(d) | \(h(x.empieza)) \(h(x.termina))"
    }

    @Test(arguments: [
        ("revisar informes mañana a las 17", "Revisar informes | 31/12/2026 | 17:00 -"), ("Comprar pan el viernes", "Comprar pan | 1/1/2027 | - -"),
        ("Reunión de 10 a 11:30 el lunes", "Reunión | 4/1/2027 | 10:00 11:30"), ("Cena pasado mañana a las 9 de la noche", "Cena | 1/1/2027 | 21:00 -"),
        ("Tutoría a las 5 durante 45 min", "Tutoría | - | 17:00 17:45"), ("Vuelo a las 07:15 hoy", "Vuelo | 30/12/2026 | 7:15 -"),
        ("Pagar el 4 de enero", "Pagar | 4/1/2027 | - -"), ("Renovar 15/3", "Renovar | 15/3/2027 | - -"), ("Dentista el 12", "Dentista | 12/1/2027 | - -"),
        ("Correr mañana por la mañana", "Correr | 31/12/2026 | 9:00 -"), ("Llamar en 3 días", "Llamar | 2/1/2027 | - -"), ("Clase a las 12:30 una hora y media", "Clase | - | 12:30 14:00"),
        ("Comida de 1 a 3 el sábado", "Comida | 2/1/2027 | 13:00 15:00"), ("Médico el miércoles 9:30", "Médico | 6/1/2027 | 9:30 -"), ("Comprar 2 horas de parking", "Comprar 2 horas de parking | - | - -"),
        ("Leer capítulo 4", "Leer capítulo 4 | - | - -"), ("Mañana", " | 31/12/2026 | - -"), ("Tren 31/2", "Tren 31/2 | - | - -"), ("Taller de 11 a 1", "Taller | - | 11:00 13:00"), ("Pádel esta noche", "Pádel | 30/12/2026 | 21:00 -"),
    ]) func seEntiende(_ t: String, _ sale: String) { #expect(dice(t) == sale) }

    @Test func listaPrioridadYEtiquetas() {
        let x = f("Llamar a Ana @trab !! #rápido #llamadas mañana")
        #expect(x.titulo == "Llamar a Ana" && x.coleccion?.id == "Trabajo" && x.prioridad == .media && x.etiquetas == ["rápido", "llamadas"])
        #expect(f("Escribir a @nadie").titulo == "Escribir a @nadie" && f("Escribir a @nadie").marcas.isEmpty)
        #expect(f("¡Hola!").prioridad == .ninguna)
    }

    @Test func seRepite() {
        #expect(f("Correr cada día").ritmo == .diaria && f("Correr todos los días laborables").ritmo == .laborables && f("Alquiler cada mes").ritmo == .mensual)
        let x = f("Reunión cada lunes a las 9")
        #expect(x.ritmo == .semanal && x.titulo == "Reunión" && dice("Reunión cada lunes a las 9") == "Reunión | 4/1/2027 | 9:00 -")
        #expect(dice("Gimnasio cada miércoles").contains("30/12/2026"))
    }

    @Test func seCambiaSinReescribir() {
        func hora(_ t: String, _ a: Int?, _ b: Int? = nil) -> String { f(t).texto(t, hora: a, hasta: b) }
        func dia(_ t: String, _ n: Int?) -> String { f(t).texto(t, dia: n.map { cal.date(byAdding: .day, value: $0, to: ahora)! }, ahora: ahora, calendario: cal) }
        #expect(hora("prueba hoy 12:00", 780, 870) == "prueba hoy de 13:00 a 14:30" && hora("Cena", 1260) == "Cena a las 21:00")
        #expect(hora("Tutoría a las 5 durante 45 min con Ana", 300, 390) == "Tutoría de 05:00 a 06:30 con Ana" && hora("Reunión de 10 a 11:30 el lunes", nil) == "Reunión el lunes")
        #expect(hora("Pádel esta noche", 1200, 1260) == "Pádel esta noche de 20:00 a 21:00" && hora("Pádel esta noche", nil) == "Pádel hoy")
        #expect(dia("prueba hoy 12:00", 1) == "prueba mañana 12:00" && dia("Cena", 5) == "Cena el 4 de enero de 2027" && dia("Cena el viernes con Ana", nil) == "Cena con Ana")
        #expect(dice(dia("Pádel esta noche", 1)) == "Pádel | 31/12/2026 | 21:00 -" && f("Correr cada lunes").diaFijo && !f("Correr el lunes").diaFijo)
        for t in ["prueba hoy 12:00", "Clase a las 12:30 una hora y media", "Comida de 1 a 3 el sábado", "Pádel esta noche", "Correr mañana por la mañana", "Leer capítulo 4", "Comprar 2 horas de parking"] {
            for (a, b) in [(0, 30), (75, 480), (425, 1439), (600, 660), (1380, 1439)] {
                let x = f(hora(t, a, b)), y = f(hora(t, a))
                #expect(x.empieza == a && x.termina == b && y.empieza == a && x.titulo == f(t).titulo && x.dia == f(t).dia, "\(t) \(a)")
            }
            for n in [0, 1, 3, 40, 400] {
                let x = f(dia(t, n)), d = cal.startOfDay(for: cal.date(byAdding: .day, value: n, to: ahora)!)
                #expect(x.dia == d && x.titulo == f(t).titulo && x.empieza == f(t).empieza, "\(t) \(n)")
            }
        }
    }

    @Test func lasMarcasSenalanLoEntendido() {
        let t = "🎉 Cena mañana a las 21 con Ana", x = f(t)
        #expect(x.marcas.map { (t as NSString).substring(with: NSRange($0)) } == ["mañana", "a las 21"] && x.titulo == "🎉 Cena con Ana")
    }
}

@Suite struct ListasTests {
    let r = RecordatorioTests()

    @Test func lasListasInteligentesFiltran() {
        let t = [r.r("a", "Casa", dias: 0), r.r("b", "Casa"), r.r("c", "Trabajo", dias: 6, hora: 9, .alta), r.r("d", "Trabajo", dias: 7), r.r("e", "Casa", dias: -2, .alta)]
        let et = ["a": ["rápido"], "c": ["rápido", "otra"]]
        func sale(_ f: Filtro) -> [String] { t.filter { f.entra($0, etiquetas: et[$0.id] ?? [], ahora: r.ahora, calendario: r.cal) }.map(\.id) }
        #expect(sale(Filtro()) == [] && Filtro().vacio)
        #expect(sale(Filtro(plazo: .semana)) == ["a", "c"] && sale(Filtro(plazo: .atrasados)) == ["e"] && sale(Filtro(plazo: .sinFecha)) == ["b"] && sale(Filtro(plazo: .conFecha)) == ["a", "c", "d", "e"])
        #expect(sale(Filtro(plazo: .semana, etiqueta: "rápido", prioridad: .alta)) == ["c"])
        #expect(sale(Filtro(todas: false, plazo: .hoy, prioridad: .alta)) == ["a", "c", "e"])
        #expect(sale(Filtro(etiqueta: "rápido", lista: "Casa")) == ["a"])
    }

    @Test func vanYVuelvenDeFirestore() throws {
        func vuelve<P: Propio>(_ p: P) throws -> P? { try P.leer(JSONSerialization.data(withJSONObject: ["documents": [["name": "x/\(p.id.uuidString)", "fields": p.campos]]])).lista.first }
        let f = Filtro(nombre: "Esta semana", color: 3, todas: false, plazo: .semana, etiqueta: "rápido", prioridad: .alta, lista: "L")
        #expect(try vuelve(f) == f)
        let s = Apartado(lista: "L", nombreLista: "Viajes", nombre: "Maleta", orden: 2, plegado: true)
        #expect(try vuelve(s) == s)
        let a = Anexo(local: "L", externo: nil, etiquetas: ["rápido"], apartado: s.id, alarma: true)
        #expect(try vuelve(a) == a && !a.vacio && Anexo(local: "x", externo: nil).vacio)
    }

    @Test func leeLosAnexosDeAntes() throws {
        let viejo = #"{"id":"6B29FC40-CA47-1067-B31D-00DD010662DA","local":"L","subtareas":[]}"#
        #expect(try JSONDecoder().decode(Anexo.self, from: Data(viejo.utf8)).etiquetas == [])
        let a = Anexo(local: "L", externo: "E", etiquetas: ["x"], alarma: true)
        #expect(try JSONDecoder().decode(Anexo.self, from: JSONEncoder().encode(a)) == a)
    }

    @Test func laSeccionSigueASuLista() {
        let s = Apartado(lista: "vieja", nombreLista: "Casa", nombre: "Cocina", orden: 0)
        let casa = r.l("Casa"), otra = Coleccion(id: "vieja", nombre: "Otra", cuenta: "", tipo: .lista, tinte: Tinte(hex: 0), editable: true)
        #expect(s.es(de: casa, entre: [casa]) && !s.es(de: casa, entre: [casa, otra]) && s.es(de: otra, entre: [casa, otra]))
    }
}

@Suite struct NotasTests {
    let a = URL(string: "https://a.com/x")!

    @Test func seJuntanYSeSeparan() {
        #expect(Notas.juntar(nil, nil) == "" && Notas.juntar(nil, a) == "https://a.com/x" && Notas.juntar("Hola", a) == "https://a.com/x\nHola")
        #expect(Notas.juntar("Ver https://a.com/x", a) == "Ver https://a.com/x")
        for (n, u) in [(nil, a), ("Hola", a), ("Hola\nadiós", nil), (nil, nil), ("Ver https://a.com/x aquí", a)] as [(String?, URL?)] {
            let v = Notas.separar(Notas.juntar(n, u), antes: u)
            #expect(v.notas == n && v.enlace == u)
        }
        #expect(Notas.separar("www.a.com", antes: nil).enlace?.absoluteString == "https://www.a.com")
        #expect(Notas.separar("Hola", antes: a).enlace == nil && Notas.separar("  \n ", antes: a).notas == nil)
        // Uno raro que puso otra app no se pierde al editar las notas.
        let raro = URL(string: "message://abc")!
        #expect(Notas.separar(Notas.juntar("Hola", raro) + "!", antes: raro) == ("Hola!", raro))
    }

    @Test func encuentraEnlaces() {
        #expect(Notas.enlaces("Mira (https://a.com/x). Y <https://b.es/?q=1>, y https://a.com/x").map(\.absoluteString) == ["https://a.com/x", "https://b.es/?q=1"])
        #expect(Notas.enlaces("ana@www.a.com file:///etc/passwd ftp://a.com").isEmpty)
    }

    @Test func encuentraLaReunion() {
        let c = Coleccion(id: "c", nombre: "C", cuenta: "", tipo: .calendario, tinte: Tinte(hex: 0), editable: true)
        func e(_ lugar: String?, _ notas: String?, _ url: String? = nil) -> URL? {
            var e = Elemento(id: "e", tipo: .evento, titulo: "R", coleccion: c, lugar: lugar, enlace: url.flatMap(URL.init(string:)))
            e.notas = notas
            return e.videollamada
        }
        #expect(e(nil, "Ver https://a.com y https://meet.google.com/abc-defg-hij")?.host == "meet.google.com")
        #expect(e("https://us02web.zoom.us/j/123?pwd=x", nil) != nil && e(nil, nil, "https://teams.microsoft.com/l/meetup-join/19%3a") != nil)
        #expect(e(nil, "https://eur01.safelinks.protection.outlook.com/?url=https%3A%2F%2Fteams.microsoft.com%2Fl%2Fmeetup-join%2F19&data=05") != nil)
        #expect(e("Sala 2", "https://zoom.us/pricing https://meet.google.com https://zoom.us.malo.com/j/1") == nil && e(nil, nil, "agendia://bloque/x") == nil)
    }
}

@Suite struct PlanTests {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; return c }()
    let c = Coleccion(id: "c", nombre: "Agendia", cuenta: "", tipo: .calendario, tinte: Tinte(hex: 0), editable: true)
    func f(_ h: Int, _ m: Int = 0, dia: Int = 30) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: h, minute: m))! }
    func ev(_ id: String, _ a: Date, _ b: Date) -> Elemento { Elemento(id: id, tipo: .evento, titulo: id, coleccion: c, inicio: a, fin: b) }
    func re(_ id: String) -> Elemento { Elemento(id: id, tipo: .recordatorio, titulo: id, coleccion: c, inicio: f(0), sinHora: true) }
    var plan: Plan { Plan(dia: Dia(fecha: f(12), elementos: [ev("Visita", f(9), f(11)), ev("Reunión", f(12), f(13)), re("a"), re("b"), re("d")], calendario: cal), coleccion: c, minutos: ["b": 90]) }

    @Test func encuentraHuecos() {
        #expect(plan.huecos(ahora: f(8, dia: 29)) == [.init(660, 720), .init(780, 1320)] && plan.libre(ahora: f(8, dia: 29)) == "10 h libres")
        #expect(plan.huecos(ahora: f(11, 20)) == [.init(690, 720), .init(780, 1320)])
        #expect(plan.huecos(ahora: f(22, 10)).isEmpty && plan.libre(ahora: f(23)) == "Sin huecos libres")
        #expect(plan.horas(ahora: f(10)) == 8...22 && plan.horas(ahora: f(6, 30)) == 6...22 && plan.horas(ahora: f(21, 5)) == 8...24)
        // Una guardia que empezó ayer ocupa desde medianoche, y la de esta noche, hasta el final.
        let g = Plan(dia: Dia(fecha: f(0), elementos: [ev("Ayer", f(20, dia: 29), f(10)), ev("Hoy", f(20), f(8, dia: 31))], calendario: cal), coleccion: c)
        #expect(g.huecos(ahora: f(8, dia: 29)) == [.init(600, 1200)] && g.horas(ahora: f(12)) == 0...24)
    }

    @Test func colocaMueveYEstira() {
        var p = plan
        let ahora = f(8, dia: 29)
        #expect(p.colocar(p.dia.sinHora[0], ahora: ahora) && p.ratos["a"] == .init(660, 690))
        #expect(p.colocar(p.dia.sinHora[1], ahora: ahora) && p.ratos["b"] == .init(780, 870))
        #expect(p.sueltos.map(\.id) == ["d"] && p.lapices == 2)
        p.poner("a", en: 1435); #expect(p.ratos["a"] == .init(1410, 1440))
        p.poner("a", en: 540); p.estirar("a", hasta: 500); #expect(p.ratos["a"] == .init(540, 555))
        let s = p.puestos.first { $0.id == "a" }!
        #expect(s.lapiz && s.columnas == 2 && s.elemento.inicio == f(9))
        p.quitar("a"); #expect(p.sueltos.map(\.id) == ["a", "d"] && p.duracion(p.dia.sinHora[0]) == 15)
        p.alargar(p.dia.sinHora[1]); #expect(p.duracion(p.dia.sinHora[1]) == 120)
        p.alargar(p.dia.sinHora[1]); #expect(p.duracion(p.dia.sinHora[1]) == 15)
        var lleno = Plan(dia: Dia(fecha: f(0), elementos: [ev("Todo", f(9), f(21, 50)), re("a")], calendario: cal), coleccion: c)
        #expect(!lleno.colocar(lleno.dia.sinHora[0], ahora: ahora) && lleno.lapices == 0)
    }

    @Test func juntarHaceUnBloque() {
        var p = plan
        p.poner("a", en: 660)
        let clave = p.juntar("b", con: p.puestos.first { $0.id == "a" }!)
        // Quiere dos horas, pero a las 12 hay una reunión.
        #expect(p.ratos == [clave: .init(660, 720)] && p.lapices == 1 && p.puestos.first { $0.id == clave }?.tareas.map(\.id) == ["a", "b"])
        p.poner(clave, en: 780)
        p.juntar("d", con: p.puestos.first { $0.id == clave }!)
        #expect(p.ratos[clave] == .init(780, 930) && p.sueltos.isEmpty)
        let sobre = p.puestos.first { $0.id == clave }!
        #expect(!p.admite(clave, sobre: sobre) && !p.admite("a", sobre: p.puestos.first { $0.id == "Visita" }!))
        p.renombrar(clave, "  "); p.renombrar(clave, " Papeleo ")
        let k = p.cambios
        #expect(k.nuevos.map(\.titulo) == ["Papeleo"] && k.nuevos[0].bloque != nil && k.recordatorios.allSatisfy { $0.bloque == k.nuevos[0].bloque && $0.despues.sinHora && $0.despues.inicio == f(0) })
        #expect(k.recordatorios.map(\.minutos) == [30, 90, 30])
        p.quitar(clave); #expect(p.lapices == 0 && p.sueltos.count == 3 && p.nuevos.isEmpty)
    }

    @Test func unBloqueQueYaEstaba() {
        let u = UUID()
        var b = ev("Papeleo", f(16), f(17)); b.tipo = .bloque; b.enlace = MarcaBloque.url(u)
        let dia = Dia(fecha: f(0), elementos: [b, re("a"), re("b"), re("d")], bloques: ["a": u, "d": UUID()], calendario: cal)
        #expect(dia.tareas[u]?.map(\.id) == ["a"] && dia.sinHora.map(\.id) == ["b", "d"] && dia.pendientes(ahora: f(8)) == 4)
        var hecha = re("a"); hecha.hecho = true
        #expect(dia.cambiando(hecha).tareas[u]?.first?.hecho == true)
        var p = Plan(dia: dia, coleccion: c)
        p.juntar("b", con: p.puestos[0])
        #expect(p.lapices == 1 && p.ratos.isEmpty && p.cambios.bloques.isEmpty && p.cambios.recordatorios.first?.bloque == u)
        p.juntar("d", con: p.puestos[0])
        #expect(p.lapices == 1 && p.cambios.bloques.first?.despues.fin == f(17, 30))
        p.quitar("Papeleo"); #expect(p.lapices == 0 && p.sueltos.count == 2)
    }

    @Test func aceptarYCambiosDeFuera() {
        var p = plan
        p.poner("a", en: 660); _ = p.nuevoBloque(ahora: f(8, dia: 29))
        let k = p.cambios
        #expect(k.recordatorios.count == 1 && k.recordatorios[0].despues.inicio == f(11) && k.recordatorios[0].despues.fin == nil && k.recordatorios[0].despues.avisos == [0] && k.nuevos.first?.inicio == f(13))
        p.actualizar(Dia(fecha: f(12), elementos: [re("b")], calendario: cal))
        #expect(p.lapices == 1 && p.sueltos.map(\.id) == ["b"])
    }

    @Test func losAnexosGuardanDuracionYBloque() throws {
        let a = Anexo(local: "L", externo: nil, minutos: 45, bloque: UUID())
        let v = try Anexo.leer(JSONSerialization.data(withJSONObject: ["documents": [["name": "x/\(a.id.uuidString)", "fields": a.campos]]])).lista.first
        #expect(v == a && !a.vacio)
    }
}

@Suite struct ResumenTests {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; return c }()
    func f(_ h: Int, _ m: Int = 0, dia: Int = 30) -> Date { cal.date(from: DateComponents(year: 2026, month: 12, day: dia, hour: h, minute: m))! }
    func c(_ id: String, _ cuenta: String, _ t: Coleccion.Tipo = .calendario, editable: Bool = true) -> Coleccion { Coleccion(id: id, nombre: id, cuenta: cuenta, tipo: t, tinte: Tinte(rojo: 0, verde: 0, azul: 0), editable: editable) }
    func ev(_ t: String, _ a: Date, _ b: Date, _ k: Coleccion) -> Elemento { Elemento(id: t + k.id, tipo: .evento, titulo: t, coleccion: k, inicio: a, fin: b) }

    @Test func barraDeMenus() {
        let k = c("A", "1"), d = Dia(fecha: f(0), elementos: [ev("Reunión de departamento", f(10), f(11, 30), k), ev("Pádel", f(18), f(19), k)], calendario: cal)
        #expect(d.rotulo(f(11, 5)) == "Reunión · 25 min")
        #expect(d.rotulo(f(12)) == nil && d.rotulo(f(17, 48)) == "Pádel · en 12 min" && d.rotulo(f(17, 0)) == "Pádel · en 1 h")
        #expect(d.proximos(f(11, 5)).map(\.titulo) == ["Pádel"] && d.proximos(f(20)).isEmpty)
        #expect("Electroencefalografía".corto() == "Electroencefalogr…" && "Comida con Marta".corto() == "Comida con Marta" && "Ir a por el pan de Lucía y Juan".corto() == "Ir a por el pan")
    }

    @Test func repetidosEnVariasCuentas() {
        let a = c("A", "1", editable: false), b = c("B", "2"), a2 = c("A2", "1")
        let x = ev("Sesión clínica", f(9), f(10), a), y = ev("sesion clinica ", f(9), f(10), b), z = ev("Sesión clínica", f(9), f(11), b)
        #expect([x, y, z].sinRepetidos.map(\.id) == [y.id, z.id])
        let dos = [ev("Visita", f(9), f(10), a), ev("Visita", f(9), f(10), a2)]
        #expect(dos.sinRepetidos == dos)
    }

    @Test func posponerYConvertir() {
        let l = c("L", "i", .lista), k = c("K", "i")
        var r = Elemento(id: "r", tipo: .recordatorio, titulo: "Llamar", coleccion: l, inicio: f(9)); r.avisos = [0]; r.notas = "Con calma"
        #expect(r.pospuesto(15, ahora: f(8), cal).inicio == f(9, 15) && r.pospuesto(15, ahora: f(12, 3), cal).inicio == f(12, 18))
        let s = Elemento(id: "s", tipo: .recordatorio, titulo: "Pan", coleccion: l, inicio: f(0), sinHora: true), p = s.pospuesto(240, ahora: f(12), cal)
        #expect(p.inicio == f(16) && !p.sinHora && p.avisos == [0])
        let e = r.comoEvento(en: k, minutos: 45, subtareas: ["Buscar el número"], ahora: f(8), cal)
        #expect(e.tipo == .evento && e.fin == f(9, 45) && e.notas == "Con calma\n– Buscar el número" && e.id.isEmpty)
        #expect(s.comoEvento(en: k, minutos: 30, subtareas: [], ahora: f(8), cal).sinHora)
        var o = ev("Comida", f(14), f(15), k); o.lugar = "Casa Pepe"; o.enlace = URL(string: "https://ejemplo.es"); o.avisos = [10, 60]; o.repetido = true
        let v = o.comoRecordatorio(en: l)
        #expect(v.notas == "Casa Pepe\nhttps://ejemplo.es" && v.avisos == [10] && v.inicio == f(14) && v.fin == nil)
        #expect(!o.copia(en: k).repetido && o.copia(en: k).lugar == "Casa Pepe")
    }
}

@Suite struct TiempoTests {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Madrid")!; return c }()

    @Test func partesDelDia() throws {
        let dia = cal.date(from: DateComponents(year: 2026, month: 12, day: 31))!
        // Mañana casi siempre despejada, tarde con dos horas de lluvia y noche sin datos salvo una hora.
        let horas = (0..<24).map { dia.timeIntervalSince1970 + Double($0) * 3600 }
        let grados: [Double?] = (0..<24).map { $0 < 7 ? -5 : $0 < 14 ? 8.6 : $0 < 20 ? 12 : $0 == 21 ? 6 : nil }
        let codigos: [Double?] = (0..<24).map { [9: 2, 16: 61, 17: 80, 15: 3, 18: 3, 21: 0][$0] ?? ($0 < 14 ? 0 : 3) }
        func lista(_ x: [Double?]) -> [Any] { x.map { $0 as Any? ?? NSNull() } }
        let d = try JSONSerialization.data(withJSONObject: ["utc_offset_seconds": 0, "hourly": ["time": horas, "temperature_2m": lista(grados), "weather_code": lista(codigos)]])
        let t = try Tiempo(d, calendario: cal)
        #expect(t.parte(.manana, de: dia, calendario: cal) == .init(cielo: .despejado, grados: 9))
        #expect(t.parte(.tarde, de: dia, calendario: cal) == .init(cielo: .lluvia, grados: 12))
        #expect(t.parte(.noche, de: dia, calendario: cal) == .init(cielo: .despejado, grados: 6))
        #expect(t.parte(.noche, de: dia + 86400, calendario: cal) == nil)
        #expect(throws: (any Error).self) { try Tiempo(Data("{\"error\":true}".utf8), calendario: cal) }
    }

    @Test func laPosicionVaRedondeada() {
        let u = Tiempo.direccion(latitud: 40.416775, longitud: -3.703790).absoluteString
        #expect(u.contains("latitude=40.4&longitude=-3.7&") && !u.contains("40.41"))
    }
}

@Suite struct LugarTests {
    @Test func nombreYDireccion() {
        let l = Lugar(texto: "Hospital Central\nCalle Mayor 28, 2\n39001 Santander, España")
        #expect(l.nombre == "Hospital Central" && l.direccion == "Calle Mayor 28, 2, 39001 Santander, España")
        #expect(Lugar(texto: "Despacho 3").direccion == nil)
        #expect(Lugar(nombre: "Museo", direccion: "Calle Mayor 1\n39001 Santander").texto == "Museo\nCalle Mayor 1, 39001 Santander")
        #expect(Lugar(nombre: "Calle Mayor 1", direccion: "Calle Mayor 1, 39001 Santander").texto == "Calle Mayor 1, 39001 Santander")
        #expect(Lugar(nombre: "Santander", direccion: "").texto == "Santander")
    }

    @Test func ruta() {
        #expect(Lugar(texto: "Casa", punto: Punto(latitud: 43.46, longitud: -3.8)).ruta?.absoluteString == "maps://?daddr=43.46,-3.8")
        #expect(Lugar(texto: "Museo\nCalle Mayor 1").ruta?.absoluteString == "maps://?daddr=Museo,%20Calle%20Mayor%201")
        #expect(Lugar(texto: "").ruta == nil)
    }

    @Test func enElElemento() {
        var e = Elemento(id: "a", tipo: .evento, titulo: "A", coleccion: Coleccion(id: "c", nombre: "C", cuenta: "", tipo: .calendario, tinte: Tinte(rojo: 0, verde: 0, azul: 0), editable: true))
        let p = Punto(latitud: 1, longitud: 2)
        e.sitio = Lugar(texto: "Casa", punto: p)
        #expect(e.lugar == "Casa" && e.punto == p && e.copia(en: e.coleccion).punto == p)
        e.sitio = nil
        #expect(e.lugar == nil && e.punto == nil)
    }
}

@Suite struct NotaTests {
    let r = RecordatorioTests()
    func n(_ b: [Bloque]) -> Nota { Nota(titulo: "A", bloques: b) }
    func dice(_ n: Nota) -> [String] { n.bloques.map { "\($0.clase.rawValue):\($0.nivel > 0 ? "\($0.nivel):" : "")\($0.texto)" } }

    @Test func vaYVuelveDeFirestore() throws {
        let v = Vinculo(tipo: .evento, local: "L", externo: "E", titulo: "Tutorías", inicio: Date(timeIntervalSince1970: 1_800_000_000), serie: true, repetido: true)
        let a = Nota(titulo: "Memoria", madre: UUID(), bloques: [Bloque(.encabezado, "Qué falta"), Bloque(.tarea, "Pedir", hecha: true, nivel: 2), Bloque(.vinculo, vinculo: v), Bloque(.pagina, pagina: UUID())], vinculos: [v],
                     creada: Date(timeIntervalSince1970: 1_700_000_000.4), cambiada: .now, plegada: true)
        func leer(_ c: [String: Any]) throws -> Nota? { try Nota.leer(JSONSerialization.data(withJSONObject: ["documents": [["name": "x/\(a.id.uuidString)", "fields": c]]])).lista.first }
        #expect(try leer(a.campos) == a)
        #expect(try JSONDecoder().decode(Nota.self, from: JSONEncoder().encode(a)) == a)
        // Una lista vacía llega de Firestore sin «values».
        #expect(try leer(["titulo": ["stringValue": "B"], "bloques": ["arrayValue": [String: Any]()]])?.bloques == [])
        let raro = try leer(["titulo": ["stringValue": "B"], "bloques": ["arrayValue": ["values": [["mapValue": ["fields": ["id": ["stringValue": UUID().uuidString], "clase": ["stringValue": "proyecto"], "texto": ["stringValue": "hola"]]]]]]]])
        #expect(raro.map(dice) == ["texto:hola"])
    }

    @Test func contenidoVaYVuelve() throws {
        var t = Tabla([["Apartado", "Páginas"], ["Uno", "2"]])!
        t.alinear(t.columnas[1].id, .derecha); t.medir([420, 220])
        let a = Nota(titulo: "Con todo", bloques: [Bloque(.tabla, tabla: t), Bloque(.imagen, "Pie", adjunto: Adjunto(archivo: "Tejados.jpg", bytes: 900, ancho: 4000, alto: 3000, tamano: .ancha)), Bloque(.archivo, adjunto: Adjunto(archivo: "Acta.pdf", bytes: 12)), Bloque(.punto, pista: "Quién viene")],
                     creada: Date(timeIntervalSince1970: 1_700_000_000), plantilla: true)
        func leer(_ c: [String: Any]) throws -> Nota? { try Nota.leer(JSONSerialization.data(withJSONObject: ["documents": [["name": "x/\(a.id.uuidString)", "fields": c]]])).lista.first }
        #expect(try leer(a.campos) == a && JSONDecoder().decode(Nota.self, from: JSONEncoder().encode(a)) == a)
        #expect(a.contiene("apartado") && a.contiene("acta") && a.contiene("pie") && !a.contiene("quien") && a.plantilla)
        // Lo guardado con la 1.1 no sabe nada de esto.
        let vieja = #"{"id":"6E2C6B2E-3B0B-4B43-9E37-000000000001","titulo":"A","bloques":[{"id":"6E2C6B2E-3B0B-4B43-9E37-000000000002","clase":"texto","texto":"x","hecha":false,"nivel":0}],"vinculos":[],"creada":0,"cambiada":0,"plegada":false}"#
        let v = try JSONDecoder().decode(Nota.self, from: Data(vieja.utf8))
        #expect(v.bloques.first?.tabla == nil && !v.plantilla)
        // Una tabla sin nada dentro no rompe la página.
        #expect(try leer(["titulo": ["stringValue": "B"], "bloques": ["arrayValue": ["values": [["mapValue": ["fields": ["id": ["stringValue": UUID().uuidString], "clase": ["stringValue": "tabla"]]]]]]]])?.bloques.first?.clase == .texto)
    }

    @Test func tablas() {
        var t = Tabla(columnas: 2, filas: 2)
        func dice() -> [String] { t.filas.map { $0.celdas.joined(separator: "|") } }
        let a = t.sitio(0, 0)!, b = t.sitio(0, 1)!, c = t.sitio(1, 0)!
        t[a] = "a"; t[b] = "b"; t[c] = "c"
        #expect(dice() == ["a|b", "c|"] && t.siguiente(a, 1) == b && t.siguiente(b, 1) == c && t.siguiente(a, -1) == nil && t.siguiente(t.sitio(1, 1)!, 1) == nil)
        #expect(t.vecina(a, 1) == c && t.vecina(c, 1) == nil && t.vecina(a, -1) == nil)
        t.anadirColumna(en: 1); t.anadirFila(en: 1)
        #expect(dice() == ["a||b", "||", "c||"])
        t.duplicar(columna: t.columnas[2].id); t.duplicar(fila: t.filas[0].id)
        #expect(dice() == ["a||b|b", "a||b|b", "|||", "c|||"] && Set(t.filas.map(\.id)).count == 4 && Set(t.columnas.map(\.id)).count == 4)
        t.mover(columna: 0, a: 2); t.mover(fila: 3, a: 0)
        #expect(dice() == ["||c|", "|b|a|b", "|b|a|b", "|||"])
        t.quitar(columna: t.columnas[0].id); t.quitar(fila: t.filas[3].id)
        #expect(dice() == ["|c|", "b|a|b", "b|a|b"] && t.anchos(600) == [200, 200, 200])
        while t.columnas.count > 1 { t.quitar(columna: t.columnas[0].id) }
        t.quitar(columna: t.columnas[0].id)
        #expect(t.columnas.count == 1)
        for _ in 0..<20 { t.anadirColumna() }
        #expect(t.columnas.count == Tabla.columnasMaximas)
    }

    @Test func hojasDeCalculo() {
        #expect(Tabla.leer("uno\ndos") == nil && Tabla.leer("a\tb\r\nc\td\r\n")! == [["a", "b"], ["c", "d"]])
        var t = Tabla(columnas: 2, filas: 2)
        let u = t.pegar([["1", "2"], ["3", "4"]], en: t.sitio(1, 1)!)
        #expect(t.filas.map(\.celdas) == [["", "", ""], ["", "1", "2"], ["", "3", "4"]] && u == t.sitio(2, 2))
        let p = Bloque.partir("Antes\nA\tB\n1\t2\nDespués\n\tsangrada\n\totra\nuna\tsola")
        #expect(p.map(\.clase) == [.texto, .tabla, .texto, .texto, .texto, .texto] && p[1].tabla?.filas.map(\.celdas) == [["A", "B"], ["1", "2"]] && p[1].suelto() == "A\tB\n1\t2")
    }

    @Test func loQueCuestaRehacerNoSeBorraDeUnToque() {
        var a = n([Bloque(.tabla, tabla: Tabla()), Bloque(.texto, "x")])
        #expect(a.juntar(a.bloques[1].id)?.id == a.bloques[0].id && dice(a) == ["tabla:", "texto:x"])
        a.bloques[1].texto = ""
        #expect(a.juntar(a.bloques[1].id)?.id == a.bloques[0].id && dice(a) == ["tabla:"])
        var b = n([Bloque(.texto, "a"), Bloque()])
        let f = Bloque(.archivo, adjunto: Adjunto(archivo: "x"))
        b.meter([f], antesDe: nil)
        #expect(dice(b) == ["texto:a", "archivo:", "texto:"])
        b.meter([Bloque(.separador)], antesDe: b.bloques[0].id)
        #expect(dice(b) == ["separador:", "texto:a", "archivo:", "texto:"])
    }

    @Test func archivosQueSobran() {
        let b = { (n: String) in Bloque(.archivo, adjunto: Adjunto(archivo: n)) }
        let quedan = [Nota(titulo: "Otra", bloques: [b("comun.pdf")]), Nota(titulo: "Plantilla", bloques: [Bloque()], plantilla: true)]
        // Lo que usa otra nota no sobra, y lo repetido cuenta una vez.
        #expect(Adjunto.sobran([b("a.pdf"), Bloque(.texto, "x"), b("comun.pdf"), b("a.pdf"), b("b.png")].compactMap(\.adjunto), quedan: quedan).map(\.archivo) == ["a.pdf", "b.png"])
        #expect(Adjunto.sobran([], quedan: []).isEmpty)
    }

    @Test func adjuntos() {
        let hay: Set = ["Acta.pdf", "Acta 2.pdf", "sin"]
        #expect(Adjunto.libre("Acta.pdf", hay.contains) == "Acta 3.pdf" && Adjunto.libre("sin", hay.contains) == "sin 2" && Adjunto.libre("a/b:c.txt", hay.contains) == "a-b-c.txt" && Adjunto.libre(" . ", hay.contains) == "Archivo")
        #expect(Adjunto(archivo: "x.xlsx").siglas == "XLS" && Adjunto(archivo: "x").siglas == "" && Adjunto(archivo: "x.keynote").siglas == "KEYN")
        #expect(Adjunto.Tamano.cerca(de: 500) == .pequena && Adjunto.Tamano.cerca(de: 530) == .columna && Adjunto.Tamano.cerca(de: 900) == .ancha)
        let m = Adjunto(archivo: "x", ancho: 4000, alto: 2000).medida(860, tope: 748), v = Adjunto(archivo: "x", ancho: 1000, alto: 4000).medida(640, tope: 748), p = Adjunto(archivo: "x", ancho: 200, alto: 100).medida(640, tope: 748)
        #expect(m.ancho == 748 && m.alto == 374 && v.alto == 720 && v.ancho == 180 && p.ancho == 200)
    }

    @Test func plantillas() {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/Madrid")!
        let d = cal.date(from: DateComponents(year: 2027, month: 1, day: 7, hour: 10))!, p = Plantilla.hechas
        #expect(p.map { $0.titulo(d, cal) } == ["Reunión, jueves 7 de enero", "Sesión clínica, jueves 7 de enero", "Clase, jueves 7 de enero", "Viaje", "Jueves 7 de enero"])
        #expect(Set(p[0].copia.map(\.id)).isDisjoint(with: p[0].bloques.map(\.id)) && p[0].copia[1].pista == "Quién viene")
        // La última línea, aunque esté vacía, es de la plantilla.
        let x = Nota(titulo: "R", bloques: p[1].copia)
        #expect(x.limpia.bloques.count == 6 && Nota(bloques: p[1].copia + [Bloque()]).limpia.bloques.count == 6)
        let mia = Plantilla(Nota(titulo: "Guardia", bloques: [Bloque(.encabezado, "Ingresos"), Bloque(.vinculo), Bloque(.encabezado, "Pendiente"), Bloque(.tarea, "Pase", hecha: true)]))
        #expect(mia.detalle == "Ingresos, Pendiente" && mia.titulo(d, cal) == "Guardia, jueves 7 de enero" && mia.copia.count == 3 && mia.copia.last?.hecha == false)
    }

    @Test func repartoAlArrastrar() {
        let m = [40.0, 60, 40, 40]
        #expect(Reparto(0, 25, m).hasta == 0 && Reparto(0, 31, m).hasta == 1 && Reparto(0, 500, m).hasta == 3 && Reparto(3, -21, m).hasta == 2 && Reparto(1, 0, m).hasta == 1)
        let r = Reparto(0, 85, m)
        #expect(r.hasta == 2 && (0..<4).map { r.aparta($0, m) } == [0, -40, -40, 0] && r.hueco(m) == 100)
        let s = Reparto(3, -75, m)
        #expect(s.hasta == 1 && (0..<4).map { s.aparta($0, m) } == [0, 40, 40, 0] && s.hueco(m) == -100)
    }

    @Test func introParte() {
        var a = n([Bloque(.texto, "Hola 🎉 mundo"), Bloque(.tarea, "Uno")])
        let s = a.partir(a.bloques[0].id, en: 8)
        #expect(dice(a) == ["texto:Hola 🎉 ", "texto:mundo", "tarea:Uno"] && s == a.bloques[1].id)
        let t = a.partir(a.bloques[2].id, en: 3)!
        #expect(dice(a).suffix(2) == ["tarea:Uno", "tarea:"])
        #expect(a.partir(t, en: 0) == t && dice(a).last == "texto:")
        var e = n([Bloque(.encabezado, "Título")])
        let id = e.bloques[0].id
        #expect(e.partir(id, en: 0) == id && dice(e) == ["texto:", "encabezado:Título"])
        _ = e.partir(id, en: 6)
        #expect(dice(e) == ["texto:", "encabezado:Título", "texto:"])
    }

    @Test func retrocesoJunta() {
        var a = n([Bloque(.texto, "Hola "), Bloque(.punto, "mundo", nivel: 1)])
        let id = a.bloques[1].id
        #expect(a.juntar(id)! == (id, 0) && dice(a)[1] == "punto:mundo")
        #expect(a.juntar(id)! == (id, 0) && dice(a)[1] == "texto:mundo")
        #expect(a.juntar(id)! == (a.bloques[0].id, 5) && dice(a) == ["texto:Hola mundo"])
        #expect(a.juntar(a.bloques[0].id) == nil)
        var b = n([Bloque(.separador), Bloque(.texto, "x")])
        _ = b.juntar(b.bloques[1].id)
        #expect(dice(b) == ["texto:x"])
    }

    @Test func pegarVariasLineas() {
        let t = "# Título\n\n- uno\n  - dos\n- [x] hecho\n1. primero\n```\nlet a = 1\n  b\n```\nfin"
        let p = Bloque.partir(t)
        #expect(dice(n(p)) == ["encabezado:Título", "punto:uno", "punto:1:dos", "tarea:hecho", "numero:primero", "codigo:let a = 1\n  b", "texto:fin"] && p[3].hecha)
        var a = n([Bloque(.texto, "Hola mundo")])
        let f = a.pegar(Bloque.partir("uno\n- dos"), en: a.bloques[0].id, 5, quitando: 0)!
        #expect(dice(a) == ["texto:Hola uno", "punto:dosmundo"] && f == (a.bloques[1].id, 3))
        var b = n([Bloque()])
        _ = b.pegar(p, en: b.bloques[0].id, 0, quitando: 0)
        #expect(b.bloques.count == 7 && dice(b)[0] == "encabezado:Título")
        var c = n([Bloque(.texto, "ab")])
        let g = c.pegar([Bloque(.separador)], en: c.bloques[0].id, 1, quitando: 0)!
        #expect(dice(c) == ["texto:a", "separador:", "texto:b"] && g == (c.bloques[2].id, 0))
    }

    @Test func menuDeInsertar() {
        var a = n([Bloque(.texto, "Algo"), Bloque()])
        let x = a.bloques[0].id, y = a.bloques[1].id
        #expect(a.insertar(Bloque(.encabezado), en: x) == x && dice(a) == ["encabezado:Algo", "texto:"])
        #expect(a.insertar(Bloque(.separador), en: y) == a.bloques[2].id && dice(a) == ["encabezado:Algo", "separador:", "texto:"])
        #expect(a.insertar(Bloque(.vinculo), en: x) == a.bloques[2].id || a.bloques[1].clase == .vinculo)
    }

    @Test func moverBloques() {
        var a = n(["a", "b", "c", "d"].map { Bloque(.texto, $0) })
        a.mover([a.bloques[1].id, a.bloques[2].id], 1)
        #expect(a.bloques.map(\.texto) == ["a", "d", "b", "c"])
        a.mover([a.bloques[2].id, a.bloques[3].id], 1)
        a.mover([a.bloques[2].id, a.bloques[3].id], -1)
        #expect(a.bloques.map(\.texto) == ["a", "b", "c", "d"])
    }

    @Test func numeracionYExtracto() {
        let b = [Bloque(.numero, "a"), Bloque(.numero, "b"), Bloque(.numero, "x", nivel: 1), Bloque(.numero, "c"), Bloque(.numero, "y", nivel: 1), Bloque(.texto, "."), Bloque(.numero, "d")]
        #expect(b.map { Nota.numeros(b)[$0.id] } == [1, 2, 1, 3, 1, nil, 1])
        let a = n([Bloque(.encabezado, "Temas"), Bloque(.texto, " Uno  dos "), Bloque(.tarea, "ya", hecha: true), Bloque(.punto, "tres"), Bloque()])
        #expect(a.extracto == "Uno dos\ntres" && a.limpia.bloques.count == 4 && !a.vacia && Nota(bloques: [Bloque()]).vacia && a.contiene("tres"))
        #expect(Bloque.atajo("- uno")?.clase == .punto && Bloque.atajo("12. uno")?.resto == "uno" && Bloque.atajo("2026. uno") == nil && Bloque.atajo("-uno") == nil && Bloque.atajo("---")?.clase == .separador)
    }

    @Test func elArbolNoSePierdeNada() {
        let d = Nota(titulo: "Docencia"), v = Nota(titulo: "Viajes", plegada: true)
        let m = Nota(titulo: "Memoria", madre: d.id), l = Nota(titulo: "Lisboa", madre: v.id), h = Nota(titulo: "Huérfana", madre: UUID()), x = Nota(titulo: "Anexo", madre: m.id)
        #expect(Rama.visibles([m, l, d, v, h, x]).map { "\($0.nivel)\($0.nombre)" } == ["0Docencia", "1Memoria", "2Anexo", "0Huérfana", "0Viajes"])
        #expect(Rama.descendencia(d.id, en: [m, l, d, v, h, x]) == [d.id, m.id, x.id])
        var a = Nota(titulo: "A"), b = Nota(titulo: "B", madre: a.id); a.madre = b.id
        #expect(Set(Rama.visibles([a, b]).map(\.nota)) == [a.id, b.id])
        b.madre = nil
        #expect(Rama.visibles([a, b]).map(\.nombre) == ["B", "A"])
    }

    @Test func elVinculoReconoceLoSuyo() {
        let c = r.l("Casa"), dia = r.ahora
        var e = Elemento(id: "base|123", tipo: .evento, titulo: "Tutorías", coleccion: c, inicio: dia); e.repetido = true
        var otro = e; otro.id = "base|456"; otro.inicio = dia.addingTimeInterval(7 * 86400)
        let uno = Vinculo(e, externo: "S"), serie = Vinculo(e, externo: "S", serie: true)
        #expect(uno.es(e) && !uno.es(otro) && serie.es(e) && serie.es(otro) && uno.local == "base")
        var r2 = r.r("rec", "Casa"); r2.externo = "X"
        var v = Vinculo(r2)
        r2.id = "nuevo"
        #expect(v.es(r2) && !v.es(e))
        r2.titulo = "Otro"
        #expect(v.alDia(r2) && v.local == "nuevo" && v.titulo == "Otro" && !v.alDia(r2))
    }
}

@Suite struct Bases {
    let p = Base.inicios[0].base
    private func f(_ t: String, _ e: Int? = nil, _ a: [Int] = [], _ dia: Int? = nil, creada: Double = 0) -> Nota {
        var d: [UUID: Dato] = [:]
        if let e { d[p.propiedades[0].id] = Dato(opciones: [p.propiedades[0].opciones[e].id]) }
        if !a.isEmpty { d[p.propiedades[1].id] = Dato(opciones: a.map { p.propiedades[1].opciones[$0].id }) }
        if let dia { d[p.propiedades[2].id] = Dato(dia: dia) }
        return Nota(titulo: t, creada: Date(timeIntervalSince1970: creada), datos: d)
    }
    private func n(_ x: [Nota]) -> [String] { x.map(\.titulo) }

    @Test func seOrdenan() {
        let a = f("b10", 1, [], 9, creada: 1), b = f("b2", 0, [], 30, creada: 2), c = f("a", 2, [], nil, creada: 3), d = f("", nil, [], 4, creada: 4)
        var x = p
        #expect(n(x.ver([d, c, b, a])) == ["b10", "b2", "a", ""])
        x.ordenar(.nombre)
        #expect(n(x.ver([d, c, b, a])) == ["a", "b2", "b10", ""])
        x.ordenar(.nombre)
        #expect(x.alReves && n(x.ver([a, b, c, d])) == ["b10", "b2", "a", ""])
        x.ordenar(.propiedad(p.propiedades[2].id))
        #expect(!x.alReves && n(x.ver([a, b, c, d])) == ["", "b10", "b2", "a"])
        x.alReves = true
        #expect(n(x.ver([a, b, c, d])) == ["b2", "b10", "", "a"])
        x.ordenar(.propiedad(p.propiedades[0].id))
        #expect(n(x.ver([a, b, c, d])) == ["b2", "b10", "a", ""])
        x.ordenar(.mano); x.colocar(c.id, antesDe: b.id, detrasDe: nil, todas: [a, b, c, d])
        #expect(n(x.ver([a, b, c, d])) == ["b10", "a", "b2", ""])
        x.colocar(a.id, antesDe: nil, detrasDe: b.id, todas: [a, b, c, d])
        let e = f("nueva", creada: 9)
        #expect(n(x.ver([e, a, b, c, d])) == ["a", "b2", "b10", "", "nueva"])
    }

    @Test func seFiltran() {
        let a = f("a", 1, [0, 3], creada: 1), b = f("b", 0, [2], creada: 2), c = f("c", 1, creada: 3)
        var x = p
        let am = x.propiedades[1], es = x.propiedades[0]
        x.alternar(am.opciones[3].id, en: am.id); x.alternar(am.opciones[2].id, en: am.id)
        #expect(n(x.ver([a, b, c])) == ["a", "b"])
        x.alternar(es.opciones[1].id, en: es.id)
        #expect(n(x.ver([a, b, c])) == ["a"] && x.activos.count == 2)
        #expect(x.datosNuevos()[am.id]?.opciones == [am.opciones[3].id] && x.cumple(Nota(datos: x.datosNuevos())))
        x.alternar(es.opciones[1].id, en: es.id)
        #expect(x.filtros[es.id] == nil)
        // Un filtro de una opción que ya no existe no esconde nada.
        x.cambiar(am.id) { $0.opciones.removeAll() }
        #expect(x.filtros.isEmpty && x.ver([a, b, c]).count == 3)
        let k = x.anadir(.casilla)
        x.alternar(Base.no, en: k.id)
        var h = c; h.datos[k.id] = Dato(hecha: true)
        #expect(n(x.ver([a, h])) == ["a"])
        x.alternar(Base.no, en: k.id); x.alternar(Base.si, en: k.id)
        #expect(n(x.ver([a, h])) == ["c"] && x.datosNuevos()[k.id]?.hecha == true)
    }

    @Test func tablero() {
        let a = f("a", 1, [0, 3]), b = f("b", 0, [2]), c = f("c")
        var x = p
        #expect(x.grupos([a, b]).map(\.fichas.count) == [1, 1, 0] && x.grupos([a, b, c]).last?.opcion == nil)
        x.grupo = x.propiedades[1].id
        #expect(x.grupos([a, b]).map(\.fichas.count) == [1, 0, 1, 1, 0])
        let am = x.propiedades[1], o = am.opciones.map(\.id)
        #expect(x.pasar(a.datos[am.id], am, de: o[0], a: o[4]).opciones == [o[4], o[3]] && x.pasar(a.datos[am.id], am, de: o[0], a: o[3]).opciones == [o[3]] && x.pasar(a.datos[am.id], am, de: o[0], a: nil).opciones.isEmpty)
        let es = x.propiedades[0]
        #expect(x.pasar(nil, es, de: nil, a: es.opciones[2].id).opciones == [es.opciones[2].id] && es.avance(es.opciones[0]) == 0 && es.avance(es.opciones[1]) == 1 && es.avance(es.opciones[2]) == 2)
        x.alternar(o[3], en: am.id)
        #expect(x.grupos([a, b]).map(\.fichas.count) == [1])
        #expect(x.datosNuevos(opcion: o[1])[am.id]?.opciones == [o[1]] && x.datosNuevos(opcion: Base.no)[am.id] == nil && x.datosNuevos(dia: 77)[x.propiedades[2].id]?.dia == 77)
    }

    @Test func propiedades() {
        var x = Base()
        let a = x.anadir(.texto), b = x.anadir(.texto), e = x.anadir(.etiquetas)
        #expect(b.nombre == "Texto 2" && x.columnas?.id == e.id && x.calendario == nil)
        let u = x.opcion("Álgebra ", en: e.id), v = x.opcion("algebra", en: e.id), w = x.opcion("Otra", en: e.id)
        #expect(u?.nombre == "Álgebra" && u == v && w?.color == 1 && x.opcion(" ", en: e.id) == nil)
        x.ordenar(.propiedad(a.id)); x.grupo = e.id; x.alternar(w!.id, en: e.id)
        x.quitar(a.id); x.quitar(e.id)
        #expect(x.orden == .mano && x.grupo == nil && x.filtros.isEmpty && x.propiedades.count == 1)
        // Al cambiar de tipo no se pierde lo escrito.
        let d = Dato(texto: "2.027")
        #expect(Propiedad("x", .numero).vacia(d) == false && d.valor == 2027 && Dato(numero: 2027).escrito == "2027" && Dato(numero: 12345.5).escrito == "12.345,5")
        #expect(Dato.leer("12,50 €") == 12.5 && Dato.leer("1.234,5") == 1234.5 && Dato.leer("12.5") == 12.5 && Dato.leer("-3") == -3 && Dato.leer("nada") == nil && Dato.leer("1e5") == nil && Dato.leer("") == nil)
        #expect(Dato.enlace("www.ugr.es/x")?.absoluteString == "https://www.ugr.es/x" && Dato.corto("https://www.ugr.es/x") == "ugr.es" && Dato.enlace("10.1000/xyz123")?.absoluteString == "https://doi.org/10.1000/xyz123" && Dato.corto("doi:10.1000/xyz123") == "10.1000/xyz123")
        #expect(Dato.enlace("hola") == nil && Dato.enlace("file:///etc") == nil && Dato.enlace("dos palabras.es") == nil && Dato.corto("hola") == "hola")
    }

    @Test func vaYVuelve() throws {
        var x = p
        x.ordenar(.propiedad(x.propiedades[2].id)); x.alReves = true; x.grupo = x.propiedades[1].id; x.dia = x.propiedades[2].id; x.vista = .calendario
        x.alternar(x.propiedades[1].opciones[0].id, en: x.propiedades[1].id); x.puestos = [UUID(), UUID()]; x.propiedades[1].oculta = true
        let b = Nota(titulo: "Base", base: x)
        var g = f("ficha", 1, [0, 2], 9500)
        g.datos[UUID()] = Dato(texto: "t", numero: 2.5, hecha: true, adjunto: Adjunto(archivo: "x.pdf", bytes: 9))
        g.datos[UUID()] = Dato()
        #expect(g.datos.count == 4 && g.adjuntos.map(\.archivo) == ["x.pdf"] && g.contiene("x.pdf"))
        for n in [b, g, Nota(titulo: "sin nada")] {
            let cuerpo = try JSONSerialization.data(withJSONObject: ["documents": [["name": "a/b/\(n.id.uuidString)", "fields": n.campos]]])
            let l = try Nota.leer(cuerpo).lista
            #expect(l == [n])
            #expect(try JSONDecoder().decode(Nota.self, from: JSONEncoder().encode(n)) == n)
        }
        #expect(Nota(base: Base()).vacia && !Nota(base: x).vacia)
        // Una página guardada antes de que hubiera bases.
        var viejo = try JSONSerialization.jsonObject(with: JSONEncoder().encode(Nota(titulo: "Vieja"))) as! [String: Any]
        viejo["base"] = nil; viejo["valores"] = nil
        #expect(try JSONDecoder().decode(Nota.self, from: JSONSerialization.data(withJSONObject: viejo)).titulo == "Vieja")
        #expect(Base.inicios.map(\.nombre) == ["Proyectos", "Bibliografía", "Congresos", "Lecturas", "Compras"] && Base.inicios.allSatisfy(\.base.empezada))
    }
}
