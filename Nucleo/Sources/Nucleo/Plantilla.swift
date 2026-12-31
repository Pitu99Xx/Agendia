import Foundation

/// Un punto de partida para una página. Las escritas por uno mismo son páginas marcadas como plantilla.
public struct Plantilla: Identifiable, Hashable, Sendable {
    public var nombre: String
    public var icono: String
    public var detalle: String
    /// Cómo se llama la página que sale de ella.
    public var titulo: Titulo
    public var bloques: [Bloque]
    /// La página en la que está escrita.
    public var nota: UUID?
    public var id: String { nota?.uuidString ?? nombre }
    public enum Titulo: Hashable, Sendable { case solo, conDia, dia }

    public init(_ nombre: String, _ icono: String, _ detalle: String, _ titulo: Titulo, _ bloques: [Bloque]) {
        self.nombre = nombre; self.icono = icono; self.detalle = detalle; self.titulo = titulo; self.bloques = bloques
    }
    public init(_ n: Nota) {
        let partes = n.bloques.filter { [.encabezado, .apartado].contains($0.clase) && !$0.texto.isEmpty }.map(\.texto)
        self.init(n.nombre, "doc.text", partes.isEmpty ? n.extracto.split(separator: "\n").joined(separator: ", ") : partes.joined(separator: ", "), .conDia, n.bloques)
        nota = n.id
    }

    /// «Reunión, jueves 7 de enero».
    public func titulo(_ d: Date, _ cal: Calendar = .current) -> String {
        let l = Locale(identifier: "es_ES")
        var f = Date.FormatStyle(locale: l, calendar: cal, timeZone: cal.timeZone)
        f = f.weekday(.wide)
        let dia = "\(d.formatted(f)) \(cal.component(.day, from: d)) de \(d.formatted(Date.FormatStyle(locale: l, calendar: cal, timeZone: cal.timeZone).month(.wide)))"
        return switch titulo { case .solo: nombre; case .conDia: nombre + ", " + dia; case .dia: dia.prefix(1).uppercased() + dia.dropFirst() }
    }

    /// Los bloques, como si fueran nuevos. Los vínculos son de cada página: no se copian.
    public var copia: [Bloque] { bloques.filter { $0.clase != .vinculo }.map { var b = $0; b.id = UUID(); b.hecha = false; return b } }

    private static func partes(_ p: [(String, Bloque.Clase, String)]) -> [Bloque] { p.flatMap { [Bloque(.encabezado, $0.0), Bloque($0.1, pista: $0.2)] } }
    public static let hechas = [
        Plantilla("Reunión", "person.2", "Asistentes, orden del día y acuerdos", .conDia, partes([("Asistentes", .punto, "Quién viene"), ("Orden del día", .numero, "Un punto por línea"), ("Acuerdos", .punto, "Qué se decide"), ("Tareas", .tarea, "Quién hace qué, y para cuándo")])),
        Plantilla("Sesión clínica", "waveform.path.ecg", "Tema, puntos clave y bibliografía", .conDia, partes([("Tema", .texto, "De qué trata"), ("Puntos clave", .punto, "Lo que hay que recordar"), ("Bibliografía", .punto, "Artículos y enlaces")])),
        Plantilla("Clase", "book.closed", "Objetivos, guion y material", .conDia, partes([("Objetivos", .punto, "Qué deben saber al salir"), ("Guion", .numero, "Los pasos de la clase"), ("Material", .punto, "Diapositivas y lecturas")])),
        Plantilla("Viaje", "airplane", "Fechas, reservas y equipaje", .solo, partes([("Fechas", .texto, "Ida y vuelta"), ("Reservas", .punto, "Billetes y alojamiento"), ("Equipaje", .tarea, "Qué llevar")])),
        Plantilla("Diario", "sun.max", "Cómo ha ido el día", .dia, partes([("Hoy", .texto, "Cómo ha ido el día"), ("Mañana", .texto, "Lo que no quiero olvidar")])),
    ]
}
