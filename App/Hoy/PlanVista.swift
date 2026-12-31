import Nucleo
import SwiftUI

/// «Planificar», que mientras se planifica dice «Cerrar».
struct BotonPlanificar: View {
    let planificador: Planificador

    var body: some View {
        let si = planificador.activo
        Button { planificador.alternar() } label: {
            HStack(spacing: 7) {
                Image(systemName: "pencil").font(.system(size: 12, weight: .bold))
                Rueda(si ? "Cerrar" : "Planificar").font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(si ? Color.ahoraTexto : .primary)
            .padding(.leading, 11).padding(.trailing, 14).frame(height: 32)
            .background(si ? Color.ahora : Color.marca, in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(Hundido()).help("P")
    }
}

/// Un recordatorio de la lista mientras se planifica: se arrastra a una hora, o un clic lo pone en el primer hueco.
struct FichaSuelta: ViewModifier {
    let planificador: Planificador
    let e: Elemento
    /// Si no se está planificando, un clic enseña sus detalles.
    let detallar: () -> Void
    @State private var encima = false

    func body(content: Content) -> some View {
        let si = planificador.activo, fuera = planificador.arrastre?.id == e.id || planificador.ocultos.contains(e.id)
        content
            .opacity(fuera && si ? 0 : 1)
            .padding(.horizontal, 12)
            .frame(height: si ? 50 : 44)
            .background {
                let forma = RoundedRectangle(cornerRadius: 14)
                forma.fill(Color.tarjeta).shadow(color: .black.opacity(encima ? 0.13 : 0.1), radius: encima ? 7 : 1.5, y: encima ? 4 : 1)
                    .padding(.vertical, 3).opacity(si && !fuera && !e.hecho ? 1 : 0)
                forma.strokeBorder(Color.primary.opacity(0.16), lineWidth: 1.5).padding(.vertical, 3).opacity(si && fuera ? 1 : 0)
            }
            .contentShape(.rect)
            .pointerStyle(si && !e.hecho ? .grabIdle : nil)
            .onHover { encima = $0 }.animation(.easeOut(duration: 0.18), value: encima)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: Planificador.espacio) } action: { planificador.marcos[e.id] = $0; planificador.filas[e.id] = $0 }
            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: Planificador.espacio)
                .onChanged { planificador.arrastrar(e, $0, desde: planificador.marcos[e.id] ?? .zero, enRejilla: false) }
                .onEnded { _ in planificador.soltar() }, isEnabled: si && !e.hecho)
            .onTapGesture { si ? planificador.colocar(e) : detallar() }
            .accessibilityAction(named: "Poner en el primer hueco") { if si { planificador.colocar(e) } }
    }
}

/// Lo que dura. Cada clic pasa a la siguiente medida.
struct DuracionBoton: View {
    let minutos: Int
    let accion: () -> Void
    @State private var encima = false

    var body: some View {
        Button(action: accion) {
            Rueda(Texto.duracion(minutos)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                .padding(.horizontal, 10).frame(height: 28).background(Color.marca.opacity(encima ? 1 : 0), in: .capsule).contentShape(.capsule)
        }
        .buttonStyle(Hundido()).onHover { encima = $0 }.animation(.easeOut(duration: 0.15), value: encima)
        .accessibilityLabel("Duración: \(Texto.duracion(minutos))").help("Cambiar lo que dura")
    }
}

/// Dónde caería lo que se arrastra.
struct HuecoMarcado: View {
    let planificador: Planificador
    let plan: Plan
    /// Al apagarse sigue donde estaba.
    @State private var ultimo = (minuto: 0, ficha: Planificador.Ficha?.none)

    var body: some View {
        let minuto: Int? = if case .hueco(let m)? = planificador.destino { m } else { nil }
        let m = minuto ?? ultimo.minuto, f = planificador.arrastre ?? ultimo.ficha, n = f?.minutos ?? 30
        let color = f.map { Color($0.tinte) } ?? .accentColor, hora = Double(plan.horas(ahora: .now).lowerBound)
        Text("\(reloj(m)) – \(reloj(m + n))").font(.system(size: 13, weight: .semibold)).monospacedDigit().foregroundStyle(color)
            .padding(.leading, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: max(17, Double(n) / 60 * Planificador.Medida.hora - 2))
            .background { RoundedRectangle(cornerRadius: 11).fill(Color.fondo).overlay { RoundedRectangle(cornerRadius: 11).fill(color.opacity(0.16)) }.overlay { RoundedRectangle(cornerRadius: 11).strokeBorder(color.opacity(0.55), lineWidth: 1.5) } }
            .padding(.leading, Planificador.Medida.izquierda)
            .offset(y: Planificador.base(plan) + (Double(m) / 60 - hora) * Planificador.Medida.hora + 1)
            .opacity(minuto == nil ? 0 : 1)
            .allowsHitTesting(false).accessibilityHidden(true)
            .onChange(of: minuto) { if let minuto { ultimo = (minuto, planificador.arrastre) } }
    }

