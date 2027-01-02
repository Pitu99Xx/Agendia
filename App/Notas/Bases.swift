import AppKit
import Nucleo
import SwiftUI

// Las bases de datos: lo que se puede hacer con ellas y con los datos de sus fichas.

/// Un panel de una base, al lado de lo que se ha pulsado.
struct PanelBase: Equatable {
    enum Que: Equatable { case propiedad(UUID), nueva, valor(ficha: UUID, propiedad: UUID), filtro }
    var que: Que
    var base: UUID
    /// Lo que se ha pulsado, en la ventana.
    var marco: CGRect
}

/// Dónde está una ficha en su base, y dónde empieza su título.
struct Hueco: Equatable { var marco: CGRect; var dx: Double; var dy: Double; var letra: Double }

extension Nota {
    var icono: String { base == nil ? "doc.text" : "rectangle.split.3x1" }
}
extension Base.Vista {
    var icono: String { switch self { case .tablero: "rectangle.split.3x1"; case .tabla: "tablecells"; case .lista: "list.bullet"; case .calendario: "calendar" } }
}
extension Propiedad.Tipo {
    var icono: String {
        switch self { case .texto: "text.alignleft"; case .numero: "number"; case .seleccion: "chevron.down.circle"; case .etiquetas: "tag"; case .fecha: "calendar"; case .casilla: "checkmark.square"; case .enlace: "link"; case .archivo: "paperclip" }
    }
}

extension Cuaderno {
    /// La página abierta o, si no se ve en la barra lateral, la más cercana de las que la contienen.
    var enBarra: UUID? {
        var x = pagina, vistas = Set<UUID>()
        while let n = x, vistas.insert(n.id).inserted {
            if ramas.contains(where: { $0.nota == n.id }) { return n.id }
            x = nota(n.madre)
        }
        return nil
    }

    // MARK: Paneles

    /// Pulsar otra vez en el mismo sitio lo cierra: al bajar el ratón ya se ha cerrado, y al soltarlo no se vuelve a abrir.
    func abrirPanel(_ que: PanelBase.Que, de base: UUID, _ marco: CGRect) {
        if let c = panelCerrado, c.que == que, c.cuando.timeIntervalSinceNow > -0.35 { panelCerrado = nil; return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        withAnimation(.vivo) { panelBase = PanelBase(que: que, base: base, marco: marco) }
    }
    func cerrarPanelBase() {
        guard let p = panelBase else { return }
        panelCerrado = (p.que, .now)
        // Lo que se esté escribiendo en él se guarda antes de que desaparezca.
        if NSApp.keyWindow?.firstResponder is NSText { NSApp.keyWindow?.makeFirstResponder(nil) }
        withAnimation(.easeOut(duration: 0.14)) { panelBase = nil }
    }

    // MARK: Empezar

    /// De una página sin estrenar.
    func hacerBase() {
        cambiar(.suave) { $0.base = Base(); $0.bloques = []; $0.plegada = true }
        pedir(.titulo)
    }
    /// Sin `inicio`, en blanco.
    func empezar(_ inicio: Base.Inicio?) {
        // El título pasa a otro sitio: el de antes se suelta ahora, que luego ya no estará para decirlo.
        NSApp.keyWindow?.makeFirstResponder(nil)
        salir(.titulo)
        cambiar(.suave) { n in
            n.base = inicio?.base ?? Base(empezada: true)
            if n.titulo.isEmpty, let inicio { n.titulo = inicio.nombre }
        }
        if inicio == nil { pedir(.titulo) }
    }

    // MARK: Propiedades

    func anadir(_ t: Propiedad.Tipo, a base: UUID) {
        var p: Propiedad?
        cambiar(base: base) { p = $0.anadir(t) }
        // Lo siguiente es ponerle nombre.
        if let p { withAnimation(.vivo) { panelBase?.que = .propiedad(p.id) } }
    }

    func eliminar(propiedad p: Propiedad, de base: UUID) {
        let suyas = p.tipo == .archivo ? fichas(de: base).filter { $0.datos[p.id]?.adjunto != nil } : []
        let ids = Set(suyas.map(\.id)), sin = suyas.map { var n = $0; n.datos[p.id] = nil; return n }
        cerrarPanelBase()
        preguntar(suyas.compactMap { $0.datos[p.id]?.adjunto }, quedan: (lista + plantillas).filter { !ids.contains($0.id) } + sin, varios: suyas.count > 1, solo: "Solo la propiedad") { [self] a in
            guard let antes = nota(base)?.base else { return }
            cambiar(base: base, .suave) { $0.quitar(p.id) }
            for n in suyas { cambiar(ficha: n.id) { $0.datos[p.id] = nil } }
            avisar(Aviso(texto: "«\(p.nombre)» eliminada", deshacer: { [self] in
                cambiar(base: base, .suave) { b in
                    guard b.propiedad(p.id) == nil else { return }
                    b.propiedades.insert(p, at: min(antes.propiedades.firstIndex(of: p) ?? b.propiedades.count, b.propiedades.count))
                }
                for n in suyas { cambiar(ficha: n.id) { $0.datos[p.id] = n.datos[p.id] } }
            }))
            tirar(a)
        }
    }

    // MARK: Datos

    func poner(_ ficha: UUID, _ p: UUID, _ f: (inout Dato) -> Void) {
        cambiar(ficha: ficha) { n in var d = n.datos[p] ?? Dato(); f(&d); n.datos[p] = d }
    }

    func elegirArchivo(_ ficha: UUID, _ p: UUID) {
        conCarpeta { [self] in
            let panel = NSOpenPanel()
            panel.canChooseDirectories = false; panel.prompt = "Añadir"
            guard panel.runModal() == .OK, let u = panel.url else { return }
            Task {
                let lento = Task { try await Task.sleep(for: .seconds(1)); avisar(Aviso(texto: "Copiando…")) }
                let a = try? await carpeta.guardar(u)
                lento.cancel()
                guard let a else { return avisar(Aviso(texto: "Un archivo no se ha podido copiar")) }
                poner(ficha, p) { $0.adjunto = a }
            }
        }
    }
    func quitarArchivo(_ ficha: UUID, _ p: UUID) {
        guard let n = nota(ficha), let a = n.datos[p]?.adjunto else { return }
        var sin = n
        sin.datos[p]?.adjunto = nil
        preguntar([a], quedan: (lista + plantillas).filter { $0.id != ficha } + [sin], solo: "Solo de la ficha") { [self] x in
            poner(ficha, p) { $0.adjunto = nil }
            guard !x.isEmpty else { return }
            avisar(Aviso(texto: "«\(a.archivo)» está en la Papelera", deshacer: { [self] in poner(ficha, p) { $0.adjunto = a } }))
            tirar(x)
        }
    }
    func abrirArchivo(_ a: Adjunto) { abrirArchivo(Bloque(.archivo, adjunto: a)) }

    /// «Hoy», «29 ene» o, si es de otro año, «29 ene 2028».
    static func fecha(_ dia: Int, larga: Bool = false) -> String {
        let alm = Almanaque(), hoy = alm.numero(.now), d = alm.fecha(dia)
        switch dia - hoy { case 0: return "Hoy"; case 1: return "Mañana"; case -1: return "Ayer"; default: break }
        let mismo = Calendar.current.isDate(d, equalTo: .now, toGranularity: .year)
        if larga { return mismo ? d.formatted(.dateTime.day().month(.wide)) : d.formatted(.dateTime.day().month(.wide).year()) }
        return mismo ? d.formatted(.dateTime.day().month(.abbreviated)) : d.formatted(.dateTime.day().month(.abbreviated).year())
    }
}
