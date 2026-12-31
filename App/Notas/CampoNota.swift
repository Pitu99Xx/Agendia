import AppKit
import Nucleo
import SwiftUI

/// Cómo se escribe cada clase de bloque.
struct Letra: Equatable {
    var tamano = 16.0
    var peso = NSFont.Weight.regular
    /// Alto de cada línea.
    var linea = 25.0
    var apretada = 0.0
    var codigo = false
    var suave = false
    var tachada = false
    var lado = NSTextAlignment.natural

    var fuente: NSFont { codigo ? .monospacedSystemFont(ofSize: tamano, weight: peso) : .systemFont(ofSize: tamano, weight: peso) }
    /// Se pide en cada fotograma mientras algo crece: solo se calcula la primera vez.
    var aire: Double {
        let c = "\(tamano)|\(peso.rawValue)|\(codigo)"
        let alto = Self.altos[c] ?? NSLayoutManager().defaultLineHeight(for: fuente)
        Self.altos[c] = alto
        return max(0, linea - alto)
    }
    private nonisolated(unsafe) static var altos: [String: Double] = [:]
    var estilo: [NSAttributedString.Key: Any] {
        let f = fuente, p = NSMutableParagraphStyle()
        p.lineSpacing = aire; p.alignment = lado
        var a: [NSAttributedString.Key: Any] = [.font: f, .paragraphStyle: p, .kern: apretada, .foregroundColor: suave || tachada ? NSColor.secondaryLabelColor : .labelColor]
        if tachada { a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue; a[.strikethroughColor] = NSColor.secondaryLabelColor }
        return a
    }
}

/// Un trozo de página en el que se escribe. Crece con el texto, y lo que pasa de un bloque a otro (Intro, borrar, las flechas) lo decide el cuaderno.
struct CampoNota: NSViewRepresentable {
    let cuaderno: Cuaderno
    let nota: UUID
    let campo: Cuaderno.Campo
    let texto: String
    var letra = Letra()
    var pista = ""
    /// Se ve aunque no se esté escribiendo ahí.
    var pistaFija = false
    var hallados: [NSRange] = []
    var actual: NSRange?
    /// Cambia cuando hay que poner el cursor en algún sitio.
    let vez: Int

    func makeCoordinator() -> Jefe { Jefe(self) }

    func makeNSView(context: Context) -> TextoNota {
        let almacen = NSTextStorage(), orden = NSLayoutManager(), caja = NSTextContainer(size: NSSize(width: 640, height: CGFloat.greatestFiniteMagnitude))
        almacen.addLayoutManager(orden); orden.addTextContainer(caja)
        caja.lineFragmentPadding = 0; caja.widthTracksTextView = false
        let v = TextoNota(frame: .zero, textContainer: caja)
        v.textContainerInset = .zero; v.drawsBackground = false; v.isRichText = false; v.importsGraphics = false; v.allowsUndo = false
        v.isVerticallyResizable = false; v.isHorizontallyResizable = false
        v.isAutomaticDashSubstitutionEnabled = false; v.isAutomaticQuoteSubstitutionEnabled = false
        v.isAutomaticLinkDetectionEnabled = false; v.usesFindBar = false
        v.linkTextAttributes = [.foregroundColor: NSColor.controlAccentColor, .cursor: NSCursor.pointingHand]
        v.insertionPointColor = .controlAccentColor
        v.delegate = context.coordinator; v.jefe = context.coordinator
        context.coordinator.vista = v
        return v
    }

