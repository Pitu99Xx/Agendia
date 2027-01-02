import Nucleo
import SwiftUI

/// Una imagen con su pie. Se cambia de medida tirando de los lados o con los botones de arriba.
struct ImagenNota<Pie: View>: View {
    let k: Cuaderno
    let b: Bloque
    let a: Adjunto
    let elegido: Bool
    let encima: Bool
    /// Lo que da de sí la página.
    let tope: Double
    @ViewBuilder let pie: Pie
    @State private var imagen: NSImage?
    @State private var tirando: Double?

    var body: some View {
        let e = k.carpeta.archivos?[a.archivo]
        if k.carpeta.url == nil || k.carpeta.archivos != nil && e == nil {
            FilaArchivo(k: k, b: b, a: a, elegido: elegido)
        } else {
            let m = a.medida(tirando ?? a.tamano.ancho, tope: tope)
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    Color.marca.opacity(0.45)
                    if let i = imagen { Image(nsImage: i).resizable().transition(.opacity) } else if e?.estado == .bajando || e?.estado == .enLaNube { ProgressView().controlSize(.small) }
                }
                .frame(width: m.ancho, height: m.alto).clipShape(.rect(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 21).strokeBorder(.tint, lineWidth: 3).padding(-3).opacity(elegido ? 1 : 0) }
                .contentShape(.rect)
                .gesture(TapGesture(count: 2).onEnded { k.verRapido(b) }).simultaneousGesture(TapGesture().onEnded { k.elegir([b.id]) })
                .overlay {
                    let ve = encima || elegido || tirando != nil
                    HStack { lado(-1); Spacer(); lado(1) }.padding(.horizontal, 3).opacity(ve ? 1 : 0)
                    if m.ancho > 290 {
                        Segmentos(opciones: Adjunto.Tamano.allCases.map { ($0, $0.nombre, $0 == .ancha ? 66 : 80) }, elegido: Binding(get: { a.tamano }, set: { k.medir(b.id, $0) }))
                            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing).opacity(ve && tirando == nil ? 1 : 0)
                    }
                }
                .animation(.easeOut(duration: 0.18), value: encima)
                .accessibilityElement(children: .contain).accessibilityLabel(b.texto.isEmpty ? a.archivo : b.texto)
                pie.frame(width: max(200, min(m.ancho, PaginaVista.ancho)) - 4).padding(.leading, 2)
            }
            // La ancha se sale lo mismo por los dos lados.
            .offset(x: m.ancho > PaginaVista.ancho ? (PaginaVista.ancho - m.ancho) / 2 : 0)
            .frame(width: PaginaVista.ancho, alignment: .leading)
            .task(id: e) {
                if e?.estado == .enLaNube { k.carpeta.bajar(a.archivo) }
                guard e?.estado == .esta else { return }
                if let ya = k.carpeta.yaVista(a.archivo) { imagen = ya; return }
                let i = await k.carpeta.vista(a.archivo)
                withAnimation(.easeOut(duration: 0.25)) { imagen = i }
            }
            .onChange(of: a.archivo) { imagen = k.carpeta.yaVista(a.archivo) }
        }
    }

    private func lado(_ s: Double) -> some View {
        Capsule().fill(.white.opacity(0.92)).shadow(color: .black.opacity(0.4), radius: 2.5, y: 1).frame(width: 6, height: 48)
            .frame(width: 18, height: 80).contentShape(.rect)
            .pointerStyle(.frameResize(position: s < 0 ? .leading : .trailing))
            .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
                .onChanged { g in
                    let de = a.medida(a.tamano.ancho, tope: tope).ancho
                    // Al salirse por los dos lados, cada punto que se tira vale por dos.
                    tirando = min(max(de + g.translation.width * s * (a.tamano == .ancha ? 2 : 1), 240), tope)
                }
                .onEnded { _ in
                    let t = tirando.map(Adjunto.Tamano.cerca) ?? a.tamano
                    if t != a.tamano { Toque.dia() }
                    withAnimation(.amplio) { tirando = nil }
                    k.medir(b.id, t)
                })
            .accessibilityHidden(true)
    }
}

/// Un archivo: qué es, cuánto ocupa y si está a mano.
struct FilaArchivo: View {
    let k: Cuaderno
    let b: Bloque
    let a: Adjunto
    let elegido: Bool
    @State private var encima = false

