import Nucleo
import SwiftUI

/// Qué trozo del calendario se mira. Todo lo que se pinta sale de aquí: cambiar de vista solo mueve la cámara.
struct Camara: Equatable {
    var modo: Agenda.Modo
    var elegido: Int
    /// Primer día de la vista de semana. Puede ser cualquiera, no solo el lunes.
    var primero: Int

    /// Detrás del año está el mes elegido.
    var lienzo: Agenda.Modo { modo == .ano ? .mes : modo }
    var mes: Mes { Almanaque.actual.mes(de: elegido) }
    var visibles: ClosedRange<Int> {
        switch lienzo {
        case .dia: elegido...elegido
        case .semana: primero...(primero + 6)
        default: mes.cuadro
        }
    }
    /// Lo que se carga: con días de sobra a los lados, para que al desplazar ya estén pintados.
    var rango: ClosedRange<Int> {
        let v = visibles
        return switch lienzo {
        case .dia: (elegido - 4)...(elegido + 4)
        case .semana: (v.lowerBound - 10)...(v.upperBound + 10)
        default: v
        }
    }
}

extension Almanaque {
    static let actual = Almanaque()
    static var hoy: Int { actual.numero(.now) }
}

extension ClosedRange where Bound == Int {
    func unido(_ o: Self) -> Self { Swift.min(lowerBound, o.lowerBound)...Swift.max(upperBound, o.upperBound) }
}

/// Dónde va cada cosa en cada vista.
struct Medidas: Equatable {
    static let margen = 56.0, hora = 52.0, colchon = 10.0, linea = 19.0, numero = 33.0

    var tamano: CGSize
    var camara: Camara
    /// Lo que estaba desplazado el día por horas: en el mes, las semanas se pintan a partir de ahí.
    var altura: Double
    let mes: Mes
    let visibles: ClosedRange<Int>

    init(tamano: CGSize, camara: Camara, altura: Double) {
        self.tamano = tamano; self.camara = camara; self.altura = altura
        mes = camara.mes; visibles = camara.visibles
    }

    var enMes: Bool { camara.lienzo == .mes }
    var margen: Double { enMes ? 0 : Self.margen }
    var cabecera: Double { enMes ? 26 : 38 }
    var columna: Double { max(1, enMes ? tamano.width / 7 : camara.lienzo == .dia ? tamano.width - Self.margen : (tamano.width - Self.margen) / 7) }
    var fila: Double { max(1, (tamano.height - cabecera - 1) / Double(mes.filas)) }
    /// Cuántas líneas de eventos caben en un día del mes.
    var lineas: Int { max(1, Int((fila - Self.numero) / Self.linea)) }

    func visible(_ dia: Int) -> Bool { visibles.contains(dia) }
    private func semana(_ dia: Int) -> Int { Int((Double(dia - mes.inicio) / 7).rounded(.down)) }

    func x(_ dia: Int) -> Double {
        enMes ? Double(dia - mes.inicio - semana(dia) * 7) * columna
            : margen + Double(dia - (camara.lienzo == .dia ? camara.elegido : camara.primero)) * columna
    }
    /// Comienzo de la semana del mes, contado desde lo que se ve.
    func ySemana(_ dia: Int) -> Double { Double(semana(dia)) * fila }
    /// Lo mismo, dentro del día por horas.
    func yCasilla(_ dia: Int) -> Double { altura - Self.colchon + ySemana(dia) }
    func y(_ minuto: Int) -> Double { Double(minuto) / 60 * Self.hora }
    func minuto(_ y: Double) -> Double { y / Self.hora * 60 }

    func dia(_ p: CGPoint) -> Int {
        let c = min(max(Int(((p.x - margen) / columna).rounded(.down)), 0), camara.lienzo == .dia ? 0 : 6)
        guard enMes else { return visibles.lowerBound + c }
        return mes.inicio + min(max(Int(((p.y - altura + Self.colchon) / fila).rounded(.down)), 0), mes.filas - 1) * 7 + c
    }

    func marco(_ p: Pieza, linea: Int) -> CGRect {
        if enMes { return marco(dias: p.dia...p.dia, linea: linea) }
        let ancho = (columna - 7) / Double(p.columnas)
        return CGRect(x: x(p.dia) + Double(p.columna) * ancho, y: y(p.desde) + 1,
                      width: max(8, ancho - (p.columnas > 1 ? 2 : 0)), height: max(18, y(p.hasta - p.desde) - 2))
    }
    func marco(dias d: ClosedRange<Int>, linea: Int) -> CGRect {
        CGRect(x: x(d.lowerBound) + 4, y: yCasilla(d.lowerBound) + Self.numero + Double(linea) * Self.linea,
               width: max(8, Double(d.count) * columna - 8), height: Self.linea - 1)
    }
}

/// Recorta por arriba y por la izquierda, para que nada pase por encima de las horas al desplazarse.
struct Recorte: Shape {
    var izquierda: Double
    var arriba = 0.0
    var animatableData: AnimatablePair<Double, Double> {
        get { .init(izquierda, arriba) }
        set { izquierda = newValue.first; arriba = newValue.second }
    }
    func path(in r: CGRect) -> Path {
        Path(CGRect(x: r.minX + izquierda, y: r.minY + arriba, width: max(0, r.width - izquierda), height: max(0, r.height - arriba)))
    }
}
