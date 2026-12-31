import Nucleo
import SwiftUI

/// La portada y, encima, la página abierta, que crece desde su tarjeta.
struct NotasVista: View {
    let modelo: Modelo

    var body: some View {
        ZStack(alignment: .topLeading) {
            PortadaNotas(modelo: modelo)
            PaginaCapa(modelo: modelo)
        }
    }
}

private struct PortadaNotas: View {
    let modelo: Modelo
    private var k: Cuaderno { modelo.cuaderno }

    var body: some View {
        let resto = k.resto, hoy = k.muestra == .todas ? k.paraHoy : []
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Notas").font(.system(size: 28, weight: .bold)).tracking(-0.7)
                    Rueda(k.lista.count == 1 ? "1 página" : "\(k.lista.count) páginas").font(.system(size: 14)).foregroundStyle(.secondary)
                }
                Spacer()
                if !k.lista.isEmpty {
                    Segmentos(opciones: [(.todas, "Todas", 74), (.vinculadas, "Vinculadas", 98), (.sueltas, "Sueltas", 82)], elegido: Binding(get: { k.muestra }, set: { k.ver($0) })).transition(.ficha)
                }
            }
            .frame(height: 52).padding(.horizontal, 28).escalon(0)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if !hoy.isEmpty {
                        titulo("Para hoy")
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16, alignment: .top), count: 3), spacing: 16) {
                            ForEach(hoy) { h in TarjetaNota(cuaderno: k, h: h).transition(.ficha) }
                        }
                        .padding(.bottom, 22)
                        .transition(.opacity)
                    }
                    if !resto.isEmpty { titulo(k.muestra == .todas ? (hoy.isEmpty ? "Todas" : "Las demás") : k.muestra.rawValue) }
                    ForEach(resto) { n in FilaNota(cuaderno: k, n: n).transition(.opacity) }
                    if resto.isEmpty, hoy.isEmpty { vacio.transition(.opacity) }
                }
                .padding(.horizontal, 28).padding(.top, 6).padding(.bottom, 90)
            }
            .scrollIndicators(.never).escalon(1)
        }
        .padding(.top, 10)
        .opacity(k.pagina == nil ? 1 : 0)
        .animation(k.pagina == nil ? .easeOut(duration: 0.26).delay(0.09) : .easeOut(duration: 0.15), value: k.pagina == nil)
        .allowsHitTesting(k.pagina == nil).accessibilityHidden(k.pagina != nil)
    }

    private func titulo(_ t: String) -> some View { Text(t).font(.system(size: 15, weight: .semibold)).padding(.top, 6).padding(.bottom, 10).accessibilityAddTraits(.isHeader) }

    private var vacio: some View {
        VStack(spacing: 14) {
            Text(k.lista.isEmpty ? "Tu primera página" : k.muestra == .vinculadas ? "Ninguna está vinculada" : "Todas están vinculadas").font(.system(size: 20, weight: .bold))
            Text(k.lista.isEmpty ? "Escribe lo que necesites tener a mano y vincúlalo con tus eventos y recordatorios." : "Una página se vincula desde ella o desde un evento o un recordatorio.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 380)
            if k.lista.isEmpty { Button("Página nueva") { k.crear() }.buttonStyle(.principal) }
        }
        .frame(maxWidth: .infinity).padding(.top, 150)
    }
}

private struct TarjetaNota: View {
    let cuaderno: Cuaderno
    let h: Cuaderno.ParaHoy
    @State private var encima = false