    var body: some View {
        let sinCarpeta = k.carpeta.url == nil, e = k.carpeta.archivos?[a.archivo], falta = sinCarpeta || k.carpeta.archivos != nil && e == nil
        let peso = Int64(e?.bytes ?? a.bytes).formatted(.byteCount(style: .file))
        HStack(spacing: 13) {
            ZStack {
                if a.siglas.isEmpty { Image(systemName: "doc").font(.system(size: 15, weight: .medium)) } else { Text(a.siglas).font(.system(size: 11, weight: .bold)) }
            }
            .foregroundStyle(.secondary).frame(width: 36, height: 36).background(Color.pulgar, in: .rect(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 1) {
                Text(a.archivo).font(.system(size: 15, weight: .semibold)).foregroundStyle(falta ? .secondary : .primary).lineLimit(1).truncationMode(.middle)
                Text(sinCarpeta ? "Falta elegir la carpeta" : falta ? "No está en la carpeta" : e?.estado == .enLaNube ? peso + ", sin descargar" : e?.estado == .bajando ? peso + ", descargando" : peso)
                    .font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1).contentTransition(.opacity)
            }
            Spacer(minLength: 8)
            if sinCarpeta { boton("Elegir") { k.pedirCarpeta() } } else if falta { boton("Buscar") { k.buscarArchivo(b) } } else if e?.estado == .enLaNube {
                Button { k.carpeta.bajar(a.archivo) } label: { Image(systemName: "icloud.and.arrow.down").font(.system(size: 16, weight: .medium)).foregroundStyle(.secondary).frame(width: 38, height: 38).contentShape(.rect) }
                    .buttonStyle(Hundido()).help("Descargar de iCloud").accessibilityLabel("Descargar de iCloud").transition(.opacity)
            } else if e?.estado == .bajando { ProgressView().controlSize(.small).frame(width: 38, height: 38).transition(.opacity) } else { boton("Abrir") { k.abrirArchivo(b) }.transition(.opacity) }
        }
        .animation(.suave, value: e?.estado)
        .padding(.leading, 10).padding(.trailing, 10).frame(minHeight: 56)
        .background(Color.marca.opacity(encima ? 0.8 : 0.55), in: .rect(cornerRadius: 16))
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.tint, lineWidth: 2).opacity(elegido ? 1 : 0) }
        .contentShape(.rect)
        .gesture(TapGesture(count: 2).onEnded { k.abrirArchivo(b) }).simultaneousGesture(TapGesture().onEnded { k.elegir([b.id]) })
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
    }

    private func boton(_ t: String, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) { Text(t).font(.system(size: 13.5, weight: .semibold)).padding(.horizontal, 14).frame(height: 34).background(Color.marca, in: .rect(cornerRadius: 12)).contentShape(.rect) }.buttonStyle(Hundido())
    }
}

/// La primera vez: dónde se guardan los archivos.
struct PreguntaCarpeta: View {
    let k: Cuaderno