    private func reloj(_ m: Int) -> String { String(format: "%d:%02d", m / 60 % 24, m % 60) }
}

/// Por encima de todo: lo que lleva el ratón y lo que vuela solo.
struct VuelosVista: View {
    let planificador: Planificador

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let a = planificador.arrastre {
                FichaFlotante(f: a, conDuracion: true).frame(width: 262, height: 44)
                    .rotationEffect(.degrees(-1.2)).scaleEffect(1.02)
                    .shadow(color: .black.opacity(0.24), radius: 18, y: 12)
                    .modifier(SigueAlRaton(planificador: planificador))
                    .transition(.asymmetric(insertion: .scale(scale: 0.92).combined(with: .opacity), removal: .identity))
            }
            ForEach(planificador.vuelos) { Volando(v: $0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false).accessibilityHidden(true)
    }

    private struct SigueAlRaton: ViewModifier {
        let planificador: Planificador
        func body(content: Content) -> some View {
            content.offset(x: planificador.punto.x - planificador.agarre.width, y: planificador.punto.y - planificador.agarre.height)
                .transaction(value: planificador.punto) { $0.animation = nil }
        }
    }

    private struct Volando: View {
        let v: Planificador.Vuelo
        @State private var alla = false
        @State private var ida = false
        @Environment(\.accessibilityReduceMotion) private var quieto

        var body: some View {
            let r = alla ? v.hasta : v.desde
            FichaFlotante(f: v.ficha, conDuracion: false).frame(width: max(1, r.width), height: max(1, r.height)).clipShape(.rect(cornerRadius: alla ? 11 : 14))
                .shadow(color: .black.opacity(alla ? 0.1 : 0.24), radius: alla ? 3 : 18, y: alla ? 1 : 12)
                .opacity(ida ? 0 : 1).offset(x: r.minX, y: r.minY)
                .onAppear {
                    trasPintar {
                        withAnimation(quieto ? nil : .suave) { alla = true }
                        withAnimation(.easeOut(duration: v.funde ? 0.2 : 0.13).delay(v.funde ? 0.06 : 0.24)) { ida = true }
                    }
                }
        }
    }
}

private struct FichaFlotante: View {
    let f: Planificador.Ficha
    let conDuracion: Bool

    var body: some View {
        HStack(spacing: 9) {
            Circle().fill(Color(f.tinte)).frame(width: 9, height: 9)
            Text(f.titulo).font(.system(size: 14.5, weight: .semibold)).lineLimit(1)
            Spacer(minLength: 0)
            if conDuracion { Text(Texto.duracion(f.minutos)).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).fixedSize() }
        }
        .padding(.horizontal, 12).frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.tarjeta, in: .rect(cornerRadius: 14))
    }
}

/// «3 a lápiz», con lo que se puede hacer con ellos.
struct BarraLapiz: View {
    let planificador: Planificador
    /// Al irse sigue diciendo lo último.
    @State private var ultimo = 1

    var body: some View {
        let n = planificador.aceptando ? 0 : planificador.plan?.lapices ?? 0, si = n > 0
        ViewThatFits(in: .horizontal) { barra(n, entera: true); barra(n, entera: false) }
            .offset(y: si ? 0 : 90).opacity(si ? 1 : 0)
            .animation(.suave, value: si)
            .allowsHitTesting(si).accessibilityHidden(!si)
            .onChange(of: n) { if n > 0 { ultimo = n } }
    }

    private func barra(_ n: Int, entera: Bool) -> some View {
        HStack(spacing: 11) {
            if entera { Image(systemName: "pencil").font(.system(size: 15, weight: .semibold)) }
            VStack(alignment: .leading, spacing: 1) {
                Rueda("\(n > 0 ? n : ultimo) a lápiz").font(.system(size: 14, weight: .semibold))
                if let p = planificador.plan, !p.nuevos.isEmpty { destino(p) } else if entera { Text("Nada cambia hasta que aceptes").font(.system(size: 13)).foregroundStyle(.secondary) }
            }
            .fixedSize().padding(.trailing, 6)
            HStack(spacing: 0) {
                Button("Descartar") { planificador.descartar() }.buttonStyle(.accion)
                Button("Aceptar") { planificador.aceptar() }.buttonStyle(.principal)
            }
            .fixedSize()
        }
        .padding(.leading, 18).padding(.trailing, 9).frame(height: 56)
        .glassEffect(.regular, in: .capsule).shadow(color: .black.opacity(0.14), radius: 16, y: 8)
    }

    /// Los bloques son eventos: hay que saber en qué calendario acaban.
    private func destino(_ p: Plan) -> some View {
        Menu {
            Picker("Calendario de los bloques", selection: Binding(get: { p.coleccion.id }, set: { id in if let c = planificador.calendarios.first(where: { $0.id == id }) { planificador.llevarBloques(a: c) } })) {
                ForEach(planificador.calendarios) { c in Text(c.id == Planificador.porCrear ? "Agendia (se crea en \(c.cuenta))" : [c.nombreVisible, c.cuenta].filter { !$0.isEmpty }.joined(separator: " · ")).tag(c.id) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 5) {
                Text("Bloques en").foregroundStyle(.secondary)
                Circle().fill(Color(p.coleccion.tinte)).frame(width: 7, height: 7)
                Text(p.coleccion.nombreVisible).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(.secondary)
            }
            .font(.system(size: 13)).contentShape(.rect)
        }
        .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain)
    }
}
