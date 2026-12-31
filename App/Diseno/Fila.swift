import Nucleo
import SwiftUI

extension View {
    /// Al abrirse, las filas llegan una detrás de otra; al recogerse, se apagan juntas.
    func entra(_ turno: Int, _ dentro: Bool) -> some View {
        opacity(dentro ? 1 : 0).offset(y: dentro ? 0 : 8)
            .animation(dentro ? .suave.delay(0.07 + Double(turno) * 0.024) : .easeOut(duration: 0.1), value: dentro)
    }
    func apagado(_ si: Bool) -> some View { foregroundStyle(si ? .secondary : .primary) }
}

extension AnyTransition {
    static var fila: AnyTransition { .offset(y: -8).combined(with: .opacity) }
}

/// Una línea de la ficha: icono, nombre y, a la derecha, su valor. Puede abrirse hacia abajo o desplegar un menú.
struct Fila<Valor: View, Debajo: View, Opciones: View>: View {
    let icono: String
    let titulo: String
    var abierta = false
    var pulsar: (() -> Void)?
    var menu: Opciones?
    let valor: Valor
    var debajo: Debajo?
    /// En lugar del icono y el nombre de la fila, el color y el nombre del calendario, con todo el ancho para ellos.
    var coleccion: Coleccion?
    /// Lo mismo con un nombre y lo que lo explica debajo.
    var doble: (nombre: String, detalle: String?)?
    @State private var encima = false
    @Environment(\.isEnabled) private var puede

    init(icono: String, titulo: String, abierta: Bool = false, pulsar: (() -> Void)? = nil, menu: Opciones? = nil, valor: Valor, debajo: Debajo? = nil) {
        self.icono = icono; self.titulo = titulo; self.abierta = abierta; self.pulsar = pulsar
        self.menu = menu; self.valor = valor; self.debajo = debajo
    }

    var body: some View {
        VStack(spacing: 0) {
            if let menu, puede {
                Menu { menu } label: { linea }.menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
            } else if let pulsar {
                linea.onTapGesture(perform: pulsar).accessibilityAddTraits(.isButton).accessibilityAction(.default, pulsar)
            } else {
                linea
            }
            if abierta, let debajo {
                debajo.padding(.horizontal, 10).padding(.bottom, 10).transition(.opacity)
            }
        }
        .background(encima && puede && (pulsar != nil || menu != nil) || abierta ? Color.filaFichaViva : Color.filaFicha, in: .rect(cornerRadius: 14))
        .clipShape(.rect(cornerRadius: 14))
        .onHover { encima = $0 }
        .animation(.easeOut(duration: 0.15), value: encima)
    }

    func con(_ c: Coleccion) -> Self { var f = self; f.coleccion = c; return f }
    func con(_ d: (String, String?)?) -> Self { var f = self; f.doble = d.map { (nombre: $0.0, detalle: $0.1) }; return f }

    private var linea: some View {
        HStack(spacing: 11) {
            if let c = coleccion {
                Circle().fill(Color(c.tinte)).frame(width: 11, height: 11).frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(c.nombreVisible).fontWeight(.semibold).lineLimit(1)
                    // Dos calendarios se pueden llamar igual: la cuenta los distingue.
                    if !c.cuenta.isEmpty { Text(c.cuenta).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle) }
                }
                .accessibilityElement(children: .ignore).accessibilityLabel("\(titulo): \(c.nombreVisible), \(c.cuenta)")
            } else if let d = doble {
                Image(systemName: icono).font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18)
                VStack(alignment: .leading, spacing: 1) {
                    Text(d.nombre).fontWeight(.semibold).lineLimit(2)
                    if let s = d.detalle { Text(s).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(2) }
                }
                .padding(.vertical, 9).fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore).accessibilityLabel([titulo + ": " + d.nombre, d.detalle].compactMap { $0 }.joined(separator: ", "))
            } else {
                Image(systemName: icono).font(.system(size: 14)).foregroundStyle(.secondary).frame(width: 18)
                Text(titulo).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            }
            Spacer(minLength: 8)
            valor.fontWeight(.semibold)
        }
        .font(.system(size: 13.5))
        .padding(.horizontal, 13).frame(minHeight: coleccion == nil ? 42 : 52).fixedSize(horizontal: false, vertical: true).contentShape(.rect)
    }
}

