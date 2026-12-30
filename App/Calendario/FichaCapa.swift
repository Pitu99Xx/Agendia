import AppKit
import Nucleo
import SwiftUI

extension NSEvent {
    static var esDobleClic: Bool { (NSApp.currentEvent?.type == .leftMouseUp ? NSApp.currentEvent?.clickCount : nil) == 2 }
}

/// Dónde está el evento cuya ficha se abre.
struct AnclaFicha: PreferenceKey {
    static var defaultValue: Anchor<CGRect>? { nil }
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

extension View {
    func anclaDeFicha(_ agenda: Agenda, id: String) -> some View {
        // Solo la lleva el que tiene la ficha abierta: vigilar la posición de todos en cada fotograma sale caro.
        background { if agenda.ficha == id { Color.clear.anchorPreference(key: AnclaFicha.self, value: .bounds) { $0 } } }
    }

    /// Para VoiceOver, cada evento es un botón aunque los clics los atienda el lienzo.
    func accesible(_ agenda: Agenda, _ e: Elemento, id: String, visible: Bool) -> some View {
        accessibilityHidden(!visible)
            .accessibilityAddTraits(agenda.seleccion?.elemento.id == e.id ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { agenda.abrirFicha(e, en: id) }
            .accessibilityAction(named: "Eliminar") { agenda.eliminar(e) }
    }

    /// Un clic selecciona y dos abren la ficha. Es un solo gesto, así seleccionar
    /// no espera a saber si habrá un segundo clic.
    func tocable(_ agenda: Agenda, _ e: Elemento, id: String) -> some View {
        onTapGesture { NSEvent.esDobleClic ? agenda.abrirFicha(e, en: id) : agenda.seleccionar(e, en: id) }
            .accessibilityAddTraits(agenda.seleccion?.elemento.id == e.id ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { agenda.abrirFicha(e, en: id) }
            .accessibilityAction(named: "Eliminar") { agenda.eliminar(e) }
    }
}

/// La ficha crece desde el propio evento hasta su sitio, al lado, y al cerrarse vuelve a él.
struct FichaCapa: View {
    let agenda: Agenda
    let origen: CGRect?
    let sitio: CGSize
    @State private var desde: CGRect?
    @State private var abierta = false
    @State private var alto = 0.0
    @State private var lado: Double?
    @State private var turno = 0
    @Environment(\.accessibilityReduceMotion) private var quieto
    static let ancho = 336.0, borde = 12.0

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let desde {
                Color.clear.contentShape(.rect).onTapGesture { agenda.cerrarFicha() }.accessibilityHidden(true)
                let altura = min(alto, sitio.height - Self.borde * 2), r = abierta ? destino(desde, altura) : desde
                ScrollView {
                    FichaVista(agenda: agenda, abierta: abierta).frame(width: Self.ancho)
                        .onGeometryChange(for: Double.self) { $0.size.height } action: { nuevo in
                            if alto == 0 { alto = nuevo; abrir() } else { withAnimation(.suave) { alto = nuevo } }
                        }
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                .frame(width: Self.ancho, height: max(altura, 1))
                .frame(width: r.width, height: r.height, alignment: .topLeading)
                .background(Color.tarjeta.opacity(0.55))
                .clipShape(.rect(cornerRadius: abierta ? 24 : 9))
                .glassEffect(.regular, in: .rect(cornerRadius: abierta ? 24 : 9))
                .shadow(color: .black.opacity(abierta ? 0.18 : 0), radius: 30, y: 16)
                .offset(x: r.minX, y: r.minY)
                .animation(quieto ? .easeOut(duration: 0.14) : .easeOut(duration: abierta ? 0.11 : 0.24)) { $0.opacity(abierta ? 1 : 0) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: agenda.ficha, initial: true) { _, id in
            if id == nil { cerrar() } else { preparar() }
        }
        .onChange(of: origen) { preparar() }
    }

    /// Al lado del evento si cabe; si no, al otro lado; y en Día, dentro, a la derecha.
    private func destino(_ e: CGRect, _ altura: Double) -> CGRect {
        let y = min(max(e.minY - 24, Self.borde), max(Self.borde, sitio.height - altura - Self.borde))
        return CGRect(x: lado ?? 0, y: y, width: Self.ancho, height: altura)
    }

    private func preparar() {
        guard agenda.ficha != nil, let origen else { return }
        guard !abierta else { return desde = origen }
        turno += 1
        desde = origen
        lado = origen.maxX + 10 + Self.ancho <= sitio.width - Self.borde ? origen.maxX + 10
            : origen.minX - 10 - Self.ancho >= Self.borde ? origen.minX - 10 - Self.ancho
            : min(max(origen.maxX - Self.ancho - 16, Self.borde), sitio.width - Self.ancho - Self.borde)
        // La primera vez espera a saber cuánto mide.
        if alto > 0 { abrir() }
    }

    private func abrir() {
        trasPintar {
            guard agenda.ficha != nil else { return }
            withAnimation(quieto ? nil : .amplio) { abierta = true }
        }
    }

    private func cerrar() {
        guard desde != nil else { return }
        let este = turno
        withAnimation(quieto ? nil : .suave) { abierta = false } completion: {
            guard turno == este, agenda.ficha == nil else { return }
            desde = nil; alto = 0
        }
    }
}
