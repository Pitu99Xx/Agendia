import Nucleo
import SwiftUI

/// A la izquierda, los recordatorios por lista o por fecha; a la derecha, lo elegido.
struct RecordatoriosVista: View {
    let modelo: Modelo

    /// Está abierto el panel del aviso.
    @State private var avisando = false

    var body: some View {
        let r = modelo.recordatorios
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                cabecera(r).padding(.horizontal, 28).escalon(0)
                if r.etiquetasVistas != nil, r.borrador == nil { EtiquetasFiltro(recordatorios: r).padding(.horizontal, 28).padding(.top, 6).transition(.fila) }
                ListaVista(modelo: modelo).escalon(1)
            }
            .overlay(alignment: .bottom) { AvisoVista(aviso: r.aviso, deshacer: r.deshacer).padding(.horizontal, 28).padding(.bottom, 78) }
            if let f = r.borrador {
                panel { FiltroPanel(recordatorios: r, f: f).id(f.id) }
            } else if let e = r.edicion {
                panel { DetalleVista(modelo: modelo, e: e, avisando: $avisando) }
            }
        }
        .overlay(alignment: .topTrailing) {
            if avisando, let e = r.edicion, r.borrador == nil {
                ZStack(alignment: .topTrailing) {
                    Color.clear.contentShape(.rect).onTapGesture { cerrarAviso() }.padding(.trailing, 308).accessibilityHidden(true)
                    AvisoPanel(recordatorios: r, e: e).padding(.trailing, 320).padding(.top, 62).padding(.bottom, 12)
                        .transition(.scale(scale: 0.86, anchor: .topTrailing).combined(with: .offset(x: 26)).combined(with: .opacity))
                }
            }
        }
        .padding(.top, 10)
        .onChange(of: r.seleccion) { cerrarAviso() }
        .onChange(of: r.cierra) { cerrarAviso() }
        .onChange(of: modelo.seccion) { cerrarAviso() }
        // Los textos cambian de golpe: fundirlos letra a letra cuesta un redibujado por fotograma y ya se mueven sus filas.
        .contentTransition(.identity)
    }

    private func cerrarAviso() { if avisando { withAnimation(.suave) { avisando = false } } }

    private func panel<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        v().frame(width: 296)
            .background(Color.panel, in: .rect(cornerRadius: 24))
            .padding(.trailing, 12).padding(.bottom, 12)
            .transition(.offset(x: 40).combined(with: .opacity))
            .escalon(2)
    }

    private func cabecera(_ r: Recordatorios) -> some View {
        HStack(alignment: .center, spacing: 12) {
            if let f = r.filtro {
                Image.inteligente.font(.system(size: 24, weight: .semibold)).foregroundStyle(Color(f.tinte)).transition(.ficha)
            }
            VStack(alignment: .leading, spacing: 1) {
                Rueda(titulo(r)).font(.system(size: 28, weight: .bold)).tracking(-0.7).lineLimit(1)
                Rueda(cuenta(r)).font(.system(size: 14)).foregroundStyle(.secondary)
            }
            .contextMenu { if let f = r.filtro, r.borrador == nil { Button("Cambiar") { r.editar(filtro: f) }; Button("Eliminar", role: .destructive) { r.eliminar(f) } } }
            Spacer()
            if let f = r.filtro, r.borrador == nil {
                Button { r.editar(filtro: f) } label: {
                    Text("Editar").font(.system(size: 13, weight: .semibold)).padding(.horizontal, 14).frame(height: 36).contentShape(.capsule)
                }
                .buttonStyle(.plain).glassEffect(.regular, in: .capsule).transition(.ficha)
            }
            Segmentos(opciones: [(.lista, r.lista == nil ? "Por lista" : "Secciones", 86), (.fecha, "Por fecha", 90)], elegido: Binding(get: { r.orden }, set: { r.ver($0) }))
        }
        .frame(height: 52)
    }

    private func titulo(_ r: Recordatorios) -> String {
        if let f = r.filtro { return f.nombre.isEmpty ? "Lista inteligente" : f.nombre }
        return r.etiquetasVistas == nil ? r.listaActual?.nombre ?? "Recordatorios" : "Etiquetas"
    }

    private func cuenta(_ r: Recordatorios) -> String {
        let n = r.total
        if let f = r.filtro { return f.vacio ? "Activa al menos una condición" : n == 1 ? "1 recordatorio" : "\(n) recordatorios" }
        if let t = r.etiquetasVistas { return (n == 1 ? "1 recordatorio" : "\(n) recordatorios") + (t.count > 1 ? " con todas estas etiquetas" : " con esta etiqueta") }
        let s = r.secciones.count
        return (n == 1 ? "1 pendiente" : "\(n) pendientes") + (s == 0 ? "" : s == 1 ? " en 1 sección" : " en \(s) secciones")
    }
}