    func updateNSView(_ v: TextoNota, context: Context) {
        let j = context.coordinator, antes = j.campo
        j.campo = self
        v.pista = pista; v.pistaFija = pistaFija
        v.setAccessibilityLabel(campo == .titulo ? "Título" : { if case .celda = campo { "Celda" } else { "Texto" } }())
        // Con un acento a medio poner no se toca nada.
        if !v.hasMarkedText() {
            if v.string != texto {
                j.poniendo = true
                let r = v.selectedRange(), n = (texto as NSString).length
                v.string = texto
                v.setSelectedRange(NSRange(location: min(r.location, n), length: min(r.length, max(0, n - r.location))))
                j.poniendo = false
                j.vestir()
            } else if j.sinVestir || antes.letra != letra || antes.hallados != hallados || antes.actual != actual { j.vestir() }
        }
        v.needsDisplay = true
        if vez > cuaderno.atendido, cuaderno.foco?.campo == campo { trasPintar { j.enfocar() } }
    }

    func sizeThatFits(_ p: ProposedViewSize, nsView v: TextoNota, context: Context) -> CGSize? {
        let w = p.width.map { $0.isFinite ? $0 : 640 } ?? 640
        return CGSize(width: w, height: v.alto(w, letra))
    }

    // MARK: Lo que se teclea

    @MainActor final class Jefe: NSObject, NSTextViewDelegate {
        var campo: CampoNota
        weak var vista: TextoNota?
        var poniendo = false
        var sinVestir = true
        private var insertado = ""

        init(_ c: CampoNota) { campo = c }
        private var cuaderno: Cuaderno { campo.cuaderno }
        private var viva: Bool { cuaderno.pagina?.id == campo.nota }

        /// El estilo, los enlaces y lo que se ha encontrado.
        func vestir() {
            guard let v = vista, let t = v.textStorage, !v.hasMarkedText() else { return }
            sinVestir = false
            let base = campo.letra.estilo, todo = NSRange(location: 0, length: t.length)
            t.beginEditing()
            t.setAttributes(base, range: todo)
            if !campo.letra.codigo, campo.campo != .titulo { for x in Notas.trozos(t.string) { t.addAttribute(.link, value: x.enlace, range: x.sitio) } }
            for r in campo.hallados where NSMaxRange(r) <= t.length {
                t.addAttribute(.backgroundColor, value: NSColor.systemYellow.withAlphaComponent(r == campo.actual ? 0.75 : 0.32), range: r)
            }
            t.endEditing()
            v.typingAttributes = base
        }

        func textView(_ v: NSTextView, shouldChangeTextIn r: NSRange, replacementString s: String?) -> Bool {
            insertado = s ?? ""
            return true
        }

        func textDidChange(_ n: Notification) {
            guard let v = vista, !v.hasMarkedText(), viva else { return }
            let t = v.string
            vestir()
            cuaderno.escribir(t, en: campo.campo)
            v.invalidateIntrinsicContentSize()
            if case .bloque(let id) = campo.campo, cuaderno.pagina?.bloques.first(where: { $0.id == id })?.texto == t { mirarBarra(escrita: insertado == "/") }
        }

        func textViewDidChangeSelection(_ n: Notification) {
            guard !poniendo, viva, cuaderno.insercion != nil else { return }
            mirarBarra(escrita: false)
        }

        private func mirarBarra(escrita: Bool) {
            guard let v = vista, escrita || cuaderno.insercion != nil else { return }
            let c = v.selectedRange().location, r = v.cursor(max(0, c - 1)), enVentana = v.convert(r, to: nil)
            cuaderno.seguirBarra(campo.campo, v.string, cursor: c, escrita: escrita, sitio: CGPoint(x: r.minX, y: r.minY), debajo: enVentana.minY)
        }

        func textView(_ v: NSTextView, clickedOnLink l: Any, at i: Int) -> Bool {
            guard let u = l as? URL else { return false }
            return NSWorkspace.shared.open(u)
        }

        func entra() { if viva { cuaderno.entrar(campo.campo) } }
        func sale() {
            let c = campo.campo, k = cuaderno
            let w = vista?.window
            trasPintar {
                // Al cambiar de clase, el mismo bloque se escribe en otro campo.
                if (w?.firstResponder as? TextoNota)?.jefe?.campo.campo != c { k.salir(c) }
                // Pulsar en otra parte recoge el menú.
                if k.insercion?.paso == .menu, case .bloque(let id) = c, k.insercion?.bloque == id, k.activo != c { k.cerrarBarra() }
            }
        }