    var body: some View {
        Button { cuaderno.abrir(h.id, desde: cuaderno.marcos[h.id]) } label: {
            VStack(alignment: .leading, spacing: 9) {
                Text(h.nota.nombre).font(.system(size: 18, weight: .semibold)).tracking(-0.23).lineLimit(1)
                Text(h.nota.extracto).font(.system(size: 13.5)).lineSpacing(4).foregroundStyle(.secondary).lineLimit(4).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                HStack(spacing: 7) {
                    Image(systemName: h.elemento.tipo == .recordatorio ? (h.elemento.hecho ? "checkmark.square" : "square") : "calendar").font(.system(size: 13, weight: .medium)).foregroundStyle(Color(h.elemento.coleccion.tinte))
                    Text(h.elemento.titulo + (h.elemento.sinHora ? "" : h.elemento.inicio.map { ", " + $0.hora } ?? "")).font(.system(size: 13)).lineLimit(1)
                }
            }
            .padding(18).frame(height: 176)
            .background(Color.tarjeta, in: .rect(cornerRadius: 20))
            .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.primary.opacity(0.06)) }
            .shadow(color: .black.opacity(encima ? 0.12 : 0.07), radius: encima ? 13 : 2, y: encima ? 10 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(.plain).offset(y: encima ? -3 : 0)
        .onHover { encima = $0 }.animation(.vivo, value: encima)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { cuaderno.marcos[h.id] = $0 }
        .contextMenu { AccionesNota(cuaderno: cuaderno, n: h.nota) }
    }
}

private struct FilaNota: View {
    let cuaderno: Cuaderno
    let n: Nota
    @State private var encima = false

    var body: some View {
        Button { cuaderno.abrir(n.id, desde: cuaderno.marcos[n.id]) } label: {
            HStack(spacing: 0) {
                Image(systemName: "doc.text").font(.system(size: 15, weight: .medium)).foregroundStyle(.secondary).frame(width: 30, alignment: .leading)
                Text(n.nombre).font(.system(size: 16, weight: .medium)).foregroundStyle(.primary).lineLimit(1)
                Spacer(minLength: 16)
                HStack(spacing: 7) {
                    if let v = cuaderno.vinculosVivos(n).first, case let x = cuaderno.visto(v) {
                        Image(systemName: x.icono).font(.system(size: 13, weight: .medium))
                        Text(x.texto).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.secondary).frame(width: 270)
                Text(fecha).foregroundStyle(.secondary).frame(width: 70, alignment: .trailing)
            }
            .font(.system(size: 13))
            .padding(.horizontal, 12).frame(height: 43)
            .background(Color.marca.opacity(encima ? 0.6 : 0), in: .rect(cornerRadius: 14)).contentShape(.rect)
        }
        .buttonStyle(.plain).padding(.horizontal, -12)
        .onHover { encima = $0 }.animation(.easeOut(duration: 0.16), value: encima)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { cuaderno.marcos[n.id] = $0 }
        .contextMenu { AccionesNota(cuaderno: cuaderno, n: n) }
    }

    private var fecha: String {
        let c = Calendar.current
        if c.isDateInToday(n.cambiada) { return "Hoy" }
        if c.isDateInYesterday(n.cambiada) { return "Ayer" }
        return n.cambiada.formatted(c.isDate(n.cambiada, equalTo: .now, toGranularity: .year) ? .dateTime.day().month(.abbreviated) : .dateTime.month(.abbreviated).year())
    }
}

/// La página se destapa desde la tarjeta mientras el título viaja a su sitio; al cerrarla vuelve a ella.
private struct PaginaCapa: View {
    let modelo: Modelo
    @State private var visto: UUID?
    @State private var desde: CGRect?
    @State private var abierta = false
    /// Las piezas de dentro.
    @State private var dentro = false
    @State private var apagada = false
    /// El título ya está en su sitio y se puede escribir en él.
    @State private var llegado = true
    @State private var marcoTitulo = CGRect.zero
    @State private var turno = 0
    @Environment(\.accessibilityReduceMotion) private var quieto
    private var k: Cuaderno { modelo.cuaderno }