/// Cada línea sabe su sitio y solo existen las que están a la vista: al cambiar de lista o de orden se mueven sin volver a medir nada.
private struct ListaVista: View {
    /// Por dónde va. No se observa: cambia en cada fotograma al desplazarse.
    private final class Hueco { var arriba = 0.0, abajo = 800.0 }
    private static let paso = 240.0

    let modelo: Modelo
    @State private var hueco = Hueco()
    @State private var tramo = 0...4
    @State private var posicion = ScrollPosition(edge: .top)

    var body: some View {
        let r = modelo.recordatorios, vacia = r.lineas.count <= 1
        let desde = Double(tramo.lowerBound - 1) * Self.paso, hasta = Double(tramo.upperBound + 2) * Self.paso
        ScrollView {
            ZStack(alignment: .top) {
                if r.borrador == nil, let l = r.lineas.first(where: { $0.id == r.seleccion }) {
                    RoundedRectangle(cornerRadius: 14).fill(Color.marca.opacity(0.65)).frame(height: l.alto).padding(.horizontal, 16)
                        .offset(y: l.y).transition(.opacity)
                }
                ForEach(r.lineas.filter { $0.y + $0.alto > desde && $0.y < hasta }) { l in
                    linea(l, r, vacia).frame(height: l.alto).offset(y: l.y).transition(.offset(y: 10).combined(with: .opacity))
                }
            }
            .frame(maxWidth: .infinity).frame(height: r.lineas.last.map { $0.y + $0.alto } ?? 0, alignment: .top)
        }
        .scrollIndicators(.never)
        .safeAreaPadding(.bottom, 78)
        .scrollPosition($posicion)
        .onScrollGeometryChange(for: ClosedRange<Int>.self) { [hueco] g in
            let a = g.contentOffset.y + g.contentInsets.top, b = max(a, g.contentOffset.y + g.containerSize.height - g.contentInsets.bottom)
            MainActor.assumeIsolated { hueco.arriba = a; hueco.abajo = b }
            return Int((a / Self.paso).rounded(.down))...Int((b / Self.paso).rounded(.down))
        } action: { _, nuevo in tramo = nuevo }
        .onChange(of: r.seleccion) { ensenar(r) }
    }

    /// Se desplaza lo justo para que se vea lo elegido, con su título si es el primero.
    private func ensenar(_ r: Recordatorios) {
        guard let i = r.lineas.firstIndex(where: { $0.id == r.seleccion }) else { return }
        let l = r.lineas[i], arriba = i > 0 && r.lineas[i - 1].elemento == nil ? r.lineas[i - 1].y : l.y, abajo = l.y + l.alto
        guard arriba < hueco.arriba || abajo > hueco.abajo else { return }
        withAnimation(.vivo) { posicion.scrollTo(y: arriba < hueco.arriba ? arriba : abajo - (hueco.abajo - hueco.arriba)) }
    }

