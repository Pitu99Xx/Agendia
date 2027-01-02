import Nucleo
import QuickLook
import SwiftUI
import UniformTypeIdentifiers

/// Una página abierta: el camino arriba, el título, sus vínculos y los bloques.
struct PaginaVista: View {
    let modelo: Modelo
    let id: UUID
    /// Ya ha crecido: sus piezas entran por turnos.
    let dentro: Bool
    /// Mientras viaja desde su tarjeta, en su lugar se ve otro igual que se puede encoger.
    let tituloQuieto: Bool
    let alMedirTitulo: (CGRect) -> Void
    @State private var arrastre: Arrastre?
    @State private var tope = PaginaVista.ancho

    private struct Arrastre: Equatable { var id: UUID; var reparto: Reparto; var y: Double; var suelto = false }

    static let ancho = 640.0
    static let titulo = Letra(tamano: 40, peso: .bold, linea: 48, apretada: -1.2)
    private var k: Cuaderno { modelo.cuaderno }

    var body: some View {
        // Al recogerse sigue siendo la que era.
        let n = k.pagina?.id == id ? k.pagina! : k.ultima?.id == id ? k.ultima! : k.nota(id) ?? (k.previa?.id == id ? k.previa! : Nota(id: id))
        ZStack {
            if let b = n.base, b.empezada {
                BaseVista(modelo: modelo, n: n, b: b, dentro: dentro, tituloQuieto: tituloQuieto, alMedirTitulo: alMedirTitulo).transition(.offset(y: 14).combined(with: .opacity))
            } else { pagina(n).transition(.opacity) }
            if k.pagina?.id == id { PanelesBase(k: k) }
        }
    }