        /// Pone el cursor donde se ha pedido, y escribe lo que se haya tecleado mientras tanto.
        func enfocar() {
            guard viva, let v = vista, let w = v.window, let f = cuaderno.foco, f.vez > cuaderno.atendido, f.campo == campo.campo else { return }
            cuaderno.atendido = f.vez
            w.makeFirstResponder(v)
            let n = (v.string as NSString).length
            let r: NSRange = switch f.punto {
            case .principio: NSRange(location: 0, length: 0)
            case .final: NSRange(location: n, length: 0)
            case .en(let i): NSRange(location: min(i, n), length: 0)
            case .trozo(let r): NSMaxRange(r) <= n ? r : NSRange(location: 0, length: 0)
            case .linea(let x, let arriba):
                NSRange(location: v.characterIndexForInsertion(at: NSPoint(x: v.convert(NSPoint(x: x, y: 0), from: nil).x, y: arriba ? 6 : max(0, v.bounds.height - campo.letra.linea * 0.6))), length: 0)
            }
            v.setSelectedRange(r)
            v.scrollRangeToVisible(r)
            let cola = cuaderno.cola
            cuaderno.cola = []
            cola.forEach { v.interpretKeyEvents([$0]) }
        }

        func textView(_ v: NSTextView, doCommandBy s: Selector) -> Bool {
            guard viva, let t = vista else { return false }
            let c = campo.campo, k = cuaderno, r = v.selectedRange(), n = (v.string as NSString).length
            if k.insercion?.paso == .menu {
                switch s {
                case #selector(NSResponder.moveDown): k.moverBarra(1); return true
                case #selector(NSResponder.moveUp): k.moverBarra(-1); return true
                case #selector(NSResponder.insertNewline), #selector(NSResponder.insertTab): k.elegirOpcion(); return true
                default: break
                }
            }
            if case .celda(let id, let q) = c, let si = enCelda(s, id, q, t, r, n) { return si }
            switch s {
            case #selector(NSResponder.insertNewline):
                // Con mayúsculas, un salto dentro del mismo bloque.
                if c != .titulo, NSApp.currentEvent?.modifierFlags.contains(.shift) == true { return false }
                return k.intro(c, r)
            case #selector(NSResponder.insertLineBreak), #selector(NSResponder.insertNewlineIgnoringFieldEditor): return c == .titulo
            case #selector(NSResponder.deleteBackward), #selector(NSResponder.deleteWordBackward), #selector(NSResponder.deleteToBeginningOfLine):
                return r.location == 0 && r.length == 0 ? k.retroceso(c) : false
            case #selector(NSResponder.deleteForward), #selector(NSResponder.deleteWordForward): return r.location == n && r.length == 0 ? k.suprimir(c) : false
            case #selector(NSResponder.insertTab):
                if c == .titulo { return k.saltar(c, 1, x: nil) }
                return k.sangrar(c, 1)
            case #selector(NSResponder.insertBacktab): return k.sangrar(c, -1)
            case #selector(NSResponder.moveUp): return t.enPrimera(r.location) && k.saltar(c, -1, x: t.xEnVentana(r.location))
            case #selector(NSResponder.moveDown): return t.enUltima(NSMaxRange(r)) && k.saltar(c, 1, x: t.xEnVentana(NSMaxRange(r)))
            case #selector(NSResponder.moveLeft): return r.location == 0 && r.length == 0 && k.saltar(c, -1, x: nil)
            case #selector(NSResponder.moveRight): return r.location == n && r.length == 0 && k.saltar(c, 1, x: nil)
            case #selector(NSResponder.moveUpAndModifySelection) where r.location == 0 && c != .titulo: k.alargar(desde: c, -1); return true
            case #selector(NSResponder.moveDownAndModifySelection) where NSMaxRange(r) == n && c != .titulo: k.alargar(desde: c, 1); return true
            case #selector(NSResponder.moveToBeginningOfDocument): k.pedir(.titulo, .principio); return true
            case #selector(NSResponder.moveToEndOfDocument):
                if let u = k.pagina?.bloques.last(where: \.clase.escribe) { k.pedir(.bloque(u.id)) }
                return true
            default: return false
            }
        }