    @ViewBuilder private func linea(_ l: Recordatorios.Linea, _ r: Recordatorios, _ vacia: Bool) -> some View {
        switch l.cosa {
        case .titulo(let t, let tinte):
            HStack(spacing: 11) {
                if let tinte { Circle().fill(Color(tinte)).frame(width: 9, height: 9).padding(.leading, 6) }
                Text(t).font(.system(size: 14, weight: .semibold))
                Spacer(minLength: 0)
            }
            .padding(.top, 10).padding(.horizontal, 28)
            .accessibilityAddTraits(.isHeader)
        case .seccion(let s, let n):
            SeccionFila(recordatorios: r, s: s, pendientes: n)
        case .elemento(let e):
            let a = r.anexo(e)
            RecordatorioFila(e: e, detalle: detalle(e, a?.subtareas ?? []), etiquetas: a?.etiquetas ?? [], suena: a?.alarma == true && !e.avisos.isEmpty, elegido: r.seleccion == e.id && r.borrador == nil, elegir: { r.elegir(e.id) }, completar: { modelo.completar(e) })
                .equatable()
                .nace(e.id)
                .contextMenu { menu(e, r) }
        case .pie:
            HStack(spacing: 18) {
                if vacia, r.cargado {
                    Text(r.filtro != nil ? "Nada cumple estas condiciones." : "Nada pendiente. Pulsa el «+» para añadir el primero.").font(.system(size: 15)).foregroundStyle(.secondary).fixedSize()
                }
                if r.cargado, r.listaActual?.editable == true, r.borrador == nil {
                    Button { r.nuevaSeccion() } label: { Label("Nueva sección", systemImage: "plus") }.buttonStyle(.plain)
                }
                if !vacia, r.cargado, r.borrador == nil {
                    Button(r.conAntiguos ? "Ocultar completados" : "Ver completados") { r.alternarAntiguos() }.buttonStyle(.plain)
                }
            }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28)
        }
    }

    private func detalle(_ e: Elemento, _ s: [Subtarea]) -> String {
        let cuenta = s.isEmpty ? nil : "\(s.count(where: \.hecha)) de \(s.count)"
        let cuando = e.inicio.map { Cuando.texto($0, conHora: !e.sinHora, ahora: .now) }
        return [cuenta, e.avisoLugar?.texto, cuando].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder private func menu(_ e: Elemento, _ r: Recordatorios) -> some View {
        let cal = Calendar.current, hoy = cal.startOfDay(for: .now)
        Button(e.hecho ? "Marcar como pendiente" : "Completar") { modelo.completar(e) }
        Divider()
        ForEach([("Hoy", 0), ("Mañana", 1), ("Dentro de una semana", 7)], id: \.1) { nombre, n in
            Button(nombre) { cambiar(e, r) { $0.pasar(al: cal.date(byAdding: .day, value: n, to: hoy)!) } }
        }
        if e.inicio != nil { Button("Quitar la fecha") { cambiar(e, r) { $0.pasar(al: nil) } } }
        if !e.hecho { MenuPosponer(recordatorios: r, e: e, conDias: false) }
        Divider()
        Menu("Lista") { ForEach(r.listas.filter(\.editable)) { l in Button(l.nombre) { cambiar(e, r) { $0.coleccion = l } }.disabled(l.id == e.coleccion.id) } }
        if case let s = r.apartados(de: e.coleccion), !s.isEmpty {
            Menu("Sección") {
                Button("Ninguna") { r.poner(e, en: nil) }
                ForEach(s) { x in Button(x.nombre) { r.poner(e, en: x) } }
            }
        }
        if !r.conocidas.isEmpty {
            Menu("Etiquetas") { ForEach(r.conocidas, id: \.self) { t in Toggle(t, isOn: Binding(get: { r.etiquetas(e).contains(t) }, set: { _ in r.alternar(t, en: e) })) } }
        }
        Menu("Prioridad") { ForEach(Prioridad.allCases, id: \.self) { p in Button(p.nombre) { cambiar(e, r) { $0.prioridad = p } }.disabled(p == e.prioridad) } }
        Divider()
        if e.convertible { Button("Convertir en evento") { modelo.convertir(e) } }
        Button("Eliminar", role: .destructive) { r.eliminar(e) }
    }

    private func cambiar(_ e: Elemento, _ r: Recordatorios, _ cambio: (inout Elemento) -> Void) { r.elegir(e.id); r.editar(cambio); r.guardarYa() }
}

