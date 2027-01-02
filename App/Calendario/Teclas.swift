import AppKit
import Nucleo
import SwiftUI

/// Las teclas sueltas y el desplazamiento lateral. Se escuchan en la ventana, y no con atajos,
/// para que funcionen aunque el foco siga en la barra lateral.
struct Teclas: ViewModifier {
    let modelo: Modelo
    @State private var escuchas: [Any] = []

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard escuchas.isEmpty else { return }
                escuchas = [
                    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [modelo] ev in ev.window is NSPanel ? ev : MainActor.assumeIsolated { Self.tecla(ev, modelo) } ? nil : ev },
                    NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [modelo] ev in ev.window is NSPanel ? ev : MainActor.assumeIsolated { Self.rueda(ev, modelo) } ? nil : ev },
                ].compactMap { $0 }
            }
            .onDisappear { escuchas.forEach(NSEvent.removeMonitor); escuchas = [] }
    }

    private static func rueda(_ ev: NSEvent, _ modelo: Modelo) -> Bool {
        let agenda = modelo.agenda
        guard modelo.comando == nil else { return false }
        if modelo.seccion == .hoy, modelo.detalle != nil { return false }
        if modelo.seccion == .hoy, ev.window?.attachedSheet == nil { return modelo.deslizDias.atender(ev) { modelo.pasarDia($0) } }
        guard modelo.seccion == .calendario, agenda.ficha == nil, agenda.pregunta == nil, ev.window?.attachedSheet == nil else { return false }
        return agenda.desliz.atender(ev)
    }

    private static func tecla(_ ev: NSEvent, _ modelo: Modelo) -> Bool {
        let agenda = modelo.agenda, enCalendario = modelo.seccion == .calendario
        if modelo.seccion == .notas, modelo.comando == nil, ev.window?.isKeyWindow == true, ev.window?.attachedSheet == nil, let si = teclaDeNotas(ev, modelo) { return si }
        guard ev.modifierFlags.isDisjoint(with: [.command, .option, .control]), ev.window?.isKeyWindow == true, ev.window?.attachedSheet == nil, agenda.pregunta == nil else { return false }
        // Con el panel de crear o de buscar, solo son nuestras Esc y, al buscar, las flechas.
        if let c = modelo.comando {
            if c == .buscar, ev.keyCode == 125 || ev.keyCode == 126 { modelo.mover(ev.keyCode == 125 ? 1 : -1); return true }
            guard ev.keyCode == 53 else { return false }
            modelo.cerrarComando()
            return true
        }
        // Con los detalles abiertos en Hoy, las teclas son suyas; Esc los cierra.
        if modelo.seccion == .hoy, modelo.detalle != nil {
            guard ev.keyCode == 53 else { return false }
            modelo.cerrarDetalle()
            return true
        }
        // Una «n» suelta crea, si no se está escribiendo.
        if ev.charactersIgnoringModifiers == "n", !ev.isARepeat, agenda.edicion == nil, !(ev.window?.firstResponder is NSText), modelo.seccion != .pruebas { modelo.crearLoSuyo(); return true }
        // En Hoy, la «p» abre y cierra la planificación.
        if modelo.seccion == .hoy, !(ev.window?.firstResponder is NSText) {
            if ev.charactersIgnoringModifiers == "p" { if !ev.isARepeat { modelo.planificador.alternar() }; return true }
            if ev.keyCode == 53, modelo.planificador.activo { modelo.planificador.cerrar(); return true }
        } else if modelo.seccion == .hoy, ev.keyCode == 53, modelo.planificador.escribiendo != nil { ev.window?.makeFirstResponder(nil); return true }
        // Escribiendo o con la ficha abierta, las teclas son del texto; Esc la cierra.
        if enCalendario, ev.keyCode == 53, agenda.edicion != nil || ev.window?.firstResponder is NSText { agenda.escapar(); return true }
        if modelo.seccion == .recordatorios { return teclaDeLista(ev, modelo) }
        guard agenda.edicion == nil, !(ev.window?.firstResponder is NSText) else { return false }
        switch ev.keyCode {
        case 123, 124:
            let n = ev.keyCode == 123 ? -1 : 1
            if enCalendario { agenda.avanzar(n) } else if modelo.seccion == .hoy { modelo.pasarDia(n) } else { return false }
            return true
        case 53 where enCalendario && agenda.seleccion == nil: agenda.escapar(); return true
        default: break
        }
        guard enCalendario, agenda.seleccion != nil else { return false }
        switch ev.keyCode {
        case 51, 117:
            // Mantenerla pulsada no debe borrar nada más.
            if !ev.isARepeat { agenda.eliminarSeleccion() }
        case 36, 76: agenda.abrirSeleccion()
        case 53: agenda.soltar()
        default: return false
        }
        return true
    }
}

