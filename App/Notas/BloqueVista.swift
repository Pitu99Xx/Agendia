import Nucleo
import SwiftUI

/// Un bloque de la página, con su asa para moverlo.
struct BloqueVista: View {
    let modelo: Modelo
    let nota: UUID
    let b: Bloque
    var numero = 1
    let elegido: Bool
    /// La última línea invita a escribir aunque no se esté en ella.
    var ultimo = false
    let vez: Int
    var hallados: [Cuaderno.Hallazgo] = []
    var actual: Cuaderno.Hallazgo?
    /// Lo más ancha que puede ser una imagen.
    var tope = PaginaVista.ancho
    var arrastrar: (DragGesture.Value) -> Void = { _ in }
    var soltar: () -> Void = {}
    @State private var encima = false
    private var k: Cuaderno { modelo.cuaderno }

    var body: some View {
        cuerpo
            .padding(.leading, Double(b.nivel) * 26)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, arriba).padding(.bottom, abajo)
            .background { RoundedRectangle(cornerRadius: 8).fill(Color.ficha).padding(.horizontal, -8).opacity(elegido && b.adjunto == nil ? 1 : 0) }
            .overlay(alignment: .topLeading) { asa.offset(x: -30, y: arriba + centro - 13) }
            // El margen del asa cuenta como parte de la línea: al ir hacia ella no se apaga.
            .padding(margen).contentShape(.rect).onHover { encima = $0 }.padding(margen.negado)
            .zIndex(k.insercion?.bloque == b.id || k.menuTabla?.bloque == b.id ? 5 : 0)
    }

    /// Lo que sobresale por los lados también se puede pulsar: el asa, las barras de una tabla o una imagen ancha.
    private var margen: EdgeInsets {
        switch b.clase {
        case .tabla: EdgeInsets(top: 0, leading: 36, bottom: 0, trailing: 48)
        case .imagen: EdgeInsets(top: 0, leading: max(34, (tope - PaginaVista.ancho) / 2), bottom: 0, trailing: max(0, (tope - PaginaVista.ancho) / 2))
        default: EdgeInsets(top: 0, leading: 34, bottom: 0, trailing: 0)
        }
    }

    // MARK: Asa

    private var asa: some View {
        Puntos().foregroundStyle(.tertiary)
            .frame(width: 22, height: 26).background(Color.marca.opacity(0.6), in: .rect(cornerRadius: 7))
            .opacity(encima || elegido ? 1 : 0).animation(.easeOut(duration: 0.14), value: encima)
            .contentShape(.rect)
            .onTapGesture { k.elegir([b.id]) }
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global).onChanged(arrastrar).onEnded { _ in soltar() })
            .contextMenu { menu }
            .help("Arrastra para mover. Con el clic derecho, más opciones").accessibilityLabel("Mover el bloque")
            .accessibilityAction(named: "Subir") { k.mover([b.id], -1) }.accessibilityAction(named: "Bajar") { k.mover([b.id], 1) }
    }

    @ViewBuilder private var menu: some View {
        if b.clase.escribe {
            Menu("Convertir en") {
                ForEach(Cuaderno.opciones.filter(\.clase.escribe)) { o in Button(o.nombre, systemImage: o.icono) { k.convertir(b.id, en: o.clase) }.disabled(o.clase == b.clase) }
            }
        }
        if let a = b.adjunto {
            Button("Abrir") { k.abrirArchivo(b) }
            Button("Vista rápida") { k.verRapido(b) }
            Button("Mostrar en el Finder") { k.ensenarEnFinder(a) }
            Button("Cambiar por otro…") { k.buscarArchivo(b) }
            Divider()
        }
        Button("Subir") { k.mover([b.id], -1) }
        Button("Bajar") { k.mover([b.id], 1) }
        Button("Duplicar") { k.duplicar(bloque: b.id) }
        Divider()
        Button("Eliminar", role: .destructive) { k.quitar([b.id]) }
    }

    // MARK: Medidas

    private var arriba: Double {
        switch b.clase { case .encabezado: 22; case .apartado: 14; case .aviso, .codigo, .vinculo: 6; case .cita, .archivo: 4; case .imagen: 10; case .tabla: 0; default: 2 }
    }
    private var abajo: Double {
        switch b.clase { case .encabezado: 6; case .apartado: 4; case .aviso, .codigo, .vinculo: 6; case .cita, .archivo: 4; case .imagen: 8; case .tabla: 0; default: 2 }
    }
    /// La mitad de la primera línea: a esa altura va el asa.
    private var centro: Double {
        switch b.clase { case .encabezado: 14; case .apartado: 12; case .aviso: 24; case .codigo: 24; case .vinculo: 22; case .tarea: 16; case .separador: 13; case .pagina: 17; case .archivo: 28; case .imagen: 16; case .tabla: 15; default: 11 }
    }

    // MARK: Cada clase

    @ViewBuilder private var cuerpo: some View {
        switch b.clase {
        case .texto: campo(Letra(), "Escribe, o pulsa / para insertar", fija: ultimo)
        case .encabezado: campo(Letra(tamano: 21, peso: .bold, linea: 28, apretada: -0.34), "Encabezado", fija: true)
        case .apartado: campo(Letra(tamano: 17, peso: .semibold, linea: 24, apretada: -0.1), "Encabezado pequeño", fija: true)
        case .punto:
            HStack(alignment: .top, spacing: 0) { Circle().fill(.primary).frame(width: 5, height: 5).frame(width: 24, height: 20); campo(Letra(), "Lista", fija: true) }
        case .numero:
            HStack(alignment: .top, spacing: 0) {
                Text("\(numero).").font(.system(size: 16)).monospacedDigit().foregroundStyle(.secondary).fixedSize().frame(minWidth: 18, alignment: .trailing).padding(.trailing, 7)
                campo(Letra(), "Lista", fija: true)
            }
        case .tarea:
            HStack(alignment: .top, spacing: 5) {
                Casilla(b.texto, hecho: b.hecha, lado: 20) { k.marcar(b.id) }.padding(.leading, -5)
                campo(Letra(tachada: b.hecha), "Tarea", fija: true).padding(.vertical, 5)
            }
        case .cita:
            campo(Letra(suave: true), "Cita", fija: true).padding(.leading, 16)
                .overlay(alignment: .leading) { Capsule().fill(.tertiary).frame(width: 3) }
        case .aviso:
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "lightbulb").font(.system(size: 16, weight: .medium)).foregroundStyle(.tint).frame(width: 20, height: 20)
                campo(Letra(tamano: 15, linea: 22), "Aviso", fija: true)
            }
            .padding(.horizontal, 16).padding(.vertical, 12).background(Color.accentColor.opacity(0.1), in: .rect(cornerRadius: 16))
        case .codigo:
            campo(Letra(tamano: 13.5, linea: 20, codigo: true), "Código", fija: true)
                .padding(.horizontal, 16).padding(.vertical, 13).background(Color.marca.opacity(0.6), in: .rect(cornerRadius: 14))
        case .separador:
            Rectangle().fill(.quaternary).frame(height: 1).frame(height: 24).contentShape(.rect).onTapGesture { k.elegir([b.id]) }.accessibilityLabel("Separador")
        case .vinculo: if let v = b.vinculo { FilaVinculo(modelo: modelo, v: v) }
        case .pagina: FilaPagina(cuaderno: k, id: b.pagina)
        case .tabla: if let t = b.tabla { TablaVista(k: k, nota: nota, id: b.id, t: t, vez: vez, hallados: hallados, actual: actual) }
        case .imagen:
            if let a = b.adjunto { ImagenNota(k: k, b: b, a: a, elegido: elegido, encima: encima, tope: tope) { campo(Letra(tamano: 13, linea: 18, suave: true), encima || elegido ? "Añade un pie" : "", fija: true) } }
        case .archivo: if let a = b.adjunto { FilaArchivo(k: k, b: b, a: a, elegido: elegido) }
        }
    }

    private func campo(_ l: Letra, _ pista: String, fija: Bool) -> some View {
        CampoNota(cuaderno: k, nota: nota, campo: .bloque(b.id), texto: b.texto, letra: l, pista: b.pista ?? pista, pistaFija: fija || b.pista != nil, hallados: hallados.map(\.sitio), actual: actual?.sitio, vez: vez)
            .overlay(alignment: .topLeading) { if let i = k.insercion, i.bloque == b.id, k.pagina?.id == nota { insercion(i, l.linea) } }
    }

    /// El menú nace de la barra que se ha escrito, hacia abajo o, si no cabe, hacia arriba.
    private func insercion(_ i: Cuaderno.Insercion, _ linea: Double) -> some View {
        ZStack(alignment: i.arriba ? .bottomLeading : .topLeading) {
            switch i.paso {
            case .menu: MenuBloques(cuaderno: k, i: i).transition(.opacity)
            case .vinculo: EligeCosa(modelo: modelo) { k.insertar(vinculo: $0) }.padding(12).frame(width: 330).panelNota(22).transition(.opacity)
            case .pagina: EligeNota(cuaderno: k, menos: [nota]) { k.insertar(pagina: $0) }.padding(12).frame(width: 330).panelNota(22).transition(.opacity)
            }
        }
        .fixedSize()
        .frame(width: 0, height: 0, alignment: i.arriba ? .bottomLeading : .topLeading)
        .offset(x: i.sitio.x - 10, y: i.sitio.y + (i.arriba ? -8 : linea + 6))
        .transition(.asymmetric(insertion: .scale(scale: 0.86, anchor: i.arriba ? .bottomLeading : .topLeading).combined(with: .opacity),
                                removal: .scale(scale: 0.94, anchor: i.arriba ? .bottomLeading : .topLeading).combined(with: .opacity)))
    }
}