/// Un clic elige; la casilla completa.
private struct RecordatorioFila: View, Equatable {
    let e: Elemento
    let detalle: String
    let etiquetas: [String]
    let suena: Bool
    let elegido: Bool
    let elegir: () -> Void
    let completar: () -> Void
    @State private var encima = false

    nonisolated static func == (a: Self, b: Self) -> Bool { a.e == b.e && a.detalle == b.detalle && a.etiquetas == b.etiquetas && a.suena == b.suena && a.elegido == b.elegido }

    var body: some View {
        HStack(spacing: 6) {
            Casilla(e, accion: completar).padding(.leading, -5)
            if e.prioridad != .ninguna {
                Text(String(repeating: "!", count: e.prioridad.rawValue)).font(.system(size: 14, weight: .bold)).foregroundStyle(Color(e.coleccion.tinte))
                    .accessibilityLabel("Prioridad \(e.prioridad.nombre.lowercased())").transition(.scale.combined(with: .opacity))
            }
            Text(e.titulo).font(.system(size: 15.5, weight: .medium)).lineLimit(1).tachado(e.hecho).layoutPriority(1)
            HStack(spacing: 5) {
                ForEach(etiquetas.prefix(3), id: \.self) { t in
                    Text(t).font(.system(size: 12, weight: .medium)).lineLimit(1).foregroundStyle(.secondary)
                        .padding(.horizontal, 8).frame(height: 20).background(Color.marca.opacity(0.8), in: .capsule).transition(.ficha)
                }
                if etiquetas.count > 3 { Text("+\(etiquetas.count - 3)").font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary) }
            }
            .padding(.leading, 4).accessibilityElement(children: .combine)
            Spacer(minLength: 12)
            if suena { Image(systemName: "alarm").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).accessibilityLabel("Suena") }
            if e.repeticion.ritmo != .nunca { Image(systemName: "repeat").font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary).accessibilityLabel("Se repite") }
            Text(detalle).font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 28)
        .frame(maxHeight: .infinity)
        .background { RoundedRectangle(cornerRadius: 14).fill(Color.marca.opacity(encima && !elegido ? 0.4 : 0)).padding(.horizontal, 16) }
        .contentShape(.rect)
        .onTapGesture(perform: elegir).onHover { encima = $0 }
        .animation(.easeOut(duration: 0.15), value: encima)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(elegido ? .isSelected : [])
        .accessibilityAction(.default, elegir)
    }
}

extension Elemento {
    /// Cambiar de día conserva la hora. Sin día no hay hora, avisos ni repetición.
    mutating func pasar(al dia: Date?, _ cal: Calendar = .current) {
        guard let dia else {
            inicio = nil; sinHora = true; avisos = []; repeticion = Repeticion()
            return
        }
        let h = inicio.map { cal.dateComponents([.hour, .minute], from: $0) }
        inicio = sinHora ? cal.startOfDay(for: dia) : cal.date(bySettingHour: h?.hour ?? 9, minute: h?.minute ?? 0, second: 0, of: dia)
        if inicio == nil { sinHora = true }
    }

    /// Al ponerle hora, avisa a la hora.
    mutating func poner(hora si: Bool, _ cal: Calendar = .current) {
        guard let dia = inicio, si == sinHora else { return }
        sinHora = !si
        avisos = si ? [0] : []
        guard si else { inicio = cal.startOfDay(for: dia); return }
        let siguiente = cal.component(.hour, from: .now) + 1
        inicio = cal.date(bySettingHour: cal.isDateInToday(dia) && siguiente < 24 ? siguiente : 9, minute: 0, second: 0, of: dia)
    }
}
