import Nucleo
import SwiftUI

/// Un paso que se va llenando: sin empezar, en ello o terminado.
struct Paso: View {
    let avance: Int
    private var color: AnyShapeStyle { avance == 0 ? AnyShapeStyle(.secondary) : avance == 1 ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.terminado) }

    var body: some View {
        ZStack {
            Circle().strokeBorder(color, lineWidth: 1.6)
            Sector(k: Double(avance) / 2).fill(color).padding(3.6)
        }
        .frame(width: 14, height: 14).animation(.vivo, value: avance).accessibilityHidden(true)
    }

    private struct Sector: Shape {
        var k: Double
        var animatableData: Double { get { k } set { k = newValue } }
        func path(in r: CGRect) -> Path {
            Path { p in
                guard k > 0.01 else { return }
                let c = CGPoint(x: r.midX, y: r.midY)
                p.move(to: c); p.addArc(center: c, radius: r.width / 2, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * min(k, 1)), clockwise: false); p.closeSubpath()
            }
        }
    }
}

extension Color {
    static let terminado = Color(nsColor: NSColor(name: nil) {
        $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(red: 0.36, green: 0.80, blue: 0.62, alpha: 1) : NSColor(red: 0.11, green: 0.50, blue: 0.36, alpha: 1)
    })
}

/// La señal de una opción: su paso o su color.
struct SenalOpcion: View {
    let p: Propiedad
    let o: Propiedad.Opcion
    var body: some View {
        if p.pasos { Paso(avance: p.avance(o)) } else { Circle().fill(Color(o.tinte)).frame(width: 8, height: 8) }
    }
}

/// Un dato para leerlo, sin poder tocarlo.
struct DatoVista: View {
    let p: Propiedad
    let d: Dato?
    /// Con el nombre de la propiedad donde solo no se entendería.
    var suelto = false
    var larga = false

    var body: some View {
        switch p.tipo {
        case .seleccion, .etiquetas:
            HStack(spacing: 10) { ForEach(p.elegidas(d)) { o in HStack(spacing: 7) { SenalOpcion(p: p, o: o); Text(o.nombre).lineLimit(1) } } }
        case .fecha: con("calendar", d?.dia.map { Cuaderno.fecha($0, larga: larga) } ?? "")
        case .casilla: con(d?.hecha == true ? "checkmark.square" : "square", p.nombre)
        case .enlace: con("link", Dato.corto(d?.escrito ?? ""))
        case .archivo: con("paperclip", d?.adjunto?.archivo ?? "")
        case .numero: Text(suelto ? "\(p.nombre): \(d?.valor.map(Dato.escribir) ?? "")" : d?.valor.map(Dato.escribir) ?? "").monospacedDigit().lineLimit(1)
        case .texto: Text(d?.escrito ?? "").lineLimit(1)
        }
    }

    private func con(_ icono: String, _ t: String) -> some View {
        HStack(spacing: 6) {
            if suelto { Image(systemName: icono).font(.system(size: 11.5, weight: .medium)) }
            Text(t).lineLimit(1).truncationMode(.middle)
        }
    }
}

/// Un botón que sabe dónde está, para abrir un panel a su lado.
struct Ancla<C: View>: View {
    let accion: (CGRect) -> Void
    @ViewBuilder let contenido: C
    private final class Caja { var marco = CGRect.zero }
    @State private var caja = Caja()

    var body: some View {
        Button { accion(caja.marco) } label: { contenido.contentShape(.rect) }.buttonStyle(.plain)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { caja.marco = $0 }
    }
}

/// Un dato que se cambia donde está: en la página de la ficha o en la tabla.
struct ValorVista: View {
    let k: Cuaderno
    let base: UUID
    let p: Propiedad
    let ficha: UUID
    let d: Dato?
    var enTabla = false
    @State private var encima = false

    var body: some View {
        Group {
            switch p.tipo {
            case .texto, .numero, .enlace: CampoDato(k: k, p: p, ficha: ficha, d: d, enTabla: enTabla)
            case .casilla: Casilla(p.nombre, hecho: d?.hecha == true, lado: 19) { k.poner(ficha, p.id) { $0.hecha.toggle() } }.padding(.leading, -5).frame(maxWidth: .infinity, alignment: .leading)
            case .seleccion, .etiquetas, .fecha:
                Ancla { k.abrirPanel(.valor(ficha: ficha, propiedad: p.id), de: base, $0) } contenido: {
                    HStack(spacing: 0) {
                        if p.vacia(d) { Text("Vacío").foregroundStyle(.tertiary).opacity(enTabla && !encima ? 0 : 1) } else if enTabla { DatoVista(p: p, d: d) } else {
                            // En la página hay sitio para todas: pasan a otra línea.
                            if p.tipo == .etiquetas { Flujo(hueco: 10) { ForEach(p.elegidas(d)) { o in HStack(spacing: 7) { SenalOpcion(p: p, o: o); Text(o.nombre) } } } } else { DatoVista(p: p, d: d, larga: true) }
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: enTabla ? 34 : 32, alignment: .leading).clipped()
                }
            case .archivo: archivo
            }
        }
        .padding(.horizontal, 8)
        .background(Color.marca.opacity(encima ? 0.55 : 0), in: .rect(cornerRadius: 9)).padding(.horizontal, -8)
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.12), value: encima)
        .accessibilityElement(children: .contain).accessibilityLabel(p.nombre)
    }

    private var archivo: some View {
        HStack(spacing: 8) {
            if let a = d?.adjunto {
                let falta = k.carpeta.archivos.map { $0[a.archivo] == nil } ?? false
                Button { if !falta { k.abrirArchivo(a) } } label: {
                    HStack(spacing: 7) { Image(systemName: "paperclip").font(.system(size: 12.5, weight: .medium)).foregroundStyle(.secondary); Text(a.archivo).lineLimit(1).truncationMode(.middle).foregroundStyle(falta ? .secondary : .primary) }.contentShape(.rect)
                }
                .buttonStyle(.plain).help(falta ? "No está en la carpeta" : "Abrir")
                if encima { BotonQuitar("Quitar el archivo") { k.quitarArchivo(ficha, p.id) }.transition(.ficha) }
            } else {
                Button { k.elegirArchivo(ficha, p.id) } label: { Text("Añadir").foregroundStyle(.tertiary).opacity(enTabla && !encima ? 0 : 1).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect) }.buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .frame(height: enTabla ? 34 : 32)
    }
}

