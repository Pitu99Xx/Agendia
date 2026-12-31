import Nucleo
import SwiftUI

/// Se escribe «Revisar informes mañana a las 17» y la app entiende el resto. Lo entendido se señala y sale debajo.
struct CrearVista: View {
    let modelo: Modelo
    @State private var texto: String
    @State private var tipo: Elemento.Tipo
    @State private var elegida: [Elemento.Tipo: Coleccion] = [:]
    @State private var eligiendo = false
    @State private var lugar = ""
    @State private var notas = ""
    /// Sin tocarlo, el que toca según lo escrito.
    @State private var aviso: Int??
    @State private var alarma = false
    /// Un evento sin hora puede ocupar todo el día; un recordatorio sin día puede ser para hoy.
    @State private var otra = false
    @State private var fallo: String?
    @State private var temblor = 0
    @State private var creando = false
    @FocusState private var dentro: Bool

    init(modelo: Modelo, texto: String) {
        self.modelo = modelo
        _texto = State(initialValue: texto)
        _tipo = State(initialValue: modelo.seccion == .recordatorios ? .recordatorio : .evento)
        _otra = State(initialValue: false)
    }

    var body: some View {
        let f = Frase(texto, colecciones: colecciones), p = propuesta(f)
        VStack(alignment: .leading, spacing: 0) {
            Segmentos(opciones: [(.evento, "Evento", 257), (.recordatorio, "Recordatorio", 257)], elegido: $tipo, plano: true, alto: 34)
                .aparece(0, espera: 0.08, escalon: 0.032, desde: Self.abajo).padding(.bottom, 16)
            campo(f).modifier(Temblor(veces: temblor)).aparece(1, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            fichas(f, p).frame(minHeight: 32, alignment: .topLeading).padding(.top, 10).padding(.bottom, 8).aparece(2, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            VStack(spacing: 7) { filas(f, p); NotasCaja(texto: $notas) }.aparece(3, espera: 0.08, escalon: 0.032, desde: Self.abajo)
            if let fallo { Text(fallo).font(.system(size: 13)).foregroundStyle(.red).padding(.top, 10).padding(.horizontal, 6).transition(.fila) }
            HStack(spacing: 8) {
                Spacer()
                Button("Cancelar") { modelo.cerrarComando() }.buttonStyle(.accion)
                Button { crear() } label: { Rueda(tipo == .evento ? "Crear evento" : "Crear recordatorio") }.buttonStyle(.principal).opacity(f.titulo.isEmpty ? 0.45 : 1)
            }
            .padding(.top, 14).aparece(4, espera: 0.08, escalon: 0.032, desde: Self.abajo)
        }
        .padding(20)
        .animation(.suave, value: tipo)
        .animation(.vivo, value: f)
        .animation(.vivo, value: otra)
        .animation(.suave, value: fallo)
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: tipo) { eligiendo = false; aviso = nil; otra = false }
        .onChange(of: texto) { fallo = nil }
    }

    private static let abajo = CGSize(width: 0, height: 12)

    // MARK: Lo que saldría

    private struct Propuesta { var e: Elemento?; var coleccion: Coleccion?; var supuesto: String?; var cambia = false }

    private var colecciones: [Coleccion] { tipo == .evento ? modelo.agenda.editables : modelo.recordatorios.listas.filter(\.editable) }

    /// Rellena lo que no se ha dicho: un evento necesita día y hora; un recordatorio, no.
    private func propuesta(_ f: Frase) -> Propuesta {
        let cal = Calendar.current, ahora = Date.now, hoy = cal.startOfDay(for: ahora)
        let c = elegida[tipo] ?? f.coleccion ?? (tipo == .evento ? modelo.agenda.calendarioPropuesto : modelo.recordatorios.destino)
        guard let c else { return Propuesta() }
        var e = Elemento(id: "", tipo: tipo, titulo: f.titulo, coleccion: c)
        e.prioridad = f.prioridad
        var p = Propuesta(coleccion: c)
        // Una hora que ya ha pasado es la de mañana.
        let paso = f.inicio(cal, siNoHayDia: hoy).map { $0 < ahora } ?? false
        let dia = f.dia ?? (f.empieza != nil && paso ? cal.date(byAdding: .day, value: 1, to: hoy)! : hoy)
        func poner(_ m: Int) -> Date { cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: dia) ?? dia }
        if tipo == .evento {
            p.cambia = f.empieza == nil
            if f.empieza == nil, otra {
                e.sinHora = true; e.inicio = dia; e.fin = dia
            } else {
                let sola = cal.isDateInToday(dia) ? min(max(660, (cal.component(.hour, from: ahora) + 1) * 60), 1380) : 660, a = f.empieza ?? sola
                e.inicio = poner(a); e.fin = poner(f.termina ?? min(a + 60, 1439)); e.zona = TimeZone.current.identifier
            }
            let texto = [f.dia == nil ? nombre(dia) : nil, f.empieza != nil ? nil : otra ? "Todo el día" : "\(e.inicio!.hora) – \(e.fin!.hora)"].compactMap { $0 }
            p.supuesto = texto.isEmpty ? nil : texto.joined(separator: ", ")
            e.lugar = lugar.trimmingCharacters(in: .whitespaces).isEmpty ? nil : lugar.trimmingCharacters(in: .whitespaces)
        } else {
            // En Hoy, lo que se apunta es para hoy si no se dice otra cosa.
            let sinDia = f.dia == nil && f.empieza == nil && f.ritmo == .nunca, paraHoy = (modelo.seccion == .hoy) != otra
            e.sinHora = f.empieza == nil
            e.inicio = sinDia && !paraHoy ? nil : f.empieza.map(poner) ?? dia
            p.cambia = sinDia
            p.supuesto = f.dia != nil ? nil : sinDia ? (paraHoy ? "Hoy" : "Sin fecha") : nombre(dia)
        }
        // En un recordatorio todo va a las notas: Recordatorios no enseña el campo URL de otras apps.
        if tipo == .evento { (e.notas, e.enlace) = Notas.separar(notas, antes: nil) } else { e.notas = notas.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notas }
        e.repeticion = Repeticion(f.ritmo)
        e.avisos = [avisoDe(e)].compactMap { $0 }
        p.e = e
        return p
    }