private extension EdgeInsets { var negado: EdgeInsets { EdgeInsets(top: -top, leading: -leading, bottom: -bottom, trailing: -trailing) } }

/// Los seis puntos de lo que se puede coger.
struct Puntos: View {
    var body: some View {
        Grid(horizontalSpacing: 3, verticalSpacing: 3) { ForEach(0..<3, id: \.self) { _ in GridRow { Circle(); Circle() } } }.frame(width: 9, height: 15).accessibilityHidden(true)
    }
}

/// Un evento o un recordatorio dentro del texto. El recordatorio se completa desde aquí.
private struct FilaVinculo: View {
    let modelo: Modelo
    let v: Vinculo
    @State private var encima = false

    var body: some View {
        let x = modelo.cuaderno.visto(v), tinte = x.elemento.map { Color($0.coleccion.tinte) } ?? Color.secondary
        HStack(spacing: 11) {
            if v.tipo == .recordatorio, let e = x.elemento {
                Casilla(e, color: tinte) { modelo.completar(e) }.padding(-5)
            } else {
                Image(systemName: x.icono).font(.system(size: 15, weight: .medium)).foregroundStyle(tinte).frame(width: 21)
            }
            Text(x.titulo).font(.system(size: 15, weight: .medium)).lineLimit(1).tachado(x.perdido || x.elemento?.hecho == true)
            Spacer(minLength: 8)
            Text(x.cuando).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(.horizontal, 14).frame(height: 44)
        .background(Color.marca.opacity(encima && !x.perdido ? 0.9 : 0.5), in: .rect(cornerRadius: 14)).contentShape(.rect)
        .onTapGesture { if let e = x.elemento { modelo.ensenar(e) } }
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        .accessibilityAddTraits(.isButton).help(x.perdido ? "Ya no está. La nota se queda" : "Ver en su sitio")
    }
}

private struct FilaPagina: View {
    let cuaderno: Cuaderno
    let id: UUID?
    @State private var encima = false

    var body: some View {
        let n = cuaderno.nota(id)
        HStack(spacing: 10) {
            Image(systemName: n?.icono ?? "doc.text").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary).frame(width: 20)
            Text(n?.nombre ?? "Página eliminada").font(.system(size: 16, weight: .medium)).foregroundStyle(n == nil ? .secondary : .primary).lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8).frame(height: 34)
        .background(Color.marca.opacity(encima && n != nil ? 0.7 : 0), in: .rect(cornerRadius: 10)).contentShape(.rect).padding(.horizontal, -8)
        .onTapGesture { if let n { cuaderno.abrir(n.id) } }
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima).accessibilityAddTraits(.isButton)
    }
}
