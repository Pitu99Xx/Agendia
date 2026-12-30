import AppKit
import Nucleo
import SwiftUI

/// Los calendarios, por cuenta. Pulsar uno lo muestra o lo oculta; el clic derecho cambia su color.
struct CalendariosLista: View {
    let agenda: Agenda

    private static let paleta: [(String, Tinte)] = [
        ("Azul", Tinte(rojo: 0.24, verde: 0.48, azul: 0.98)), ("Turquesa", Tinte(rojo: 0.12, verde: 0.62, azul: 0.54)),
        ("Verde", Tinte(rojo: 0.30, verde: 0.66, azul: 0.32)), ("Amarillo", Tinte(rojo: 0.90, verde: 0.68, azul: 0.14)),
        ("Naranja", Tinte(rojo: 0.93, verde: 0.49, azul: 0.19)), ("Rojo", Tinte(rojo: 0.86, verde: 0.27, azul: 0.25)),
        ("Rosa", Tinte(rojo: 0.84, verde: 0.34, azul: 0.48)), ("Violeta", Tinte(rojo: 0.54, verde: 0.36, azul: 0.94)),
        ("Gris", Tinte(rojo: 0.50, verde: 0.54, azul: 0.60)),
    ]

    var body: some View {
        ForEach(Dictionary(grouping: agenda.calendarios, by: \.cuenta).sorted { $0.key < $1.key }, id: \.key) { cuenta, lista in
            Section(cuenta.isEmpty ? "Calendarios" : cuenta) {
                ForEach(lista) { c in
                    let oculto = agenda.ocultos.contains(c.id)
                    Button { withAnimation(.vivo) { agenda.alternar(c) } } label: {
                        Label { Text(c.nombre).foregroundStyle(oculto ? .secondary : .primary) } icon: {
                            Circle().fill(Color(c.tinte)).frame(width: 9, height: 9).scaleEffect(oculto ? 0.5 : 1).opacity(oculto ? 0.4 : 1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .selectionDisabled()
                    .accessibilityValue(oculto ? "Oculto" : "Visible")
                    .contextMenu {
                        Button("Mostrar solo este") { withAnimation(.vivo) { agenda.mostrarSolo(c) } }
                        Button("Mostrar todos") { withAnimation(.vivo) { agenda.mostrarTodos() } }
                        Divider()
                        Menu("Color") {
                            ForEach(Self.paleta, id: \.0) { nombre, tinte in
                                Button { agenda.colorear(c, tinte) } label: { Label { Text(nombre) } icon: { Image(nsImage: muestra(tinte)) } }
                            }
                        }
                    }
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