    private func pagina(_ n: Nota) -> some View {
        VStack(spacing: 0) {
            CaminoNota(modelo: modelo, n: n).entraEn(0, dentro)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    CampoNota(cuaderno: k, nota: id, campo: .titulo, texto: n.titulo, letra: Self.titulo, pista: n.plantilla ? "Nombre de la plantilla" : n.base != nil ? "Base de datos sin título" : "Sin título", pistaFija: true, vez: k.foco?.vez ?? 0)
                        .opacity(tituloQuieto ? 1 : 0)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { alMedirTitulo($0) }
                    if n.plantilla {
                        Label("Plantilla. La verás al crear una página.", systemImage: "square.on.square.dashed").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                            .padding(.horizontal, 12).frame(height: 30).background(Color.marca.opacity(0.7), in: .capsule).padding(.top, 12).entraEn(1, dentro)
                    }
                    if let b = k.baseDe(n) { DatosFicha(k: k, base: b, n: n).padding(.top, 14).entraEn(1, dentro) }
                    if n.base != nil { BaseNueva(k: k).entraEn(2, dentro).transition(.opacity) } else {
                    ChipsNota(modelo: modelo, n: n).padding(.top, 12).padding(.bottom, 16).entraEn(1, dentro)
                    bloques(n)
                    if k.pagina?.id == id, k.enBlanco { PlantillasVista(k: k).entraEn(4, dentro).transition(.asymmetric(insertion: .opacity, removal: .scale(scale: 0.97, anchor: .top).combined(with: .opacity))) }
                    }
                    Color.clear.frame(height: 260).contentShape(.rect).onTapGesture { k.seguir() }.accessibilityHidden(true)
                }
                .frame(width: Self.ancho).padding(.top, 14)
                .animation(.suave, value: k.enBlanco)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: Double.self) { $0.size.width } action: { tope = max(Self.ancho, $0) }
            }
            .scrollIndicators(.never)
        }
        .padding(.horizontal, 28).padding(.top, 14)
        .background { Color.fondo.contentShape(.rect).onTapGesture { NSApp.keyWindow?.makeFirstResponder(nil); k.elegir([]) } }
        .onDrop(of: [.fileURL, .image], delegate: Caida(k: k))
        .quickLookPreview(Binding(get: { k.pagina?.id == id ? k.vistaRapida : nil }, set: { k.vistaRapida = $0 }), in: k.vistaRapida == nil ? [] : k.paraVer)
        .overlay(alignment: .topTrailing) {
            if k.vinculando, k.pagina?.id == id {
                EligeCosa(modelo: modelo) { k.insertar(vinculo: $0) }.padding(12).frame(width: 330).panelNota(22)
                    .padding(.top, 62).padding(.trailing, 28).transition(.scale(scale: 0.86, anchor: .topTrailing).combined(with: .opacity))
            }
        }
    }

    // MARK: Bloques

    private func bloques(_ n: Nota) -> some View {
        let numeros = Nota.numeros(n.bloques), h = k.busca == nil ? [] : k.hallazgos, este = k.halla > 0 && k.halla <= h.count ? h[k.halla - 1] : nil
        let m = medidas(n.bloques)
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(n.bloques.enumerated()), id: \.element.id) { i, b in
                BloqueVista(modelo: modelo, nota: id, b: b, numero: numeros[b.id] ?? 1, elegido: k.elegidos.contains(b.id), ultimo: i == n.bloques.count - 1, vez: k.foco?.vez ?? 0,
                            hallados: h.filter { $0.campo.dueno == b.id }, actual: este?.campo.dueno == b.id ? este : nil, tope: tope,
                            arrastrar: { mover(b.id, $0.translation.height, n.bloques) }, soltar: { soltar(n.bloques) })
                    .onGeometryChange(for: Double.self) { $0.size.height } action: { k.altos[b.id] = $0 }
                    .background { RoundedRectangle(cornerRadius: 12).fill(Color.fondo).padding(.horizontal, -10).opacity(arrastre?.id == b.id && arrastre?.suelto == false ? 1 : 0) }
                    .scaleEffect(arrastre?.id == b.id && arrastre?.suelto == false ? 1.015 : 1)
                    .shadow(color: .black.opacity(arrastre?.id == b.id && arrastre?.suelto == false ? 0.16 : 0), radius: 14, y: 8)
                    .offset(y: corrido(i, m))
                    .zIndex(arrastre?.id == b.id ? 9 : k.insercion?.bloque == b.id || k.menuTabla?.bloque == b.id ? 5 : 0)
                    .entraEn(2 + i, dentro)
                    .transition(.opacity)
            }
        }
        .onGeometryChange(for: Double.self) { $0.frame(in: .global).minY } action: { if k.pagina?.id == id { k.techo = $0 } }
        // Entre qué dos bloques caería lo que se arrastra desde otra app.
        .overlay(alignment: .topLeading) {
            if let i = k.hueco, k.pagina?.id == id { Capsule().fill(.tint).frame(height: 3).offset(y: m.prefix(i).reduce(0, +) - 1.5).allowsHitTesting(false).transition(.opacity) }
        }
    }

    /// Los demás se apartan para dejarle sitio.
    private func corrido(_ i: Int, _ m: [Double]) -> Double {
        guard let a = arrastre else { return 0 }
        return a.reparto.desde == i ? a.y : a.reparto.aparta(i, m)
    }
    private func medidas(_ b: [Bloque]) -> [Double] { b.map { k.altos[$0.id] ?? 28 } }

    private func mover(_ b: UUID, _ y: Double, _ todos: [Bloque]) {
        guard let i = todos.firstIndex(where: { $0.id == b }) else { return }
        let r = Reparto(i, y, medidas(todos))
        if arrastre == nil {
            NSApp.keyWindow?.makeFirstResponder(nil)
            withAnimation(.vivo) { arrastre = Arrastre(id: b, reparto: r, y: y) }
        }
        if arrastre?.reparto != r { Toque.dia(); withAnimation(.vivo) { arrastre?.reparto = r } }
        arrastre?.y = y
    }

    /// Cae en su hueco y, sin que nada se mueva, el orden pasa a ser ese.
    private func soltar(_ todos: [Bloque]) {
        guard let a = arrastre else { return }
        let y = a.reparto.hueco(medidas(todos))
        withAnimation(.vivo) { arrastre?.y = y; arrastre?.suelto = true } completion: {
            guard arrastre?.id == a.id else { return }
            var seco = Transaction()
            seco.disablesAnimations = true
            withTransaction(seco) {
                arrastre = nil
                guard a.reparto.hasta != a.reparto.desde, k.pagina?.id == id, var b = k.pagina?.bloques, b.map(\.id) == todos.map(\.id) else { return }
                b.insert(b.remove(at: a.reparto.desde), at: a.reparto.hasta)
                k.colocar(b)
            }
        }
    }
}

