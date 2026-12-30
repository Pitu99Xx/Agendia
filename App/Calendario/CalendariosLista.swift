import AppKit
import Nucleo
import SwiftUI

/// Los calendarios, por cuenta. Pulsar uno lo muestra o lo oculta; pulsar la cuenta la pliega.
struct CalendariosLista: View {
    let agenda: Agenda
    @State private var plegadas = Set(UserDefaults.standard.stringArray(forKey: "cuentasPlegadas") ?? [])

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            let cuentas = Cuentas.agrupar(agenda.calendarios)
            ForEach(Array(cuentas.enumerated()), id: \.element.id) { i, c in
                let turno = cuentas[..<i].reduce(0) { $0 + 1 + (plegadas.contains($1.id) ? 0 : $1.colecciones.count) }
                let plegada = plegadas.contains(c.id)
                CuentaFila(agenda: agenda, cuenta: c, plegada: plegada) {
                    withAnimation(.suave) { if plegadas.remove(c.id) == nil { plegadas.insert(c.id) } }
                    UserDefaults.standard.set(Array(plegadas), forKey: "cuentasPlegadas")
                }
                .aparece(turno).padding(.top, i == 0 ? 0 : 6)
                if !plegada {
                    VStack(spacing: 1) {
                        ForEach(Array(c.colecciones.enumerated()), id: \.element.id) { j, x in CalendarioFila(agenda: agenda, calendario: x).aparece(turno + 1 + j) }
                    }
                    .transition(.offset(y: -8).combined(with: .opacity))
                }
            }
        }
    }
}

private struct CuentaFila: View {
    let agenda: Agenda
    let cuenta: Cuentas
    let plegada: Bool
    let plegar: () -> Void
    @State private var encima = false

    var body: some View {
        let ocultos = cuenta.colecciones.count { agenda.ocultos.contains($0.id) }, todos = ocultos == cuenta.colecciones.count
        HStack(spacing: 5) {
            Button(action: plegar) {
                HStack(spacing: 5) {
                    Text(cuenta.nombre.isEmpty ? "Otros" : cuenta.nombre).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.right").font(.system(size: 9, weight: .bold)).foregroundStyle(.tertiary).rotationEffect(.degrees(plegada ? 0 : 90))
                    Spacer(minLength: 0)
                    // Plegada, sus colores siguen a la vista.
                    if plegada, !encima {
                        HStack(spacing: 3) {
                            ForEach(cuenta.colecciones.prefix(6)) { c in Circle().fill(Color(c.tinte)).frame(width: 6, height: 6).opacity(agenda.ocultos.contains(c.id) ? 0.25 : 1) }
                        }
                        .transition(.opacity)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain).help(cuenta.nombre).accessibilityValue(plegada ? "Plegada" : "Desplegada")
            Button(todos ? "Mostrar toda la cuenta" : "Ocultar toda la cuenta", systemImage: todos ? "eye.slash" : "eye") { agenda.alternar(cuenta) }
                .labelStyle(.iconOnly).buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                .opacity(encima || todos ? 1 : 0).frame(width: encima || todos ? 20 : 0)
                .help(todos ? "Mostrar toda la cuenta" : "Ocultar toda la cuenta")
        }
        .padding(.horizontal, 12).frame(height: 28)
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
    }
}

private struct CalendarioFila: View {
    let agenda: Agenda
    let calendario: Coleccion
    @State private var encima = false

    private static let paleta: [(String, Tinte)] = [
        ("Azul", Tinte(rojo: 0.24, verde: 0.48, azul: 0.98)), ("Turquesa", Tinte(rojo: 0.12, verde: 0.62, azul: 0.54)),
        ("Verde", Tinte(rojo: 0.30, verde: 0.66, azul: 0.32)), ("Amarillo", Tinte(rojo: 0.90, verde: 0.68, azul: 0.14)),
        ("Naranja", Tinte(rojo: 0.93, verde: 0.49, azul: 0.19)), ("Rojo", Tinte(rojo: 0.86, verde: 0.27, azul: 0.25)),
        ("Rosa", Tinte(rojo: 0.84, verde: 0.34, azul: 0.48)), ("Violeta", Tinte(rojo: 0.54, verde: 0.36, azul: 0.94)),
        ("Gris", Tinte(rojo: 0.50, verde: 0.54, azul: 0.60)),
    ]

    var body: some View {
        let c = calendario, oculto = agenda.ocultos.contains(c.id)
        Button { agenda.alternar(c) } label: {
            HStack(spacing: 11) {
                Circle().fill(Color(c.tinte)).frame(width: 10, height: 10).scaleEffect(oculto ? 0.5 : 1).opacity(oculto ? 0.4 : 1).frame(width: 17)
                Text(c.nombreVisible).font(.system(size: 13, weight: .medium)).foregroundStyle(oculto ? .secondary : .primary).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(height: 29)
            .background(Color.marca.opacity(encima ? 0.6 : 0), in: .rect(cornerRadius: 10)).contentShape(.rect)
        }
        .buttonStyle(.plain).onHover { encima = $0 }
        .animation(.vivo, value: oculto).animation(.easeOut(duration: 0.15), value: encima)
        .help(c.nombre).accessibilityValue(oculto ? "Oculto" : "Visible")
        .contextMenu {
            Button("Mostrar solo este") { agenda.mostrarSolo(c) }
            Button("Mostrar todos") { agenda.mostrarTodos() }
            Divider()
            Menu("Color") {
                ForEach(Self.paleta, id: \.0) { nombre, tinte in
                    Button { agenda.colorear(c, tinte) } label: { Label { Text(nombre) } icon: { Image(nsImage: muestra(tinte)) } }
                }
            }
        }
    }

    /// Los menús pintan los símbolos en un solo color; una imagen conserva el suyo.
    private func muestra(_ t: Tinte) -> NSImage {
        NSImage(size: NSSize(width: 12, height: 12), flipped: false) { r in
            NSColor(srgbRed: t.rojo, green: t.verde, blue: t.azul, alpha: 1).setFill()
            NSBezierPath(ovalIn: r).fill()
            return true
        }
    }
}