    private func avisoDe(_ e: Elemento) -> Int? {
        if let aviso { return aviso }
        guard e.inicio != nil else { return nil }
        if tipo == .evento { return e.sinHora ? nil : 10 }
        return e.sinHora ? nil : 0
    }

    private func nombre(_ d: Date) -> String { Cuando.texto(d, conHora: false, ahora: .now) }

    // MARK: Piezas

    /// El texto se escribe en un campo normal; las marcas van dibujadas detrás, con las mismas letras invisibles.
    private func campo(_ f: Frase) -> some View {
        let letra = Font.system(size: 22, weight: .bold)
        return TextField("Qué y cuándo", text: $texto, prompt: Text("Escribe qué y cuándo").foregroundStyle(.tertiary), axis: .vertical)
            .textFieldStyle(.plain).font(letra).lineLimit(1...4).focused($dentro)
            .onSubmit(crear)
            .background(alignment: .topLeading) {
                marcado(f).font(letra).textRenderer(Senalador()).frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true).accessibilityHidden(true)
            }
            .padding(.horizontal, 6)
    }

    private func marcado(_ f: Frase) -> Text {
        let t = texto as NSString
        var salida = Text(verbatim: ""), p = 0
        for m in f.marcas where m.upperBound <= t.length {
            salida = Text("\(salida)\(Text(verbatim: t.substring(with: NSRange(location: p, length: m.lowerBound - p))))\(Text(verbatim: t.substring(with: NSRange(m))).customAttribute(Senal()))")
            p = m.upperBound
        }
        return Text("\(salida)\(Text(verbatim: t.substring(from: p)))")
    }

    private func fichas(_ f: Frase, _ p: Propuesta) -> some View {
        Flujo(hueco: 8) {
            if texto.isEmpty {
                ForEach(["Revisar informes mañana a las 17", "Comprar pan el viernes"], id: \.self) { t in
                    Button { texto = t; dentro = true } label: { gris(t) }.buttonStyle(.plain).transition(.ficha)
                }
            } else {
                if let d = f.dia { ficha("calendar", nombre(d)) }
                if let a = f.empieza { ficha("clock", tipo == .evento ? "\(reloj(a)) – \(reloj(f.termina ?? min(a + 60, 1439)))" : reloj(a)) }
                if f.ritmo != .nunca { ficha("repeat", f.ritmo.nombre) }
                if elegida[tipo] == nil, let c = f.coleccion { ficha("list.bullet", c.nombreVisible) }
                if tipo == .recordatorio {
                    if f.prioridad != .ninguna { ficha("flag", f.prioridad.nombre) }
                    ForEach(f.etiquetas, id: \.self) { ficha("tag", $0) }
                }
                if let s = p.supuesto {
                    Button { otra.toggle() } label: { gris(s, cambia: p.cambia) }.buttonStyle(.plain).disabled(!p.cambia).transition(.ficha)
                        .help(p.cambia ? "Pulsa para cambiarlo, o escríbelo" : "Es lo que se entiende si no dices otra cosa")
                }
            }
        }
    }

    private func reloj(_ m: Int) -> String { String(format: "%d:%02d", m / 60, m % 60) }

    private func ficha(_ icono: String, _ t: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icono).font(.system(size: 12, weight: .semibold))
            Rueda(t)
        }
        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.tint).lineLimit(1)
        .padding(.leading, 10).padding(.trailing, 13).frame(height: 32)
        .background(Color.ficha, in: .capsule)
        .transition(.ficha)
    }

    private func gris(_ t: String, cambia: Bool = false) -> some View {
        HStack(spacing: 6) {
            Rueda(t)
            if cambia { Image(systemName: "arrow.left.arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary) }
        }
        .font(.system(size: 14, weight: .medium)).lineLimit(1)
        .padding(.horizontal, 13).frame(height: 32).background(Color.marca, in: .capsule).contentShape(.capsule)
    }

    @ViewBuilder private func filas(_ f: Frase, _ p: Propuesta) -> some View {
        if tipo == .evento {
            if let c = p.coleccion {
                Fila("calendar", "Calendario", abierta: eligiendo, pulsar: { withAnimation(.suave) { eligiendo.toggle() } }) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(eligiendo ? 180 : 0))
                } debajo: {
                    EligeCalendario(agenda: modelo.agenda, elegido: c) { x in
                        elegida[.evento] = x
                        withAnimation(.suave) { eligiendo = false }
                        dentro = true
                    }
                }
                .con(c)
            } else {
                Text("No hay ningún calendario en el que se pueda escribir.").foregroundStyle(.secondary)
            }
            Fila("mappin.and.ellipse", "Lugar") {
                TextField("Lugar", text: $lugar, prompt: Text(verbatim: "")).textFieldStyle(.plain).multilineTextAlignment(.trailing).onSubmit(crear)
                    .overlay(alignment: .trailing) { if lugar.isEmpty { Text("Añadir").foregroundStyle(.secondary).allowsHitTesting(false).accessibilityHidden(true) } }
            }
            filaAviso(p)
        } else {
            if let c = p.coleccion {
                Fila("list.bullet", "Lista", menu: {
                    Picker("Lista", selection: Binding(get: { c }, set: { elegida[.recordatorio] = $0 })) { ForEach(colecciones) { Text($0.nombre).tag($0) } }.pickerStyle(.inline).labelsHidden()
                }) {
                    HStack(spacing: 7) {
                        Circle().fill(Color(c.tinte)).frame(width: 9, height: 9)
                        Text(c.nombre).lineLimit(1)
                    }
                }
            } else {
                Text("Primero crea una lista, con el «+» de la barra lateral.").foregroundStyle(.secondary)
            }
            filaAviso(p)
            if p.e?.avisos.isEmpty == false {
                Fila("alarm", "Que suene hasta pararlo") {
                    Toggle("Que suene hasta pararlo", isOn: $alarma).labelsHidden().toggleStyle(.switch).controlSize(.small)
                }
                .transition(.fila)
            }
        }
    }

    private func filaAviso(_ p: Propuesta) -> some View {
        let entero = p.e?.sinHora ?? true, actual = p.e?.avisos.first
        // Un recordatorio sin hora no tiene cuándo avisar.
        let puede = p.e?.inicio != nil && (tipo == .evento || !entero)
        return Fila("bell", "Aviso", menu: {
            Picker("Aviso", selection: Binding(get: { actual }, set: { aviso = .some($0) })) {
                Text("Ninguno").tag(Int?.none)
                ForEach(Antelacion.opciones(todoElDia: entero), id: \.self) { Text(Antelacion.texto($0, todoElDia: entero)).tag(Int?.some($0)) }
            }
            .pickerStyle(.inline).labelsHidden()
        }) {
            Rueda(actual.map { Antelacion.texto($0, todoElDia: entero) } ?? (puede ? "Ninguno" : "Di una hora")).apagado(actual == nil)
        }
        .disabled(!puede)
    }

    private func crear() {
        let f = Frase(texto, colecciones: colecciones), p = propuesta(f)
        guard !creando else { return }
        guard !f.titulo.isEmpty, let e = p.e else { temblor += 1; trasPintar { dentro = true }; return }
        creando = true
        var t = tipo == .recordatorio ? f.etiquetas : []
        // Lo que se crea viendo unas etiquetas las lleva: si no, no se vería.
        if tipo == .recordatorio, modelo.seccion == .recordatorios { t += (modelo.recordatorios.etiquetasVistas ?? []).filter { !t.contains($0) } }
        let suena = alarma && !e.avisos.isEmpty && tipo == .recordatorio
        if suena { modelo.alarmas.pedirPermiso() }
        Task {
            fallo = await modelo.crear(e, etiquetas: t, alarma: suena)
            creando = false
        }
    }
}

extension AnyTransition {
    static var ficha: AnyTransition { .scale(scale: 0.8).combined(with: .opacity) }
}

/// Marca un trozo de texto como entendido.
private struct Senal: TextAttribute {}

/// No pinta las letras, solo el fondo de lo señalado.
private struct Senalador: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 4, leading: 5, bottom: 4, trailing: 5) }
    func draw(layout: Text.Layout, in c: inout GraphicsContext) {
        for linea in layout {
            var trozo: CGRect?
            func pintar() {
                if let r = trozo { c.fill(Path(roundedRect: r.insetBy(dx: -3, dy: 0), cornerRadius: 7), with: .color(.accentColor.opacity(0.17))) }
                trozo = nil
            }
            for run in linea {
                if run[Senal.self] == nil { pintar() } else { trozo = trozo.map { $0.union(run.typographicBounds.rect) } ?? run.typographicBounds.rect }
            }
            pintar()
        }
    }
}