/// Lo que se suelta fuera de los textos; dentro de ellos, lo recoge cada campo.
private struct Caida: DropDelegate {
    let k: Cuaderno
    private var p: NSPasteboard { NSPasteboard(name: .drag) }
    func validateDrop(info: DropInfo) -> Bool { k.pagina != nil && k.pagina?.base == nil && Portapapeles.trae(p) }
    func dropUpdated(info: DropInfo) -> DropProposal? { apuntar(); return DropProposal(operation: .copy) }
    func dropEntered(info: DropInfo) { apuntar() }
    func dropExited(info: DropInfo) { k.dejarDeApuntar() }
    func performDrop(info: DropInfo) -> Bool { k.soltar(p) }
    /// El ratón, en la ventana y hacia abajo.
    private func apuntar() { if let w = NSApp.windows.first(where: { $0.isVisible && !($0 is NSPanel) && $0.contentView != nil }) { k.apuntar(w.contentView!.bounds.height - w.mouseLocationOutsideOfEventStream.y) } }
}

extension View {
    /// Las piezas de la página llegan después de que empiece a crecer, y se apagan juntas al cerrarla.
    func entraEn(_ turno: Int, _ dentro: Bool) -> some View { modifier(EntraEn(turno: turno, dentro: dentro)) }
}

private struct EntraEn: ViewModifier {
    let turno: Int
    let dentro: Bool
    @Environment(\.accessibilityReduceMotion) private var quieto

    func body(content: Content) -> some View {
        content.opacity(dentro ? 1 : 0).offset(y: dentro || quieto ? 0 : 16)
            .animation(dentro && !quieto ? .suave.delay(0.13 + Double(min(turno, 14)) * 0.026) : .easeOut(duration: 0.12), value: dentro)
    }
}

/// «‹ Notas» o «Docencia / Memoria», y a la derecha lo que se puede hacer con la página.
private struct CaminoNota: View {
    let modelo: Modelo
    let n: Nota
    @State private var texto = ""
    @FocusState private var buscando: Bool
    private var k: Cuaderno { modelo.cuaderno }

    var body: some View {
        HStack(spacing: 2) {
            if let b = k.baseDe(n) { BotonCamino(icono: "chevron.left", texto: b.nombre) { k.abrir(b.id) } } else { BotonCamino(icono: "chevron.left", texto: "Notas") { k.cerrar() } }
            ForEach(k.esFicha(n) ? [] : madres) { m in
                Text("/").foregroundStyle(.tertiary)
                BotonCamino(texto: m.nombre) { k.abrir(m.id) }
            }
            Spacer(minLength: 12)
            if k.busca != nil, k.pagina?.id == n.id { buscador.transition(.offset(x: 16).combined(with: .opacity)) }
            herramientas
        }
        .frame(height: 40).padding(.leading, -8)
    }

    private var madres: [Nota] {
        var s: [Nota] = [], x = k.nota(n.madre), vistas: Set<UUID> = [n.id]
        while let m = x, vistas.insert(m.id).inserted { s.insert(m, at: 0); x = k.nota(m.madre) }
        return s
    }

    private var herramientas: some View {
        HStack(spacing: 2) {
            if !n.plantilla, n.base == nil { boton("link", "Vincular con un evento o recordatorio", k.vinculando) { withAnimation(.vivo) { k.vinculando.toggle() } } }
            boton("magnifyingglass", "Buscar en la página (⌘F)", k.busca != nil) { k.buscar(k.busca == nil ? "" : nil) }
            Menu { AccionesNota(cuaderno: k, n: n) } label: { Image(systemName: "ellipsis").font(.system(size: 14, weight: .semibold)).frame(width: 34, height: 32).contentShape(.capsule) }
                .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).fixedSize().accessibilityLabel("Más")
        }
        .padding(3).glassEffect(.regular, in: .capsule)
    }

    private func boton(_ icono: String, _ ayuda: String, _ puesto: Bool, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Image(systemName: icono).font(.system(size: 14, weight: .semibold)).frame(width: 34, height: 32)
                .background(Color.marca.opacity(puesto ? 1 : 0), in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(Hundido()).help(ayuda).accessibilityLabel(ayuda)
    }

    private var buscador: some View {
        let h = k.hallazgos.count
        return HStack(spacing: 8) {
            TextField("Buscar en la página", text: $texto).textFieldStyle(.plain).font(.system(size: 13.5)).frame(width: 150).focused($buscando)
                .onSubmit { k.hallar(1); trasPintar { trasPintar { buscando = true } } }
            Text(texto.isEmpty ? "" : h == 0 ? "Nada" : k.halla == 0 ? "\(h)" : "\(k.halla) de \(h)").font(.system(size: 12)).monospacedDigit().foregroundStyle(.secondary)
            Button("Anterior", systemImage: "chevron.up") { k.hallar(-1) }.labelStyle(.iconOnly).buttonStyle(.plain).disabled(h == 0)
            Button("Siguiente", systemImage: "chevron.down") { k.hallar(1) }.labelStyle(.iconOnly).buttonStyle(.plain).disabled(h == 0)
        }
        .padding(.horizontal, 14).frame(height: 38).glassEffect(.regular, in: .capsule).padding(.trailing, 6)
        .onAppear { texto = ""; trasPintar { buscando = true } }
        .onChange(of: texto) { k.escribirBusca(texto) }
    }
}

