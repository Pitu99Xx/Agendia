import Nucleo
import SwiftUI

/// Una tabla de la página. Las asas de la fila y de la columna sirven para moverlas y para abrir su menú.
struct TablaVista: View {
    let k: Cuaderno
    let nota: UUID
    let id: UUID
    let t: Tabla
    let vez: Int
    var hallados: [Cuaderno.Hallazgo] = []
    var actual: Cuaderno.Hallazgo?
    @State private var altos: [UUID: Double] = [:]
    @State private var encima: Celda?
    @State private var arrastre: Arrastre?
    /// Mientras se tira del borde entre dos columnas.
    @State private var anchos: [Double]?
    @State private var borde: Int?
    @State private var marco = CGRect.zero
    @State private var cerrado = Date.distantPast
    /// Sitio para las asas, encima, y para la barra que añade filas, debajo.
    static let arriba = 30.0, abajo = 34.0
    private static let ancho = PaginaVista.ancho, minimo = 56.0

    private struct Celda: Equatable { var f: Int; var c: Int }
    private struct Arrastre: Equatable { var eje: Cuaderno.MenuTabla.Eje; var reparto: Reparto; var corrido: Double; var suelto = false }

    var body: some View {
        let w = anchos ?? t.anchos(Self.ancho), h = t.filas.map { altos[$0.id] ?? 41 }, alto = h.reduce(0, +)
        VStack(spacing: 0) {
            ForEach(Array(t.filas.enumerated()), id: \.element.id) { f, x in
                fila(f, x, w, h)
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { altos[x.id] = $0 }
                    .transition(.opacity)
            }
        }
        .frame(width: Self.ancho)
        .clipShape(.rect(cornerRadius: 12))
        .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.11)) }
        .overlay(alignment: .topLeading) { aro(w, h) }
        .overlay(alignment: .topLeading) { bordes(w, alto) }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { marco = $0 }
        .padding(.top, Self.arriba).padding(.bottom, Self.abajo)
        .overlay(alignment: .topLeading) { herramientas(w, h, alto) }
        .padding(.horizontal, 36).contentShape(.rect)
        .onContinuousHover { p in
            guard arrastre == nil, case .active(let q) = p else { if arrastre == nil { ponerEncima(nil) }; return }
            ponerEncima(Celda(f: Self.donde(q.y - Self.arriba, h), c: Self.donde(q.x - 36, w)))
        }
        .padding(.horizontal, -36)
        .accessibilityElement(children: .contain).accessibilityLabel("Tabla de \(t.filas.count) filas y \(t.columnas.count) columnas")
    }

    private static func donde(_ x: Double, _ m: [Double]) -> Int {
        var i = 0, s = 0.0
        while i < m.count - 1, x > s + m[i] { s += m[i]; i += 1 }
        return i
    }
    private func ponerEncima(_ c: Celda?) { if encima != c { withAnimation(encima == nil || c == nil ? .easeOut(duration: 0.16) : .vivo) { encima = c } } }

    // MARK: Celdas

    private func fila(_ f: Int, _ x: Tabla.Fila, _ w: [Double], _ h: [Double]) -> some View {
        let mia = arrastre?.eje == .fila && arrastre?.reparto.desde == f
        return HStack(spacing: 0) {
            ForEach(Array(t.columnas.enumerated()), id: \.element.id) { c, col in
                let suya = arrastre?.eje == .columna && arrastre?.reparto.desde == c
                celda(f, x, c, col).frame(width: w[c]).frame(maxHeight: .infinity, alignment: .topLeading)
                    .background(f == 0 ? Color.primary.opacity(0.04) : .clear)
                    .overlay(alignment: .trailing) { if c < t.columnas.count - 1 || suya { raya.frame(width: 1) } }
                    .overlay(alignment: .bottom) { if f < t.filas.count - 1 || mia { raya.frame(height: 1) } }
                    .background(Color.fondo)
                    .offset(x: corrido(c, .columna, w)).zIndex(suya ? 2 : 0)
                    .transition(.opacity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .offset(y: corrido(f, .fila, h)).zIndex(mia ? 2 : 0)
    }
    private var raya: some View { Rectangle().fill(.primary.opacity(0.11)) }

    private func celda(_ f: Int, _ x: Tabla.Fila, _ c: Int, _ col: Tabla.Columna) -> some View {
        let campo = Cuaderno.Campo.celda(id, .init(x.id, col.id)), lado: NSTextAlignment = switch col.lado { case .izquierda: .left; case .centro: .center; case .derecha: .right }
        let l = f == 0 ? Letra(tamano: 13, peso: .semibold, linea: 22, suave: true, lado: lado) : Letra(tamano: 15, linea: 22, lado: lado)
        return CampoNota(cuaderno: k, nota: nota, campo: campo, texto: x.celdas.indices.contains(c) ? x.celdas[c] : "", letra: l,
                         hallados: hallados.filter { $0.campo == campo }.map(\.sitio), actual: actual?.campo == campo ? actual?.sitio : nil, vez: vez)
            .padding(.horizontal, 14).padding(.vertical, 9.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .contentShape(.rect).onTapGesture { k.pedir(campo) }
    }

    /// Señala la celda en la que se escribe, y se desliza de una a otra.
    @ViewBuilder private func aro(_ w: [Double], _ h: [Double]) -> some View {
        if case .celda(let b, let s) = k.activo, b == id, let f = t.indice(fila: s.fila), let c = t.indice(columna: s.columna), arrastre == nil {
            RoundedRectangle(cornerRadius: 6).strokeBorder(.tint, lineWidth: 2)
                .frame(width: w[c], height: h[f]).offset(x: w[..<c].reduce(0, +), y: h[..<f].reduce(0, +))
                .animation(anchos == nil ? .vivo : nil, value: Celda(f: f, c: c))
                .allowsHitTesting(false).transition(.opacity.animation(.easeOut(duration: 0.12)))
        }
    }

    /// Tirar del borde reparte el ancho entre las dos columnas.
    private func bordes(_ w: [Double], _ alto: Double) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<max(0, w.count - 1), id: \.self) { c in
                Rectangle().fill(.tint).frame(width: 2).opacity(borde == c ? 1 : 0).animation(.easeOut(duration: 0.15), value: borde)
                    .frame(width: 10, height: alto).contentShape(.rect)
                    .pointerStyle(.columnResize)
                    .onHover { si in if anchos == nil { borde = si ? c : nil } }
                    .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global).onChanged { g in
                        let de = t.anchos(Self.ancho), d = min(max(g.translation.width, Self.minimo - de[c]), de[c + 1] - Self.minimo)
                        guard de[c] + de[c + 1] > Self.minimo * 2 else { return }
                        var n = de
                        n[c] += d; n[c + 1] -= d
                        borde = c; anchos = n
                    }.onEnded { _ in
                        if let anchos { k.cambiar(tabla: id, nil) { $0.medir(anchos) } }
                        anchos = nil; borde = nil
                    })
                    .offset(x: w[...c].reduce(0, +) - 5)
            }
        }
        .accessibilityHidden(true)
    }

    // MARK: Asas, menú y barras

    private func herramientas(_ w: [Double], _ h: [Double], _ alto: Double) -> some View {
        let m = k.menuTabla?.bloque == id ? k.menuTabla : nil
        let f = arrastre?.eje == .fila ? arrastre?.reparto.desde : m.map { $0.eje == .fila ? t.indice(fila: $0.id) : nil } ?? encima?.f
        let c = arrastre?.eje == .columna ? arrastre?.reparto.desde : m.map { $0.eje == .columna ? t.indice(columna: $0.id) : nil } ?? encima?.c
        let libre = arrastre == nil && m == nil && encima != nil
        return ZStack(alignment: .topLeading) {
            if let c, w.indices.contains(c), arrastre?.eje != .fila {
                Asa(columna: true, abierta: m != nil).offset(x: w[..<c].reduce(0, +) + w[c] / 2 - 16 + corrido(c, .columna, w), y: 2)
                    .onTapGesture { alternar(.columna, t.columnas[c].id) }
                    .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global).onChanged { tirar(.columna, c, $0.translation.width, w) }.onEnded { _ in soltar(w) })
                    .transition(.opacity)
            }
            if let f, h.indices.contains(f), arrastre?.eje != .columna {
                Asa(columna: false, abierta: m != nil).offset(x: -32, y: Self.arriba + h[..<f].reduce(0, +) + h[f] / 2 - 16 + corrido(f, .fila, h))
                    .onTapGesture { alternar(.fila, t.filas[f].id) }
                    .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global).onChanged { tirar(.fila, f, $0.translation.height, h) }.onEnded { _ in soltar(h) })
                    .transition(.opacity)
            }
            if libre {
                Mas(ayuda: "Añadir una fila") { k.cambiar(tabla: id) { $0.anadirFila() } }.frame(width: Self.ancho, height: 26).offset(y: Self.arriba + alto + 6).transition(.opacity)
                if t.columnas.count < Tabla.columnasMaximas {
                    Mas(ayuda: "Añadir una columna") { k.cambiar(tabla: id) { _ = $0.anadirColumna() } }.frame(width: 26, height: alto).offset(x: Self.ancho + 6, y: Self.arriba).transition(.opacity)
                }
            }
            if let m { menu(m, w, h) }
        }
    }

    @ViewBuilder private func menu(_ m: Cuaderno.MenuTabla, _ w: [Double], _ h: [Double]) -> some View {
        if m.eje == .columna, let c = t.indice(columna: m.id) {
            let x = w[..<c].reduce(0, +) + w[c] / 2 - 16
            MenuTablaVista(k: k, t: t, m: m, fuera: fuera).offset(x: min(x, Self.ancho + 40 - MenuTablaVista.ancho), y: Self.arriba + 4)
                .transition(.scale(scale: 0.88, anchor: .topLeading).combined(with: .opacity))
        } else if let f = t.indice(fila: m.id) {
            // Si debajo no cabe, sube lo que haga falta.
            let y = h[..<f].reduce(0, +), sobra = marco.minY + y + 190 - (NSApp.keyWindow?.contentView?.bounds.height ?? .infinity)
            MenuTablaVista(k: k, t: t, m: m, fuera: fuera).offset(x: 0, y: Self.arriba + y + h[f] / 2 - 16 - max(0, sobra))
                .transition(.scale(scale: 0.88, anchor: .topLeading).combined(with: .opacity))
        }
    }

    private func alternar(_ e: Cuaderno.MenuTabla.Eje, _ x: UUID) {
        // Pulsar el asa con el menú abierto ya lo ha cerrado.
        guard k.menuTabla == nil, cerrado.timeIntervalSinceNow < -0.4 else { return }
        NSApp.keyWindow?.makeFirstResponder(nil)
        withAnimation(.vivo) { k.menuTabla = .init(bloque: id, eje: e, id: x) }
    }
    private func fuera() { cerrado = .now; k.cerrarMenuTabla() }

    // MARK: Mover

    private func corrido(_ i: Int, _ e: Cuaderno.MenuTabla.Eje, _ m: [Double]) -> Double {
        guard let a = arrastre, a.eje == e else { return 0 }
        return a.reparto.desde == i ? a.corrido : a.reparto.aparta(i, m)
    }
    private func tirar(_ e: Cuaderno.MenuTabla.Eje, _ i: Int, _ d: Double, _ m: [Double]) {
        // No se sale de la tabla.
        let d = min(max(d, -m[..<i].reduce(0, +) - 8), m[(i + 1)...].reduce(0, +) + 8), r = Reparto(i, d, m)
        if arrastre == nil { NSApp.keyWindow?.makeFirstResponder(nil); k.menuTabla = nil }
        if arrastre?.reparto != r { if arrastre != nil { Toque.dia() }; withAnimation(.vivo) { arrastre = Arrastre(eje: e, reparto: r, corrido: d) } } else { arrastre?.corrido = d }
    }
    private func soltar(_ m: [Double]) {
        guard let a = arrastre else { return }
        withAnimation(.vivo) { arrastre?.corrido = a.reparto.hueco(m); arrastre?.suelto = true } completion: {
            guard arrastre?.suelto == true else { return }
            var seco = Transaction()
            seco.disablesAnimations = true
            withTransaction(seco) {
                arrastre = nil
                guard a.reparto.desde != a.reparto.hasta else { return }
                k.cambiar(tabla: id, nil) { a.eje == .fila ? $0.mover(fila: a.reparto.desde, a: a.reparto.hasta) : $0.mover(columna: a.reparto.desde, a: a.reparto.hasta) }
            }
        }
    }

    private struct Asa: View {
        let columna: Bool
        let abierta: Bool
        @State private var encima = false
        var body: some View {
            Image(systemName: "circle.grid.2x3.fill").font(.system(size: 11)).rotationEffect(.degrees(columna ? 90 : 0))
                .foregroundStyle(abierta ? AnyShapeStyle(Color.ahoraTexto) : AnyShapeStyle(.secondary))
                .frame(width: columna ? 32 : 24, height: columna ? 24 : 32)
                .background { RoundedRectangle(cornerRadius: 9).fill(Color.fondo); RoundedRectangle(cornerRadius: 9).fill(abierta ? Color.ahora : Color.marca.opacity(encima ? 1 : 0.65)) }
                .contentShape(.rect).onHover { encima = $0 }
                .animation(.easeOut(duration: 0.15), value: encima).animation(.easeOut(duration: 0.15), value: abierta)
                .help("Arrastra para mover. Pulsa para ver más opciones").accessibilityLabel(columna ? "Opciones de la columna" : "Opciones de la fila").accessibilityAddTraits(.isButton)
        }
    }

    private struct Mas: View {
        let ayuda: String
        let accion: () -> Void
        @State private var encima = false
        var body: some View {
            Button(action: accion) {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold)).foregroundStyle(encima ? .primary : .secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color.marca.opacity(encima ? 0.9 : 0.45), in: .rect(cornerRadius: 10)).contentShape(.rect)
            }
            .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima).help(ayuda).accessibilityLabel(ayuda)
        }
    }
}

