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
