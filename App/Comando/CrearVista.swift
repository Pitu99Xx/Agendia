import Nucleo
import SwiftUI

/// Se escribe «Revisar informes mañana a las 17» y la app entiende el resto. Lo entendido se señala y sale debajo.
struct CrearVista: View {
    let modelo: Modelo
    @State private var texto: String
    @State private var tipo: Elemento.Tipo
    @State private var elegida: [Elemento.Tipo: Coleccion] = [:]
    @State private var eligiendo = false
    @State private var lugar: Lugar?
    @State private var enLugar = false
    @State private var notas = ""
    /// La página de Notas con la que quedará vinculado.
    @State private var nota: NotaElegida?
    @State private var enNota = false
    /// Sin tocarlo, el que toca según lo escrito.
    @State private var aviso: Int??
    @State private var alarma = false
    /// Un evento sin hora puede ocupar todo el día; un recordatorio sin día puede ser para hoy.
    @State private var otra = false
    /// Lo que se está ajustando con el ratón, debajo de las fichas.
    @State private var ajusta: Ajuste?
    private enum Ajuste { case dia, hora }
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
            if let ajusta, !texto.isEmpty { ajuste(ajusta, f, p).padding(.bottom, 8).transition(.fila) }
            VStack(spacing: 7) { filas(f, p); filaNota; NotasCaja(texto: $notas) }.aparece(3, espera: 0.08, escalon: 0.032, desde: Self.abajo)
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
        .animation(.suave, value: ajusta)
        .animation(.suave, value: fallo)
        .onAppear { trasPintar { dentro = true } }
        .onChange(of: tipo) { eligiendo = false; aviso = nil; otra = false; ajusta = nil }
        .onChange(of: texto) { fallo = nil }
    }

    private static let abajo = CGSize(width: 0, height: 12)

    // MARK: Lo que saldría

    private var colecciones: [Coleccion] { tipo == .evento ? modelo.agenda.editables : modelo.recordatorios.listas.filter(\.editable) }

    private func propuesta(_ f: Frase) -> Propuesta {
        let c = elegida[tipo] ?? f.coleccion ?? (tipo == .evento ? modelo.agenda.calendarioPropuesto : modelo.recordatorios.destino)
        // En Hoy, lo que se apunta es para hoy si no se dice otra cosa.
        return Propuesta(f, tipo: tipo, en: c, otra: otra, paraHoy: modelo.seccion == .hoy, lugar: lugar, notas: notas, aviso: aviso)
    }

    private func nombre(_ d: Date) -> String { Cuando.texto(d, conHora: false, ahora: .now) }

    // MARK: Piezas

    private func campo(_ f: Frase) -> some View {
        CampoFrase(texto: $texto, frase: f, pista: "Escribe qué y cuándo", letra: 22, dentro: $dentro, alEnviar: crear).padding(.horizontal, 6)
    }

    private func fichas(_ f: Frase, _ p: Propuesta) -> some View {
        Flujo(hueco: 8) {
            if texto.isEmpty {
                ForEach(["Revisar informes mañana a las 17", "Comprar pan el viernes"], id: \.self) { t in
                    Button { texto = t; dentro = true } label: { FichaGris(texto: t) }.buttonStyle(.plain).transition(.ficha)
                }
            } else {
                fichaDia(f, p)
                fichaHora(f, p)
                if f.ritmo != .nunca { FichaEntendida(icono: "repeat", texto: f.ritmo.nombre) }
                if elegida[tipo] == nil, let c = f.coleccion { FichaEntendida(icono: "list.bullet", texto: c.nombreVisible) }
                if tipo == .recordatorio {
                    if f.prioridad != .ninguna { FichaEntendida(icono: "flag", texto: f.prioridad.nombre) }
                    ForEach(f.etiquetas, id: \.self) { FichaEntendida(icono: "tag", texto: $0) }
                }
            }
        }
    }

    // MARK: El día y la hora

    private func abrir(_ a: Ajuste) { ajusta = ajusta == a ? nil : a }

    /// En azul, lo que se ha dicho; en gris, lo que se da por hecho. Las dos se pueden pulsar.
    @ViewBuilder private func fichaDia(_ f: Frase, _ p: Propuesta) -> some View {
        if f.diaFijo, let d = f.dia {
            FichaEntendida(icono: "calendar", texto: nombre(d))
        } else {
            Button { abrir(.dia) } label: {
                if let d = f.dia { FichaEntendida(icono: "calendar", texto: nombre(d), abierta: ajusta == .dia) } else {
                    FichaGris(icono: "calendar", texto: p.e?.inicio.map(nombre) ?? "Sin fecha", abierta: ajusta == .dia)
                }
            }
            .buttonStyle(.plain).help("Cambiar el día").transition(.ficha)
        }
    }

    @ViewBuilder private func fichaHora(_ f: Frase, _ p: Propuesta) -> some View {
        if let e = p.e {
            Button {
                // Un recordatorio sin hora no tiene ninguna que enseñar: se le pone la próxima en punto.
                if tipo == .recordatorio, e.sinHora, ajusta != .hora { ponerHora(min(Calendar.current.component(.hour, from: .now) + 1, 23) * 60) }
                abrir(.hora)
            } label: {
                if f.empieza != nil { FichaEntendida(icono: "clock", texto: f.horas(tipo), abierta: ajusta == .hora) } else {
                    FichaGris(icono: "clock", texto: tipo == .recordatorio ? "Añadir hora" : e.sinHora ? "Todo el día" : "\(e.inicio?.hora ?? "") – \(e.fin?.hora ?? "")", abierta: ajusta == .hora)
                }
            }
            .buttonStyle(.plain).help(tipo == .evento ? "Cambiar las horas" : "Cambiar la hora").transition(.ficha)
        }
    }

    /// Lo que se elige se escribe en la frase: así siempre dicen lo mismo.
    private func ponerHora(_ a: Int?, _ b: Int? = nil) { texto = Frase(texto, colecciones: colecciones).texto(texto, hora: a, hasta: b) }
    private func ponerDia(_ d: Date?) {
        let f = Frase(texto, colecciones: colecciones)
        texto = f.texto(texto, dia: d)
        guard d == nil else { return }
        if f.empieza != nil { ponerHora(nil) }
        // Sin decir nada, en Hoy sería para hoy.
        otra = modelo.seccion == .hoy
    }

    private func ajuste(_ a: Ajuste, _ f: Frase, _ p: Propuesta) -> some View {
        Group {
            if a == .dia { ajusteDia(f, p) } else if tipo == .evento { ajusteHoras(p) } else { ajusteHora(p) }
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.filaFicha, in: .rect(cornerRadius: 16))
    }

    private func ajusteDia(_ f: Frase, _ p: Propuesta) -> some View {
        let cal = Calendar.current, hoy = cal.startOfDay(for: .now), d = p.e?.inicio.map(cal.startOfDay(for:))
        return HStack(alignment: .top, spacing: 14) {
            EligeFecha(fecha: Binding(get: { d ?? hoy }, set: { ponerDia($0); ajusta = nil }), calendario: cal, conHora: false).frame(width: 330)
            VStack(alignment: .leading, spacing: 6) {
                ForEach([("Hoy", 0), ("Mañana", 1), ("En una semana", 7)], id: \.1) { t, n in
                    let x = cal.date(byAdding: .day, value: n, to: hoy)!
                    Pildora(texto: t, puesta: d == x) { ponerDia(x); ajusta = nil }
                }
                if tipo == .recordatorio, f.ritmo == .nunca { Pildora(texto: "Sin fecha", puesta: d == nil) { ponerDia(nil); ajusta = nil } }
            }
        }
    }

    private func ajusteHoras(_ p: Propuesta) -> some View {
        let e = p.e, dura = e.flatMap { x in x.inicio.flatMap { a in x.fin.map { Int($0.timeIntervalSince(a)) / 60 } } } ?? 60, entero = e?.sinHora == true
        return VStack(alignment: .leading, spacing: 10) {
            if !entero {
                HStack(spacing: 10) {
                    Text("De").foregroundStyle(.secondary)
                    HoraCampo(fecha: Binding(get: { propuesta(Frase(texto, colecciones: colecciones)).e?.inicio ?? .now }, set: { d in
                        let a = minutos(d)
                        ponerHora(a, min(a + dura, 1439))
                    }), calendario: .current)
                    Text("a").foregroundStyle(.secondary)
                    HoraCampo(fecha: Binding(get: { propuesta(Frase(texto, colecciones: colecciones)).e?.fin ?? .now }, set: { d in
                        // Un final anterior al comienzo se lleva el comienzo con él.
                        let b = minutos(d), a = e?.inicio.map(minutos) ?? 0
                        ponerHora(b > a ? a : max(0, b - dura), max(b, 5))
                    }), calendario: .current)
                    Text(Texto.duracion(dura)).foregroundStyle(.secondary).padding(.leading, 4)
                }
                .font(.system(size: 14, weight: .semibold)).transition(.fila)
            }
            Flujo {
                ForEach([30, 45, 60, 90, 120], id: \.self) { n in
                    Pildora(texto: Texto.duracion(n), puesta: !entero && dura == n) {
                        otra = false
                        let a = entero ? 660 : e?.inicio.map(minutos) ?? 660
                        ponerHora(a, min(a + n, 1439))
                    }
                }
                Pildora(texto: "Todo el día", puesta: entero) { ponerHora(nil); otra = !entero }
            }
        }
    }

    private func ajusteHora(_ p: Propuesta) -> some View {
        HStack(spacing: 10) {
            Text("A las").foregroundStyle(.secondary)
            HoraCampo(fecha: Binding(get: { propuesta(Frase(texto, colecciones: colecciones)).e?.inicio ?? .now }, set: { ponerHora(minutos($0)) }), calendario: .current)
            Spacer()
            Pildora(texto: "Sin hora", puesta: false) { ponerHora(nil); ajusta = nil }
        }
        .font(.system(size: 14, weight: .semibold))
    }

    private func minutos(_ d: Date) -> Int { let c = Calendar.current.dateComponents([.hour, .minute], from: d); return c.hour! * 60 + c.minute! }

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
            LugarFila(lugar: $lugar, abierta: $enLugar)
            filaAviso(p)
        } else {
            if let c = p.coleccion {
                Fila("list.bullet", "Lista", abierta: eligiendo, pulsar: { withAnimation(.suave) { eligiendo.toggle() } }) {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.tertiary).rotationEffect(.degrees(eligiendo ? 180 : 0))
                } debajo: {
                    EligeCalendario(recordatorios: modelo.recordatorios, elegido: c) { x in
                        elegida[.recordatorio] = x
                        withAnimation(.suave) { eligiendo = false }
                        dentro = true
                    }
                }
                .con(c)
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

    private var filaNota: some View {
        Fila("doc.text", "Nota", abierta: enNota, pulsar: { withAnimation(.suave) { enNota.toggle() } }) {
            HStack(spacing: 8) {
                switch nota {
                case .pagina(let id): Text(modelo.cuaderno.nota(id)?.nombre ?? "").lineLimit(1)
                case .nueva(let t): Text(t.isEmpty ? "Página nueva" : "Nueva: \(t)").lineLimit(1)
                case nil: Text("Vincular").apagado(true)
                }
                if nota != nil { BotonQuitar("Sin nota") { withAnimation(.suave) { nota = nil } } }
            }
        } debajo: {
            EligeNota(cuaderno: modelo.cuaderno, nueva: { elegir(.nueva($0)) }) { elegir(.pagina($0)) }
        }
    }

    private func elegir(_ n: NotaElegida) { withAnimation(.suave) { nota = n; enNota = false }; dentro = true }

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

    /// Una hora a medio escribir se anota al perder el cursor: hay que quitárselo antes.
    private func crear() {
        guard ajusta != nil, !dentro, let v = NSApp.keyWindow, v.firstResponder is NSText else { return crearYa() }
        v.makeFirstResponder(nil)
        trasPintar { trasPintar { crearYa() } }
    }

    private func crearYa() {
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
            fallo = await modelo.crear(e, etiquetas: t, alarma: suena, nota: nota)
            creando = false
        }
    }
}

extension AnyTransition {
    static var ficha: AnyTransition { .scale(scale: 0.8).combined(with: .opacity) }
}