        /// En una tabla se va de celda en celda.
        private func enCelda(_ s: Selector, _ id: UUID, _ q: Tabla.Sitio, _ t: TextoNota, _ r: NSRange, _ n: Int) -> Bool? {
            let k = cuaderno
            switch s {
            case #selector(NSResponder.insertNewline):
                if NSApp.currentEvent?.modifierFlags.contains(.shift) == true { return false }
                k.introCelda(id, q)
                return true
            case #selector(NSResponder.insertTab): return k.pasarCelda(id, q, 1, creando: true)
            case #selector(NSResponder.insertBacktab): return k.pasarCelda(id, q, -1)
            case #selector(NSResponder.moveUp): return t.enPrimera(r.location) && k.subirCelda(id, q, -1, x: t.xEnVentana(r.location))
            case #selector(NSResponder.moveDown): return t.enUltima(NSMaxRange(r)) && k.subirCelda(id, q, 1, x: t.xEnVentana(NSMaxRange(r)))
            case #selector(NSResponder.moveLeft): return r.location == 0 && r.length == 0 && k.pasarCelda(id, q, -1)
            case #selector(NSResponder.moveRight): return r.location == n && r.length == 0 && k.pasarCelda(id, q, 1)
            case #selector(NSResponder.deleteBackward), #selector(NSResponder.deleteWordBackward), #selector(NSResponder.deleteToBeginningOfLine):
                // En una tabla sin nada escrito, borrar la elige entera; otra vez, la quita.
                guard r.location == 0, r.length == 0 else { return false }
                if k.tabla(id)?.vacia == true { k.elegir([id]) }
                return true
            case #selector(NSResponder.deleteForward), #selector(NSResponder.deleteWordForward): return r.location == n && r.length == 0
            default: return nil
            }
        }
    }
}

final class TextoNota: NSTextView {
    weak var jefe: CampoNota.Jefe?
    var pista = ""
    var pistaFija = false

    // El que crea el texto con su propia caja es otro: así no se pierde por el camino.
    override init(frame: NSRect, textContainer: NSTextContainer?) { super.init(frame: frame, textContainer: textContainer) }
    required init?(coder: NSCoder) { fatalError() }

    func alto(_ ancho: Double, _ letra: Letra) -> Double {
        guard let l = layoutManager, let c = textContainer else { return letra.linea }
        if c.size.width != ancho { c.size = NSSize(width: ancho, height: CGFloat.greatestFiniteMagnitude) }
        l.ensureLayout(for: c)
        // La última línea no trae el espacio que va debajo de las demás.
        return max(letra.linea, max(l.usedRect(for: c).maxY, l.extraLineFragmentRect.maxY) + letra.aire).rounded(.up)
    }