    var body: some View {
        ZStack {
            if k.preguntaCarpeta {
                Color.velo.contentShape(.rect).onTapGesture { k.responderCarpeta(false) }.accessibilityHidden(true).transition(.opacity)
                VStack(spacing: 0) {
                    Image(systemName: "folder").font(.system(size: 26, weight: .medium)).foregroundStyle(.white).frame(width: 60, height: 60).background(.tint, in: .rect(cornerRadius: 20)).padding(.bottom, 16)
                    Text("Elige una carpeta para tus archivos").font(.system(size: 21, weight: .bold)).tracking(-0.3).padding(.bottom, 8).accessibilityAddTraits(.isHeader)
                    Text("Ahí se guardarán las imágenes y los archivos de tus notas. Agendia no verá nada más de tu iCloud Drive.").font(.system(size: 15)).lineSpacing(3).foregroundStyle(.secondary).padding(.bottom, 20)
                    HStack(spacing: 12) {
                        Image(systemName: "folder").font(.system(size: 18, weight: .medium)).frame(width: 24)
                        VStack(alignment: .leading, spacing: 1) { Text("Agendia").font(.system(size: 15, weight: .semibold)); Text("iCloud Drive").font(.system(size: 13)).foregroundStyle(.secondary) }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 58).background(Color.filaFicha, in: .rect(cornerRadius: 18)).padding(.bottom, 20)
                    HStack(spacing: 10) {
                        boton("Ahora no", false) { k.responderCarpeta(false) }.frame(width: 156)
                        boton("Elegir carpeta", true) { k.responderCarpeta(true) }.keyboardShortcut(.defaultAction)
                    }
                    Text("Solo se pregunta la primera vez. Puedes cambiarla pulsando en tu cuenta, abajo a la izquierda.").font(.system(size: 13)).foregroundStyle(.secondary).padding(.top, 14)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28).padding(.top, 30).padding(.bottom, 24).frame(width: 440)
                .background(Color.tarjeta.opacity(0.62)).clipShape(.rect(cornerRadius: 30)).glassEffect(.regular, in: .rect(cornerRadius: 30))
                .shadow(color: .black.opacity(0.26), radius: 34, y: 22)
                .accessibilityAddTraits(.isModal)
                .transition(.offset(y: 18).combined(with: .scale(scale: 0.94)).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).ignoresSafeArea()
    }

    private func boton(_ t: String, _ principal: Bool, _ accion: @escaping () -> Void) -> some View {
        Button(action: accion) {
            Text(t).font(.system(size: 15, weight: .semibold)).foregroundStyle(principal ? Color.ahoraTexto : .primary).frame(maxWidth: .infinity).frame(height: 44)
                .background(principal ? Color.ahora : Color.marca, in: .rect(cornerRadius: 16)).contentShape(.rect)
        }
        .buttonStyle(Hundido())
    }
}

/// Al borrar lo que tiene archivos: si se van también de la carpeta.
struct PreguntaArchivos: ViewModifier {
    let k: Cuaderno

    func body(content: Content) -> some View {
        content
            .confirmationDialog(k.preguntaBorrar?.titulo ?? "", isPresented: Binding(get: { k.preguntaBorrar != nil }, set: { if !$0 { k.preguntaBorrar = nil } }), presenting: k.preguntaBorrar) { p in
                Button(p.todo, role: .destructive) { p.hacer(p.archivos) }
                Button(p.solo) { p.hacer([]) }
                Button("Cancelar", role: .cancel) {}
            } message: { Text($0.detalle) }
    }
}

/// Lo que se ofrece en una página sin estrenar.
struct PlantillasVista: View {
    let k: Cuaderno

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("O empieza con una plantilla").font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top), count: 3), spacing: 12) {
                ForEach(k.plantillas.map(Plantilla.init) + Plantilla.hechas) { p in
                    Comienzo(icono: p.icono, nombre: p.nombre, detalle: p.detalle.isEmpty ? "Escrita por ti" : p.detalle) { k.usar(p) }
                        .contextMenu {
                            if let id = p.nota {
                                Button("Editar", systemImage: "pencil") { k.abrir(id) }
                                Button("Eliminar", systemImage: "trash", role: .destructive) { k.eliminar(id) }
                            }
                        }
                        .transition(.ficha)
                }
                Comienzo(icono: "rectangle.split.3x1", nombre: "Base de datos", detalle: "Fichas en tablero, tabla, lista o calendario") { k.hacerBase() }
                Comienzo(icono: "plus", nombre: "Plantilla nueva", detalle: "Escríbela una vez y úsala siempre", nueva: true) { k.crear(plantilla: true) }
            }
        }
        .padding(.top, 52)
    }
}

/// Una tarjeta con la que empezar algo.
struct Comienzo: View {
    let icono: String
    let nombre: String
    let detalle: String
    var nueva = false
    let accion: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: accion) {
            VStack(alignment: .leading, spacing: 4) {
                Image(systemName: icono).font(.system(size: 17, weight: .medium)).foregroundStyle(nueva ? .secondary : .primary).frame(height: 20).padding(.bottom, 6)
                Text(nombre).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text(detalle).font(.system(size: 13)).lineSpacing(1).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
            }
            .padding(16).frame(maxWidth: .infinity, minHeight: 116, alignment: .topLeading)
            .background { if !nueva { RoundedRectangle(cornerRadius: 18).fill(Color.tarjeta) } }
            .overlay { if nueva { RoundedRectangle(cornerRadius: 18).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])) } else { RoundedRectangle(cornerRadius: 18).strokeBorder(.primary.opacity(0.06)) } }
            .shadow(color: .black.opacity(nueva ? 0 : encima ? 0.12 : 0.06), radius: encima ? 11 : 2, y: encima ? 8 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain).offset(y: encima && !nueva ? -2 : 0)
        .onHover { encima = $0 }.animation(.vivo, value: encima)
    }
}