extension Fila where Debajo == EmptyView, Opciones == EmptyView {
    init(_ icono: String, _ titulo: String, @ViewBuilder valor: () -> Valor) { self.init(icono: icono, titulo: titulo, valor: valor()) }
}
extension Fila where Debajo == EmptyView {
    init(_ icono: String, _ titulo: String, @ViewBuilder menu: () -> Opciones, @ViewBuilder valor: () -> Valor) {
        self.init(icono: icono, titulo: titulo, menu: menu(), valor: valor())
    }
}
extension Fila where Opciones == EmptyView {
    init(_ icono: String, _ titulo: String, abierta: Bool, pulsar: (() -> Void)?, @ViewBuilder valor: () -> Valor, @ViewBuilder debajo: () -> Debajo) {
        self.init(icono: icono, titulo: titulo, abierta: abierta, pulsar: pulsar, valor: valor(), debajo: debajo())
    }
}

struct BotonAccion: ButtonStyle {
    let principal: Bool
    var rojo = false
    @Environment(\.isEnabled) private var puede
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 13.5, weight: .semibold))
            .foregroundStyle(principal ? AnyShapeStyle(Color.ahoraTexto) : rojo ? AnyShapeStyle(Color.red) : AnyShapeStyle(.foreground))
            .padding(.horizontal, principal ? 20 : 12).frame(height: 38)
            .background { if principal { Capsule().fill(Color.ahora) } }
            .contentShape(.capsule)
            .opacity(puede ? 1 : 0.35)
            .scaleEffect(c.isPressed ? 0.965 : 1).animation(.vivo, value: c.isPressed)
    }
}
extension ButtonStyle where Self == BotonAccion {
    static var accion: BotonAccion { .init(principal: false) }
    static var peligro: BotonAccion { .init(principal: false, rojo: true) }
    static var principal: BotonAccion { .init(principal: true) }
}

/// Cada cuánto se repite y hasta cuándo. Sirve para eventos y para recordatorios.
struct FilasRepeticion: View {
    @Binding var repeticion: Repeticion
    let desde: Date?
    /// La regla que venía de fuera no es de las nuestras: se puede dejar como está.
    let propia: Bool
    @Binding var abierta: Bool

    var body: some View {
        Fila("repeat", "Repetir", menu: {
            Picker("Repetir", selection: $repeticion.ritmo) {
                ForEach(Repeticion.Ritmo.elegibles, id: \.self) { Text($0.nombre).tag($0) }
                if propia { Text(Repeticion.Ritmo.propia.nombre).tag(Repeticion.Ritmo.propia) }
            }
            .pickerStyle(.inline).labelsHidden()
        }) { Text(repeticion.ritmo.nombre).apagado(repeticion.ritmo == .nunca) }
        if repeticion.ritmo != .nunca && repeticion.ritmo != .propia {
            Fila("flag.checkered", "Hasta", abierta: abierta, pulsar: {
                if repeticion.hasta == nil { repeticion.hasta = Calendar.current.date(byAdding: .month, value: 3, to: desde ?? .now) }
                withAnimation(.suave) { abierta.toggle() }
            }) {
                HStack(spacing: 6) {
                    Text(repeticion.hasta.map { $0.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()) } ?? "Sin final").apagado(repeticion.hasta == nil)
                    if repeticion.hasta != nil { BotonQuitar("Quitar el final") { withAnimation(.suave) { repeticion.hasta = nil; abierta = false } } }
                }
            } debajo: {
                EligeFecha(fecha: Binding(get: { repeticion.hasta ?? .now }, set: { repeticion.hasta = $0 }), calendario: .current, conHora: false, desde: desde)
            }
            .transition(.fila)
        }
    }
}

struct BotonQuitar: View {
    let nombre: String
    let accion: () -> Void
    init(_ nombre: String, accion: @escaping () -> Void) { self.nombre = nombre; self.accion = accion }

    var body: some View {
        Button(nombre, systemImage: "xmark.circle.fill", action: accion).labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.tertiary)
    }
}