    var body: some View {
        GeometryReader { g in
            let o = g.frame(in: .global).origin, todo = CGRect(origin: .zero, size: g.size)
            if let visto {
                let origen = desde?.offsetBy(dx: -o.x, dy: -o.y), r = abierta ? todo : origen ?? todo, radio = abierta || origen == nil ? 0.0 : 20
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: radio).fill(Color.fondo).shadow(color: .black.opacity(abierta ? 0 : 0.24), radius: 25, y: 16)
                        .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY).opacity(origen == nil ? 0 : 1)
                    ZStack {
                        PaginaVista(modelo: modelo, id: visto, dentro: dentro, tituloQuieto: llegado) { marcoTitulo = $0 }
                            .id(visto).transition(.asymmetric(insertion: .offset(x: 26).combined(with: .opacity), removal: .opacity.animation(.easeOut(duration: 0.12))))
                    }
                    .frame(width: g.size.width, height: g.size.height)
                    .offset(x: -r.minX, y: -r.minY)
                    .frame(width: r.width, height: r.height, alignment: .topLeading)
                    .clipShape(.rect(cornerRadius: radio))
                    .offset(x: r.minX, y: r.minY)
                    if !llegado, let desde { titulo(visto, desde, o) }
                }
                .offset(x: origen == nil && !abierta && !quieto ? 26 : 0)
                .opacity(apagada ? 0 : 1)
                .allowsHitTesting(abierta)
            }
        }
        .onChange(of: k.pagina?.id, initial: true) { _, id in if let id { abrir(id) } else { cerrar() } }
    }

    /// Un doble del título que sí se puede encoger.
    private func titulo(_ id: UUID, _ desde: CGRect, _ o: CGPoint) -> some View {
        let n = k.pagina?.id == id ? k.pagina : k.ultima, fila = desde.height < 100
        let a = CGPoint(x: desde.minX + (fila ? 30 : 18), y: desde.minY + (fila ? 11 : 16)), e = fila ? 0.4 : 0.45
        let m = marcoTitulo == .zero ? CGRect(x: a.x, y: a.y, width: PaginaVista.ancho, height: 48) : marcoTitulo
        return Text(n?.nombre ?? "").font(.system(size: 40, weight: .bold)).tracking(-1.2).lineSpacing(1).lineLimit(abierta ? 3 : 1)
            .foregroundStyle(n?.titulo.isEmpty == false ? .primary : .tertiary)
            .frame(width: m.width, height: m.height, alignment: .topLeading)
            .scaleEffect(abierta ? 1 : e, anchor: .topLeading)
            .offset(x: (abierta ? m.minX : a.x) - o.x, y: (abierta ? m.minY : a.y) - o.y)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    private func abrir(_ id: UUID) {
        turno += 1
        // De una página a otra: la nueva entra en el sitio de la anterior.
        if visto != nil, abierta {
            apagada = false; dentro = true; llegado = true; desde = nil
            withAnimation(quieto ? .easeOut(duration: 0.14) : .suave) { visto = id }
            return
        }
        let este = turno
        sinAnimar { visto = id; desde = quieto ? nil : k.origen; abierta = false; dentro = false; apagada = true; llegado = desde == nil; marcoTitulo = .zero }
        trasPintar {
            guard turno == este else { return }
            withAnimation(.easeOut(duration: 0.1)) { apagada = false }
            dentro = true
            withAnimation(desde == nil ? .suave : .amplio) { abierta = true } completion: { if turno == este { sinAnimar { llegado = true } } }
        }
    }

    private func cerrar() {
        guard let v = visto else { return }
        turno += 1
        let este = turno
        NSApp.keyWindow?.makeFirstResponder(nil)
        // Vuelve a donde esté ahora su tarjeta, si se ve.
        let zona = modelo.zona, m = k.nota(v) == nil ? nil : k.marcos[v].flatMap { zona.contains(CGPoint(x: $0.midX, y: $0.midY)) ? $0 : nil }
        guard let m, !quieto else {
            sinAnimar { desde = nil }
            withAnimation(.easeOut(duration: 0.17)) { abierta = false; apagada = true } completion: { if turno == este { visto = nil; dentro = false } }
            return
        }
        sinAnimar { desde = m; llegado = false }
        dentro = false
        trasPintar {
            guard turno == este else { return }
            withAnimation(.suave) { abierta = false }
            withAnimation(.easeOut(duration: 0.14).delay(0.3)) { apagada = true } completion: { if turno == este { visto = nil; llegado = true } }
        }
    }

    private func sinAnimar(_ f: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, f)
    }
}
