import Nucleo
import SwiftUI

/// Una sola barra para toda la app: cambia de sitio y de forma según la sección. En Hoy va bajo la columna de la izquierda;
/// en Recordatorios, centrada bajo la lista; en Calendario se recoge en un «+».
struct BarraComando: View {
    let modelo: Modelo
    @Environment(\.accessibilityReduceMotion) private var quieto
    static let alto = 50.0, pie = 18.0

    /// Dónde está, dentro de la zona de contenido.
    static func marco(_ modelo: Modelo, _ zona: CGSize) -> CGRect {
        let y = zona.height - pie - alto
        switch modelo.seccion {
        case .hoy: return CGRect(x: 28, y: y, width: 336, height: alto)
        case .recordatorios:
            let r = modelo.recordatorios, libre = zona.width - (r.edicion == nil && r.borrador == nil ? 0 : 308), w = min(430, libre - 56)
            return CGRect(x: (libre - w) / 2, y: y, width: w, height: alto)
        default: return CGRect(x: zona.width - 24 - 52, y: y, width: 52, height: alto)
        }
    }

    var body: some View {
        GeometryReader { g in
            let m = Self.marco(modelo, g.size), sola = modelo.seccion != .hoy && modelo.seccion != .recordatorios
            let oculta = modelo.comando != nil || modelo.seccion == .calendario && modelo.agenda.ficha != nil || modelo.seccion == .hoy && modelo.detalle != nil || modelo.seccion == .notas && modelo.cuaderno.pagina != nil && modelo.cuaderno.pagina?.base?.empezada != true
            ZStack(alignment: .topTrailing) {
                Button { modelo.abrir(.buscar) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium))
                        Text("Busca o escribe algo nuevo").font(.system(size: 15))
                    }
                    .foregroundStyle(.secondary).fixedSize()
                    .padding(.leading, 18).frame(width: m.width, height: Self.alto, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain).help("⌘K")
                .opacity(sola ? 0 : 1).animation(.easeOut(duration: 0.2).delay(sola ? 0 : 0.12), value: sola)
                .disabled(sola).accessibilityHidden(sola)
                Button { modelo.crearLoSuyo() } label: {
                    Image(systemName: "plus").font(.system(size: 18, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: sola ? 52 : 38, height: sola ? Self.alto : 38).background(.tint, in: .capsule).contentShape(.capsule)
                }
                .buttonStyle(Hundido()).help("⌘N").accessibilityLabel(modelo.seccion != .notas ? "Crear" : modelo.cuaderno.pagina == nil ? "Página nueva" : "Ficha nueva")
                .padding(.trailing, sola ? 0 : 6).padding(.top, sola ? 0 : 6)
                .animation(quieto ? nil : .suave, value: sola)
            }
            .frame(width: m.width, height: Self.alto)
            .clipShape(.capsule)
            .glassEffect(.regular, in: .capsule)
            .shadow(color: .black.opacity(0.12), radius: 14, y: 8)
            .offset(x: m.minX, y: m.minY)
            .animation(quieto ? nil : .amplio, value: m)
            .opacity(oculta ? 0 : 1).animation(.easeOut(duration: oculta ? 0.09 : 0.16).delay(oculta ? 0 : 0.17), value: oculta)
            .allowsHitTesting(!oculta).accessibilityHidden(oculta)
        }
    }
}

/// El panel nace de la barra, y al cerrarse vuelve a ella o vuela hasta lo que se ha creado.
struct ComandoCapa: View {
    let modelo: Modelo
    /// Lo que se ve: al cerrar sigue siendo el último mientras se recoge.
    @State private var visto: Comando?
    @State private var desde = CGRect.zero
    @State private var abierta = false
    @State private var alto = 0.0
    @State private var turno = 0
    /// Se va volando hasta una fila.
    @State private var vuela = false
    @Environment(\.accessibilityReduceMotion) private var quieto
    private static let arriba = 104.0