    /// Dónde queda el cursor delante de esa letra.
    func cursor(_ i: Int) -> NSRect {
        guard let w = window else { return .zero }
        return convert(w.convertFromScreen(firstRect(forCharacterRange: NSRange(location: i, length: 0), actualRange: nil)), from: nil)
    }
    func xEnVentana(_ i: Int) -> Double { convert(cursor(i), to: nil).minX }
    func enPrimera(_ i: Int) -> Bool { string.isEmpty || cursor(i).midY < cursor(0).maxY }
    func enUltima(_ i: Int) -> Bool { string.isEmpty || cursor(i).maxY > cursor((string as NSString).length).midY }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { trasPintar { [weak self] in self?.jefe?.enfocar() } }
    }
    override func becomeFirstResponder() -> Bool {
        let si = super.becomeFirstResponder()
        if si { cursorVisible(true); jefe?.entra(); needsDisplay = true }
        return si
    }
    /// Solo hay un cursor en la página, aunque cada línea tenga el suyo.
    private func cursorVisible(_ si: Bool) { for v in subviews { (v as? NSTextInsertionIndicator)?.displayMode = si ? .automatic : .hidden } }
    override func resignFirstResponder() -> Bool {
        if selectedRange().length > 0 { setSelectedRange(NSRange(location: selectedRange().location, length: 0)) }
        let si = super.resignFirstResponder()
        if si { cursorVisible(false); jefe?.sale(); needsDisplay = true }
        return si
    }

    override func keyDown(with ev: NSEvent) {
        // Si el cursor va de camino a otra línea, lo que se teclea es para ella.
        if let j = jefe, j.campo.cuaderno.enCamino(desde: j.campo.campo) { j.campo.cuaderno.cola.append(ev); return }
        super.keyDown(with: ev)
    }

    override func selectAll(_ s: Any?) {
        let n = (string as NSString).length
        guard selectedRange().length == n, let j = jefe, j.campo.campo != .titulo else { return super.selectAll(s) }
        // La segunda vez, toda la página.
        j.campo.cuaderno.elegirTodo()
    }

    // MARK: Pegar y soltar archivos

    override func paste(_ s: Any?) {
        if let j = jefe, j.campo.cuaderno.pegar(.general, en: j.campo.campo, selectedRange()) { return }
        if let t = NSPasteboard.general.string(forType: .string), let j = jefe, j.campo.cuaderno.pegar(t, en: j.campo.campo, selectedRange()) { return }
        pasteAsPlainText(s)
    }

    /// Aunque solo haya una imagen copiada, se puede pegar.
    override func validateUserInterfaceItem(_ i: any NSValidatedUserInterfaceItem) -> Bool {
        i.action == #selector(paste(_:)) && Portapapeles.trae(.general) || super.validateUserInterfaceItem(i)
    }
    override func validateMenuItem(_ i: NSMenuItem) -> Bool { i.action == #selector(paste(_:)) && Portapapeles.trae(.general) || super.validateMenuItem(i) }

    override func updateDragTypeRegistration() {
        super.updateDragTypeRegistration()
        registerForDraggedTypes(registeredDraggedTypes + Portapapeles.admite)
    }
    /// Un archivo no se suelta dentro del texto, sino entre dos bloques: lo decide la página.
    private func pasa(_ i: any NSDraggingInfo) -> Cuaderno? {
        guard let k = jefe?.campo.cuaderno, k.pagina != nil, Portapapeles.trae(i.draggingPasteboard) else { return nil }
        k.apuntar((window?.contentView?.bounds.height ?? 0) - i.draggingLocation.y)
        return k
    }
    override func draggingEntered(_ i: any NSDraggingInfo) -> NSDragOperation { pasa(i) != nil ? .copy : super.draggingEntered(i) }
    override func draggingUpdated(_ i: any NSDraggingInfo) -> NSDragOperation { pasa(i) != nil ? .copy : super.draggingUpdated(i) }
    override func draggingExited(_ i: (any NSDraggingInfo)?) { jefe?.campo.cuaderno.dejarDeApuntar(); super.draggingExited(i) }
    override func prepareForDragOperation(_ i: any NSDraggingInfo) -> Bool { pasa(i) != nil || super.prepareForDragOperation(i) }
    override func performDragOperation(_ i: any NSDraggingInfo) -> Bool { pasa(i)?.soltar(i.draggingPasteboard) ?? super.performDragOperation(i) }

    override func draw(_ r: NSRect) {
        super.draw(r)
        guard string.isEmpty, !pista.isEmpty, pistaFija || window?.firstResponder === self, let l = jefe?.campo.letra else { return }
        var a = l.estilo
        a[.foregroundColor] = NSColor.tertiaryLabelColor
        a[.strikethroughStyle] = nil
        (pista as NSString).draw(at: .zero, withAttributes: a)
    }
}
