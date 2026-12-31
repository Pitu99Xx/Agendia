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
struct FichaCapa<Contenido: View>: View {
    /// La que está abierta. Se pregunta cada vez: puede haberse cerrado mientras se preparaba.
    let ficha: () -> String?
    let origen: CGRect?
    let sitio: CGSize
    var radio = 9.0
    /// Si no cabe a la derecha, puede ir a la izquierda. En Hoy no: taparía la otra columna.
    var izquierda = true
    let cerrarla: () -> Void
    @ViewBuilder let contenido: (Bool) -> Contenido
    @State private var desde: CGRect?
    @State private var abierta = false
    @State private var alto = 0.0
    @State private var lado: Double?
    @State private var turno = 0
    @Environment(\.accessibilityReduceMotion) private var quieto
    private let ancho = 336.0, borde = 12.0

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let desde {
                Color.clear.contentShape(.rect).onTapGesture(perform: cerrarla).accessibilityHidden(true)
                let altura = min(alto, sitio.height - borde * 2), r = abierta ? destino(desde, altura) : desde
                ScrollView {
                    contenido(abierta).frame(width: ancho)
                        .onGeometryChange(for: Double.self) { $0.size.height } action: { nuevo in
                            if alto == 0 { alto = nuevo; abrir() } else { withAnimation(.suave) { alto = nuevo } }
                        }
                }
                .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                .frame(width: ancho, height: max(altura, 1))
                .frame(width: r.width, height: r.height, alignment: .topLeading)
                .background(Color.tarjeta.opacity(0.55))
                .clipShape(.rect(cornerRadius: abierta ? 24 : radio))
                .glassEffect(.regular, in: .rect(cornerRadius: abierta ? 24 : radio))
                .shadow(color: .black.opacity(abierta ? 0.18 : 0), radius: 30, y: 16)
                .offset(x: r.minX, y: r.minY)
                .animation(quieto ? .easeOut(duration: 0.14) : .easeOut(duration: abierta ? 0.11 : 0.24)) { $0.opacity(abierta ? 1 : 0) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: ficha(), initial: true) { _, id in
            if id == nil { cerrar() } else { preparar() }
        }
        .onChange(of: origen) { preparar() }
    }

    /// Al lado del evento si cabe; si no, al otro lado; y en Día, dentro, a la derecha.
    private func destino(_ e: CGRect, _ altura: Double) -> CGRect {
        let y = min(max(e.minY - 24, borde), max(borde, sitio.height - altura - borde))
        return CGRect(x: lado ?? 0, y: y, width: ancho, height: altura)
    }

    private func preparar() {
        guard ficha() != nil, let origen else { return }
        guard !abierta else { return desde = origen }
        turno += 1
        desde = origen
        lado = origen.maxX + 10 + ancho <= sitio.width - borde ? origen.maxX + 10
            : izquierda && origen.minX - 10 - ancho >= borde ? origen.minX - 10 - ancho
            : min(max(origen.maxX - ancho - 16, borde), sitio.width - ancho - borde)
        // La primera vez espera a saber cuánto mide.
        if alto > 0 { abrir() }
    }

    private func abrir() {
        trasPintar {
            guard ficha() != nil else { return }
            withAnimation(quieto ? nil : .amplio) { abierta = true }
        }
    }

    private func cerrar() {
        guard desde != nil else { return }
        let este = turno
        withAnimation(quieto ? nil : .suave) { abierta = false } completion: {
            guard turno == este, ficha() == nil else { return }
            desde = nil; alto = 0
        }
    }
}