    var body: some View {
        GeometryReader { g in
            // La barra y las filas dan su sitio en la ventana; aquí se pinta desde la esquina de esta capa.
            let o = g.frame(in: .global).origin
            ZStack(alignment: .topLeading) {
                if let c = visto {
                    Color.velo.opacity(abierta ? 1 : 0).contentShape(.rect).onTapGesture { modelo.cerrarComando() }.accessibilityHidden(true)
                        .animation(.easeOut(duration: 0.32), value: abierta)
                    let tope = g.size.height - Self.arriba - 24, h = min(alto, tope)
                    let fin = CGRect(x: (g.size.width - c.ancho) / 2, y: Self.arriba, width: c.ancho, height: max(h, 1)), r = abierta ? fin : desde.offsetBy(dx: -o.x, dy: -o.y)
                    let radio = abierta ? 28.0 : vuela ? 14 : 25
                    ScrollView {
                        contenido(c).frame(width: c.ancho)
                            .onGeometryChange(for: Double.self) { $0.size.height } action: { nuevo in
                                if alto == 0 { alto = nuevo; abrir() } else if modelo.comando != nil { withAnimation(abierta ? .suave : nil) { alto = nuevo } }
                            }
                    }
                    .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
                    .frame(width: c.ancho, height: max(h, 1), alignment: .top)
                    .opacity(abierta ? 1 : 0).animation(.easeOut(duration: abierta ? 0.12 : 0.11), value: abierta)
                    .frame(width: r.width, height: r.height, alignment: .top)
                    .background(Color.tarjeta.opacity(0.62))
                    .clipShape(.rect(cornerRadius: radio))
                    .glassEffect(.regular, in: .rect(cornerRadius: radio))
                    .shadow(color: .black.opacity(abierta ? 0.26 : 0), radius: 34, y: 22)
                    .offset(x: r.minX, y: r.minY)
                    .animation(.easeOut(duration: abierta ? 0.12 : 0.15).delay(abierta ? 0 : vuela ? 0.2 : 0.16)) { $0.opacity(abierta ? 1 : 0) }
                    .accessibilityAddTraits(.isModal)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .ignoresSafeArea()
        .onChange(of: modelo.comando) { _, nuevo in
            if let nuevo { empezar(nuevo) } else { cerrar() }
        }
    }

    @ViewBuilder private func contenido(_ c: Comando) -> some View {
        ZStack(alignment: .top) {
            switch c {
            case .crear(let t): CrearVista(modelo: modelo, texto: t).transition(.opacity)
            case .buscar: BuscarVista(modelo: modelo).transition(.opacity)
            }
        }
    }

    private var barra: CGRect { BarraComando.marco(modelo, modelo.zona.size).offsetBy(dx: modelo.zona.minX, dy: modelo.zona.minY) }

    private func empezar(_ c: Comando) {
        // De buscar a crear, el mismo panel cambia de medida y de contenido.
        if abierta { return withAnimation(quieto ? nil : .suave) { visto = c } }
        turno += 1
        desde = barra; vuela = false; alto = 0; visto = c
    }

    private func abrir() {
        trasPintar {
            guard modelo.comando != nil else { return }
            withAnimation(quieto ? nil : .amplio) { abierta = true }
        }
    }

    private func cerrar() {
        guard visto != nil else { return }
        let este = turno, destino = modelo.nacimiento.id == nil ? nil : modelo.nacimiento.marco
        NSApp.keyWindow?.makeFirstResponder(nil)
        vuela = destino != nil
        withAnimation(quieto ? nil : .suave) {
            abierta = false
            desde = destino ?? barra
        } completion: {
            guard turno == este, modelo.comando == nil else { return }
            visto = nil; alto = 0
        }
        if destino != nil {
            Task { try? await Task.sleep(for: .milliseconds(quieto ? 0 : 230)); modelo.nacimiento.brillar() }
        }
    }
}
