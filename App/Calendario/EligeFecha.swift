import Nucleo
import SwiftUI

/// Un mes pequeño y, si hace falta, las horas al lado.
struct EligeFecha: View {
    @Binding var fecha: Date
    let calendario: Calendar
    let conHora: Bool
    var desde: Date?
    @State private var salto = 0
    @State private var sentido = 1

    var body: some View {
        let alm = Almanaque(calendario), dia = alm.numero(fecha), mes = alm.mes(de: alm.sumar(meses: salto, a: alm.mes(de: dia).primero))
        let limite = desde.map(alm.numero) ?? .min
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                HStack(spacing: 0) {
                    Rueda(nombre(alm, mes), sentido: sentido).font(.system(size: 13, weight: .semibold)).padding(.leading, 6)
                    Spacer()
                    flecha("chevron.left", "Mes anterior", -1)
                    flecha("chevron.right", "Mes siguiente", 1)
                }
                Grid(horizontalSpacing: 0, verticalSpacing: 1) {
                    GridRow {
                        ForEach(0..<7, id: \.self) { i in
                            Text(alm.fecha(mes.inicio + i).formatted(.dateTime.weekday(.narrow))).font(.system(size: 11)).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    ForEach(0..<6, id: \.self) { f in
                        GridRow { ForEach(0..<7, id: \.self) { c in celda(mes.inicio + f * 7 + c, alm, mes, dia, limite) } }
                    }
                }
            }
            if conHora { HoraLista(fecha: $fecha, calendario: calendario).frame(width: 70, height: 208) }
        }
        .onChange(of: dia) { salto = 0 }
    }

    private func nombre(_ alm: Almanaque, _ mes: Mes) -> String {
        var f = Date.FormatStyle.dateTime.month(.wide).year()
        f.timeZone = calendario.timeZone
        return alm.fecha(mes.primero).formatted(f).primeraMayuscula
    }

    private func celda(_ d: Int, _ alm: Almanaque, _ mes: Mes, _ elegido: Int, _ limite: Int) -> some View {
        let es = d == elegido, hoy = d == alm.numero(.now)
        return Button {
            let h = calendario.dateComponents([.hour, .minute], from: fecha)
            let base = alm.fecha(d)
            withAnimation(.vivo) { fecha = conHora ? calendario.date(bySettingHour: h.hour!, minute: h.minute!, second: 0, of: base) ?? base : base }
        } label: {
            Text("\(calendario.component(.day, from: alm.fecha(d)))").font(.system(size: 12.5, weight: es || hoy ? .bold : .medium)).monospacedDigit()
                .foregroundStyle(es ? Color.ahoraTexto : hoy ? Color.accentColor : .primary)
                .frame(maxWidth: .infinity).frame(height: 26)
                .background { if es { Circle().fill(Color.ahora).frame(width: 26, height: 26).transition(.scale(scale: 0.6).combined(with: .opacity)) } }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(d < limite ? 0.2 : mes.dias.contains(d) ? 1 : 0.35).disabled(d < limite)
        .accessibilityLabel(Text(alm.fecha(d), format: .dateTime.day().month(.wide).year()))
        .accessibilityAddTraits(es ? .isSelected : [])
    }

    private func flecha(_ icono: String, _ nombre: String, _ n: Int) -> some View {
        Button { sentido = n; salto += n } label: {
            Image(systemName: icono).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).frame(width: 26, height: 24).contentShape(.rect)
        }
        .buttonStyle(.plain).accessibilityLabel(nombre)
    }
}

/// Las horas, de cuarto en cuarto.
private struct HoraLista: View {
    @Binding var fecha: Date
    let calendario: Calendar

    var body: some View {
        let c = calendario.dateComponents([.hour, .minute], from: fecha), ahora = c.hour! * 60 + c.minute!
        ScrollViewReader { lector in
            ScrollView {
                VStack(spacing: 1) {
                    ForEach(0..<96, id: \.self) { i in
                        let t = i * 15, es = t == ahora
                        Button { withAnimation(.vivo) { fecha = calendario.date(bySettingHour: t / 60, minute: t % 60, second: 0, of: fecha) ?? fecha } } label: {
                            Text(String(format: "%d:%02d", t / 60, t % 60)).font(.system(size: 12.5, weight: es ? .bold : .medium)).monospacedDigit()
                                .foregroundStyle(es ? AnyShapeStyle(Color.ahoraTexto) : t % 60 == 0 ? AnyShapeStyle(.primary) : AnyShapeStyle(.secondary))
                                .frame(maxWidth: .infinity).frame(height: 25)
                                .background { if es { Capsule().fill(Color.ahora) } }.contentShape(.rect)
                        }
                        .buttonStyle(.plain).id(i)
                    }
                }
            }
            .scrollIndicators(.never)
            .mask { LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.08), .init(color: .black, location: 0.92), .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom) }
            .onAppear { lector.scrollTo(ahora / 15, anchor: .center) }
        }
    }
}

/// La hora también se escribe: «10», «1015» y «10:15» valen.
struct HoraCampo: View {
    @Binding var fecha: Date
    let calendario: Calendar
    @State private var texto = ""
    @FocusState private var dentro: Bool

    var body: some View {
        TextField("Hora", text: $texto).textFieldStyle(.plain).multilineTextAlignment(.center).monospacedDigit().focused($dentro)
            .frame(width: 42).padding(.vertical, 3).background(Color.marca.opacity(dentro ? 1 : 0.55), in: .rect(cornerRadius: 7))
            .onAppear { texto = actual }
            .onChange(of: fecha) { if !dentro { texto = actual } }
            .onChange(of: dentro) { if !dentro { guardar() } }
            .onSubmit(guardar)
    }

    private var actual: String {
        let c = calendario.dateComponents([.hour, .minute], from: fecha)
        return String(format: "%d:%02d", c.hour!, c.minute!)
    }

    private func guardar() {
        if let (h, m) = Texto.hora(texto), let d = calendario.date(bySettingHour: h, minute: m, second: 0, of: fecha), d != fecha { fecha = d }
        texto = actual
    }
}