private struct MenuTablaVista: View {
    let k: Cuaderno
    let t: Tabla
    let m: Cuaderno.MenuTabla
    let fuera: () -> Void
    static let ancho = 236.0

    var body: some View {
        VStack(spacing: 0) {
            if m.eje == .columna, let i = t.indice(columna: m.id) {
                Lados(lado: t.columnas[i].lado) { l in k.cambiar(tabla: m.bloque, .easeOut(duration: 0.15)) { $0.alinear(m.id, l) } }.padding(.bottom, 4)
                let llena = t.columnas.count >= Tabla.columnasMaximas
                Opcion(icono: "arrow.left.to.line", texto: "Insertar a la izquierda") { hacer { _ = $0.anadirColumna(en: i) } }.disabled(llena)
                Opcion(icono: "arrow.right.to.line", texto: "Insertar a la derecha") { hacer { _ = $0.anadirColumna(en: i + 1) } }.disabled(llena)
                Opcion(icono: "plus.square.on.square", texto: "Duplicar") { hacer { $0.duplicar(columna: m.id) } }.disabled(llena)
                Opcion(icono: "trash", texto: "Eliminar la columna", rojo: true) { hacer { $0.quitar(columna: m.id) } }.disabled(t.columnas.count == 1)
            } else if let i = t.indice(fila: m.id) {
                Opcion(icono: "arrow.up.to.line", texto: "Insertar encima") { hacer { $0.anadirFila(en: i) } }
                Opcion(icono: "arrow.down.to.line", texto: "Insertar debajo") { hacer { $0.anadirFila(en: i + 1) } }
                Opcion(icono: "plus.square.on.square", texto: "Duplicar") { hacer { $0.duplicar(fila: m.id) } }
                Opcion(icono: "trash", texto: "Eliminar la fila", rojo: true) { hacer { $0.quitar(fila: m.id) } }.disabled(t.filas.count == 1)
            }
        }
        .padding(8).frame(width: Self.ancho).panelNota(22)
        .alPulsarFuera(fuera)
    }

