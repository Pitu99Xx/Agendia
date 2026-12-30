import Nucleo
import SwiftUI

/// A la izquierda, los recordatorios por lista o por fecha; a la derecha, lo elegido.
struct RecordatoriosVista: View {
    let modelo: Modelo

    var body: some View {
        let r = modelo.recordatorios
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                cabecera(r).padding(.horizontal, 28).escalon(0)
                ListaVista(modelo: modelo).escalon(1)
            }
            .overlay(alignment: .bottom) {
                VStack(spacing: 10) {
                    AvisoVista(aviso: r.aviso, deshacer: r.deshacer)
                    BarraCrear(recordatorios: r).frame(maxWidth: 430)
                }
                .padding(.horizontal, 28).padding(.bottom, 18).escalon(4)
            }
            if let e = r.edicion {
                DetalleVista(modelo: modelo, e: e)
                    .frame(width: 296)
                    .background(Color.panel, in: .rect(cornerRadius: 24))
                    .padding(.trailing, 12).padding(.bottom, 12)
                    .transition(.offset(x: 40).combined(with: .opacity))
                    .escalon(2)
            }
        }
        .padding(.top, 10)
        // Los textos cambian de golpe: fundirlos letra a letra cuesta un redibujado por fotograma y ya se mueven sus filas.
        .contentTransition(.identity)
    }

    private func cabecera(_ r: Recordatorios) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Rueda(r.listaActual?.nombre ?? "Recordatorios").font(.system(size: 28, weight: .bold)).tracking(-0.7)
                Rueda(r.total == 1 ? "1 pendiente" : "\(r.total) pendientes").font(.system(size: 14)).foregroundStyle(.secondary)
            }
            Spacer()
            Segmentos(opciones: [(.lista, "Por lista", 86), (.fecha, "Por fecha", 90)], elegido: Binding(get: { r.orden }, set: { r.ver($0) }))
        }
        .frame(height: 52)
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
                if let l = r.lineas.first(where: { $0.id == r.seleccion }) {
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
        .safeAreaPadding(.bottom, 74)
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
        case .elemento(let e):
            let s = r.subtareas(e)
            RecordatorioFila(e: e, detalle: detalle(e, s), elegido: r.seleccion == e.id, elegir: { r.elegir(e.id) }, completar: { modelo.completar(e) })
                .equatable()
                .contextMenu { menu(e, r) }
        case .pie:
            VStack(alignment: .leading, spacing: 0) {
                if vacia, r.cargado {
                    Text("Nada pendiente. Escribe abajo para añadir el primero.").font(.system(size: 15)).foregroundStyle(.secondary).fixedSize()
                } else if r.cargado {
                    Button(r.conAntiguos ? "Ocultar completados" : "Ver completados") { r.alternarAntiguos() }
                        .buttonStyle(.plain).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 28)
        }
    }

    private func detalle(_ e: Elemento, _ s: [Subtarea]) -> String {
        let cuenta = s.isEmpty ? nil : "\(s.count(where: \.hecha)) de \(s.count)"
        let cuando = e.inicio.map { Cuando.texto($0, conHora: !e.sinHora, ahora: .now) }
        return [cuenta, cuando].compactMap { $0 }.joined(separator: " · ")
    }

    @ViewBuilder private func menu(_ e: Elemento, _ r: Recordatorios) -> some View {
        let cal = Calendar.current, hoy = cal.startOfDay(for: .now)
        Button(e.hecho ? "Marcar como pendiente" : "Completar") { modelo.completar(e) }
        Divider()
        ForEach([("Hoy", 0), ("Mañana", 1), ("Dentro de una semana", 7)], id: \.1) { nombre, n in
            Button(nombre) { cambiar(e, r) { $0.pasar(al: cal.date(byAdding: .day, value: n, to: hoy)!) } }
        }
        if e.inicio != nil { Button("Quitar la fecha") { cambiar(e, r) { $0.pasar(al: nil) } } }
        Divider()
        Menu("Lista") { ForEach(r.listas.filter(\.editable)) { l in Button(l.nombre) { cambiar(e, r) { $0.coleccion = l } }.disabled(l.id == e.coleccion.id) } }
        Menu("Prioridad") { ForEach(Prioridad.allCases, id: \.self) { p in Button(p.nombre) { cambiar(e, r) { $0.prioridad = p } }.disabled(p == e.prioridad) } }
        Divider()
        Button("Eliminar", role: .destructive) { r.eliminar(e) }
    }

    private func cambiar(_ e: Elemento, _ r: Recordatorios, _ cambio: (inout Elemento) -> Void) { r.elegir(e.id); r.editar(cambio); r.guardarYa() }
}

/// Un clic elige; la casilla completa.
private struct RecordatorioFila: View, Equatable {
    let e: Elemento
    let detalle: String
    let elegido: Bool
    let elegir: () -> Void
    let completar: () -> Void
    @State private var encima = false

    nonisolated static func == (a: Self, b: Self) -> Bool { a.e == b.e && a.detalle == b.detalle && a.elegido == b.elegido }

    var body: some View {
        HStack(spacing: 6) {
            Casilla(e, accion: completar).padding(.leading, -5)
            if e.prioridad != .ninguna {
                Text(String(repeating: "!", count: e.prioridad.rawValue)).font(.system(size: 14, weight: .bold)).foregroundStyle(Color(e.coleccion.tinte))
                    .accessibilityLabel("Prioridad \(e.prioridad.nombre.lowercased())").transition(.scale.combined(with: .opacity))
            }
            Text(e.titulo).font(.system(size: 15.5, weight: .medium)).lineLimit(1).tachado(e.hecho)
            Spacer(minLength: 12)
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

/// Escribir y pulsar Intro: el recordatorio nace en la lista que se está viendo.
private struct BarraCrear: View {
    let recordatorios: Recordatorios
    @State private var texto = ""
    @FocusState private var dentro: Bool

    var body: some View {
        let lleno = !texto.trimmingCharacters(in: .whitespaces).isEmpty
        HStack(spacing: 10) {
            TextField("Recordatorio nuevo", text: $texto, prompt: Text(recordatorios.destino.map { "Recordatorio nuevo en \($0.nombre)" } ?? "Recordatorio nuevo"))
                .textFieldStyle(.plain).font(.system(size: 15)).focused($dentro).onSubmit(crear)
            Button { lleno ? crear() : (dentro = true) } label: {
                Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 38, height: 38).background(Color.accentColor, in: .circle).contentShape(.circle)
            }
            .buttonStyle(Hundido()).accessibilityLabel(lleno ? "Crear" : "Escribir un recordatorio").help("⌘N")
        }
        .padding(.leading, 20).padding(.trailing, 6).frame(height: 50)
        .glassEffect(.regular, in: .capsule)
        .shadow(color: .black.opacity(0.1), radius: 14, y: 8)
        .contentShape(.capsule).onTapGesture { dentro = true }
        .onChange(of: recordatorios.pideNuevo) { trasPintar { dentro = true } }
    }

    private func crear() {
        recordatorios.crear(texto)
        texto = ""
        trasPintar { dentro = true }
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