private extension Teclas {
    /// Con bloques elegidos, y los atajos para moverlos. Sin respuesta, la tecla sigue su camino.
    static func teclaDeNotas(_ ev: NSEvent, _ modelo: Modelo) -> Bool? {
        let k = modelo.cuaderno, m = ev.modifierFlags.intersection([.command, .option, .control, .shift])
        guard k.pagina != nil else { return nil }
        // Mientras se pregunta por la carpeta, solo Esc es nuestra.
        if k.preguntaCarpeta { if ev.keyCode == 53 { k.escapar(); return true }; return false }
        if ev.keyCode == 53, m.isEmpty { k.escapar(); return true }
        if m == [.command, .shift], ev.keyCode == 125 || ev.keyCode == 126 {
            let ids: Set<UUID> = if let id = k.activo?.dueno { [id] } else { k.elegidos }
            guard !ids.isEmpty else { return nil }
            k.mover(ids, ev.keyCode == 125 ? 1 : -1)
            return true
        }
        guard !(ev.window?.firstResponder is NSText) else { return nil }
        // Que una letra suelta no cree nada mientras se está en una página.
        guard !k.elegidos.isEmpty else { return m.isEmpty && ev.charactersIgnoringModifiers == "n" && k.pagina?.base?.empezada != true ? false : nil }
        if m == .command {
            switch ev.charactersIgnoringModifiers {
            case "c": k.copiar()
            case "x": k.copiar(); k.eliminarElegidos(cortando: true)
            case "a": k.elegirTodo()
            case "v": k.pegarDetras()
            default: return nil
            }
            return true
        }
        guard m.isEmpty || m == .shift else { return nil }
        switch ev.keyCode {
        case 125: k.moverEleccion(1, alargando: m == .shift)
        case 126: k.moverEleccion(-1, alargando: m == .shift)
        case 51, 117: if !ev.isARepeat { k.eliminarElegidos() }
        case 36, 76: k.escribirElegido()
        case 49: if !ev.isARepeat { k.verRapido() }
        default: return nil
        }
        return true
    }

    static func teclaDeLista(_ ev: NSEvent, _ modelo: Modelo) -> Bool {
        let r = modelo.recordatorios
        if ev.keyCode == 53 { r.escapar(); return true }
        guard !(ev.window?.firstResponder is NSText) else { return false }
        switch ev.keyCode {
        case 125: r.mover(1)
        case 126: r.mover(-1)
        case 49: if !ev.isARepeat, let e = r.edicion { modelo.completar(e) }
        case 36, 76: r.escribirTitulo()
        case 51, 117: if !ev.isARepeat { r.eliminarSeleccion() }
        default: return false
        }
        return true
    }
}

/// Los atajos con ⌘. Viven fuera de las secciones, que siguen vivas aunque no se vean.
struct Atajos: View {
    let modelo: Modelo

    var body: some View {
        let agenda = modelo.agenda, k = modelo.cuaderno, enNotas = modelo.seccion == .notas, planifica = modelo.seccion == .hoy && modelo.planificador.activo
        // En Hoy también se cambian eventos: se deshace lo último que se ha anunciado.
        let enCalendario = modelo.seccion == .calendario, deEvento = enCalendario || modelo.seccion == .hoy && agenda.aviso?.deshacer != nil
        Group {
            Button("Hoy") { enCalendario ? agenda.ir(a: Almanaque.hoy) : modelo.ir(aDia: .now) }.keyboardShortcut("t")
            Button("Deshacer") { enNotas ? (k.pagina == nil ? modelo.pulsarAviso() : k.deshacer()) : planifica ? modelo.planificador.deshacer() : deEvento ? agenda.deshacer() : modelo.recordatorios.deshacer() }.keyboardShortcut("z")
                .disabled(enNotas ? k.pagina == nil && modelo.aviso?.deshacer == nil : planifica ? !modelo.planificador.puedeDeshacer : deEvento ? !agenda.puedeDeshacer || agenda.edicion != nil : !modelo.recordatorios.puedeDeshacer)
            Button("Rehacer") { k.rehacer() }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(!enNotas || k.pagina == nil)
            Button("Buscar en la página") { if k.pagina?.base != nil { modelo.abrir(.buscar) } else { k.buscar(k.busca ?? "") } }.keyboardShortcut("f").disabled(!enNotas || k.pagina == nil)
            Button("Crear") { modelo.crearLoSuyo() }.keyboardShortcut("n")
            Button("Buscar") { modelo.abrir(.buscar) }.keyboardShortcut("k")
            Button("Anterior") { enCalendario ? agenda.avanzar(-1) : modelo.pasarDia(-7) }.keyboardShortcut(.leftArrow).disabled(enNotas)
            Button("Siguiente") { enCalendario ? agenda.avanzar(1) : modelo.pasarDia(7) }.keyboardShortcut(.rightArrow).disabled(enNotas)
            ForEach(Array(Agenda.Modo.allCases.enumerated()), id: \.offset) { i, m in
                Button(m.rawValue) { modelo.ir(a: .calendario); agenda.ver(m) }.keyboardShortcut(KeyEquivalent(Character("\(i + 1)")))
            }
        }
        .frame(width: 0, height: 0).opacity(0).accessibilityHidden(true)
    }
}