struct BotonCamino: View {
    var icono: String?
    let texto: String
    let accion: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: accion) {
            HStack(spacing: 5) {
                if let icono { Image(systemName: icono).font(.system(size: 13, weight: .semibold)) }
                Text(texto).font(.system(size: 14, weight: .semibold)).lineLimit(1)
            }
            .padding(.leading, icono == nil ? 10 : 8).padding(.trailing, icono == nil ? 10 : 12).frame(height: 34)
            .background(Color.marca.opacity(encima ? 0.8 : 0), in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(.plain).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
    }
}

/// Lo mismo en la página, en la portada y en la barra lateral.
struct AccionesNota: View {
    let cuaderno: Cuaderno
    let n: Nota

    var body: some View {
        if !n.plantilla {
            if n.base == nil { Button("Subpágina nueva", systemImage: "doc.badge.plus") { cuaderno.crear(en: n.id) } } else if n.base?.empezada == true { Button("Ficha nueva", systemImage: "plus") { cuaderno.crearFicha(en: n.id) } }
            Menu("Mover a", systemImage: "folder") {
                Button("Fuera de otras páginas") { cuaderno.mover(n.id, a: nil) }.disabled(n.madre == nil)
                Divider()
                let suyas = Rama.descendencia(n.id, en: cuaderno.lista)
                ForEach(cuaderno.lista.filter { !suyas.contains($0.id) }) { m in Button(m.nombre) { cuaderno.mover(n.id, a: m.id) }.disabled(n.madre == m.id) }
            }
            Button("Duplicar", systemImage: "plus.square.on.square") { cuaderno.duplicar(n.id) }
            if n.base == nil { Button("Guardar como plantilla", systemImage: "square.on.square.dashed") { cuaderno.guardarComoPlantilla(n.id) }.disabled(n.vacia) }
            Divider()
        }
        Button("Eliminar", systemImage: "trash", role: .destructive) { cuaderno.eliminar(n.id) }
    }
}

/// Con qué está vinculada.
private struct ChipsNota: View {
    let modelo: Modelo
    let n: Nota

    var body: some View {
        Flujo(hueco: 8) { ForEach(n.vinculos) { v in Chip(modelo: modelo, v: v).transition(.ficha) } }
    }

    private struct Chip: View {
        let modelo: Modelo
        let v: Vinculo
        @State private var encima = false

        var body: some View {
            let x = modelo.cuaderno.visto(v)
            HStack(spacing: 7) {
                Button { if let e = x.elemento { modelo.ensenar(e) } } label: {
                    HStack(spacing: 7) {
                        Image(systemName: x.icono).font(.system(size: 12.5, weight: .medium)).foregroundStyle(x.elemento.map { AnyShapeStyle(Color($0.coleccion.tinte)) } ?? AnyShapeStyle(.secondary))
                        Text(x.texto).font(.system(size: 13, weight: .medium)).lineLimit(1).foregroundStyle(x.perdido ? .secondary : .primary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain).help(x.perdido ? "Ya no está. La nota se queda" : "Ver en su sitio")
                if encima { BotonQuitar("Quitar el vínculo") { modelo.cuaderno.desvincular(v) }.transition(.ficha) }
            }
            .padding(.leading, 10).padding(.trailing, encima ? 8 : 12).frame(height: 30)
            .background(Color.marca.opacity(encima ? 1 : 0.7), in: .capsule)
            .onHover { si in withAnimation(.vivo) { encima = si } }
        }
    }
}