    private func hacer(_ f: @escaping (inout Tabla) -> Void) { k.cerrarMenuTabla(); k.cambiar(tabla: m.bloque) { f(&$0) } }

    private struct Opcion: View {
        let icono: String
        let texto: String
        var rojo = false
        let accion: () -> Void
        @State private var encima = false
        @Environment(\.isEnabled) private var puede
        var body: some View {
            Button(action: accion) {
                HStack(spacing: 12) {
                    Image(systemName: icono).font(.system(size: 14, weight: .medium)).frame(width: 20)
                    Text(texto).font(.system(size: 14, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(rojo ? AnyShapeStyle(.red) : AnyShapeStyle(.primary)).opacity(puede ? 1 : 0.35)
                .padding(.horizontal, 12).frame(height: 40).background(Color.marca.opacity(encima && puede ? 1 : 0), in: .rect(cornerRadius: 14)).contentShape(.rect)
            }
            .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.12), value: encima)
        }
    }

    /// Los tres lados, con la marca que se desliza.
    private struct Lados: View {
        let lado: Tabla.Lado
        let poner: (Tabla.Lado) -> Void
        var body: some View {
            let w = (MenuTablaVista.ancho - 16 - 6) / 3, i = Double(Tabla.Lado.allCases.firstIndex(of: lado)!)
            HStack(spacing: 0) {
                ForEach(Tabla.Lado.allCases, id: \.self) { l in
                    Button { poner(l) } label: {
                        Image(systemName: l == .izquierda ? "text.alignleft" : l == .centro ? "text.aligncenter" : "text.alignright").font(.system(size: 13.5, weight: .medium)).frame(width: w, height: 32).contentShape(.rect)
                    }
                    .buttonStyle(.plain).accessibilityLabel(l == .izquierda ? "A la izquierda" : l == .centro ? "Al centro" : "A la derecha").accessibilityAddTraits(l == lado ? .isSelected : [])
                }
            }
            .background(alignment: .leading) { RoundedRectangle(cornerRadius: 11).fill(Color.pulgar).shadow(color: .black.opacity(0.12), radius: 3, y: 1).frame(width: w).offset(x: i * w).animation(.vivo, value: i) }
            .padding(3).background(Color.marca, in: .rect(cornerRadius: 14))
        }
    }
}

extension View {
    /// Pulsar en otra parte de la ventana lo recoge, también sobre un texto.
    func alPulsarFuera(_ accion: @escaping () -> Void) -> some View { modifier(Fuera(accion: accion)) }
}

private struct Fuera: ViewModifier {
    let accion: () -> Void
    private final class Caja { var marco = CGRect.zero; var escucha: Any? }
    @State private var caja = Caja()

    func body(content: Content) -> some View {
        content
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.marco = $0 }
            .onAppear {
                caja.escucha = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [caja] ev in
                    let p = ev.locationInWindow, alto = ev.window?.contentView?.bounds.height ?? 0
                    if !caja.marco.contains(CGPoint(x: p.x, y: alto - p.y)) { MainActor.assumeIsolated { accion() } }
                    return ev
                }
            }
            .onDisappear { if let e = caja.escucha { NSEvent.removeMonitor(e) } }
    }
}