/// Un texto, un número o un enlace. Se guarda al salir o con Intro.
private struct CampoDato: View {
    let k: Cuaderno
    let p: Propiedad
    let ficha: UUID
    let d: Dato?
    let enTabla: Bool
    @State private var texto = ""
    @State private var editando = false
    @State private var malo = 0
    @State private var encima = false
    @FocusState private var dentro: Bool
    private var guardado: String { p.tipo == .numero ? d?.valor.map(Dato.escribir) ?? "" : d?.escrito ?? "" }

    var body: some View {
        HStack(spacing: 8) {
            if p.tipo == .enlace, !editando, let u = Dato.enlace(guardado) {
                Button { NSWorkspace.shared.open(u) } label: { Text(Dato.corto(guardado)).foregroundStyle(.tint).lineLimit(1).truncationMode(.middle).contentShape(.rect) }.buttonStyle(.plain).help(u.absoluteString)
                if encima {
                    Button("Cambiar el enlace", systemImage: "pencil") { editando = true; trasPintar { trasPintar { dentro = true } } }.labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary).transition(.ficha)
                }
                Spacer(minLength: 0)
            } else {
                TextField(p.nombre, text: $texto, prompt: Text(enTabla ? "" : "Vacío").foregroundStyle(.tertiary)).textFieldStyle(.plain).labelsHidden().monospacedDigit().focused($dentro)
                    .onSubmit { dentro = false }
            }
        }
        .frame(maxWidth: .infinity, minHeight: enTabla ? 34 : 32, alignment: .leading).contentShape(.rect)
        .modifier(Temblor(veces: malo))
        .onHover { si in withAnimation(.vivo) { encima = si } }
        .onAppear { texto = guardado }
        .onChange(of: guardado) { if !dentro { texto = guardado } }
        .onChange(of: dentro) { if !dentro { guardar() } }
        .onDisappear { if dentro { guardar() } }
    }

    private func guardar() {
        editando = false
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t != guardado else { texto = guardado; return }
        if p.tipo == .numero {
            guard let n = Dato.leer(t) else {
                // Lo que no es un número no entra.
                if t.isEmpty { k.poner(ficha, p.id) { $0.numero = nil; $0.texto = nil } } else { texto = guardado; malo += 1 }
                return
            }
            k.poner(ficha, p.id) { $0.numero = n; $0.texto = nil }
            texto = Dato.escribir(n)
        } else { k.poner(ficha, p.id) { $0.texto = t.isEmpty ? nil : t; $0.numero = nil } }
    }
}

/// Los datos de una ficha, debajo de su título.
struct DatosFicha: View {
    let k: Cuaderno
    let base: Nota
    let n: Nota

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(base.base?.propiedades ?? []) { p in
                HStack(alignment: .top, spacing: 12) {
                    Ancla { k.abrirPanel(.propiedad(p.id), de: base.id, $0) } contenido: {
                        HStack(spacing: 10) {
                            Image(systemName: p.tipo.icono).font(.system(size: 13, weight: .medium)).frame(width: 17)
                            Text(p.nombre).font(.system(size: 14)).lineLimit(1)
                        }
                        .foregroundStyle(.secondary).frame(width: 156, height: 32, alignment: .leading)
                    }
                    ValorVista(k: k, base: base.id, p: p, ficha: n.id, d: n.datos[p.id]).font(.system(size: 15, weight: .medium))
                }
                .padding(.vertical, 3).transition(.opacity)
            }
            Ancla { k.abrirPanel(.nueva, de: base.id, $0) } contenido: {
                HStack(spacing: 10) { Image(systemName: "plus").font(.system(size: 13, weight: .medium)).frame(width: 17); Text("Añadir propiedad").font(.system(size: 14)) }.foregroundStyle(.secondary).frame(height: 36)
            }
            Rectangle().fill(.primary.opacity(0.09)).frame(height: 1).padding(.top, 10)
        }
    }
}
