import Nucleo
import SwiftUI

extension Image {
    /// El dibujo de las listas inteligentes: tres rayas, cada una más corta.
    static let inteligente = Image(systemName: "line.3.horizontal.decrease")
}

/// Crear o cambiar una lista inteligente. Lo que saldría en ella se va viendo a la izquierda.
struct FiltroPanel: View {
    let recordatorios: Recordatorios
    let f: Filtro
    @FocusState private var dentro: Bool

    var body: some View {
        let r = recordatorios, nueva = !r.filtros.lista.contains { $0.id == f.id }
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                Text(nueva ? "Nueva lista inteligente" : "Lista inteligente").font(.system(size: 18, weight: .bold)).tracking(-0.2).padding(.horizontal, 6).padding(.bottom, 5).aparece(0, escalon: 0.022, desde: Self.lado)
                TextField("Nombre", text: Binding(get: { f.nombre }, set: { n in r.cambiar { $0.nombre = n } }), prompt: Text("Nombre").foregroundStyle(.secondary))
                    .textFieldStyle(.plain).font(.system(size: 14, weight: .semibold)).focused($dentro).onSubmit { r.guardarFiltro() }
                    .padding(.horizontal, 14).frame(height: 42).background(Color.filaFicha, in: .rect(cornerRadius: 14)).aparece(1, escalon: 0.022, desde: Self.lado)
                HStack(spacing: 0) {
                    ForEach(Array(Periodo.paleta.enumerated()), id: \.offset) { i, t in
                        Button { r.cambiar { $0.color = i } } label: {
                            Circle().fill(Color(t)).frame(width: 22, height: 22)
                                .overlay { Circle().strokeBorder(Color(t), lineWidth: 2).padding(-5).scaleEffect(f.color == i ? 1 : 0.7).opacity(f.color == i ? 1 : 0) }
                                .frame(maxWidth: .infinity).contentShape(.rect)
                        }
                        .buttonStyle(Hundido()).accessibilityLabel("Color \(i + 1)").accessibilityAddTraits(f.color == i ? .isSelected : [])
                    }
                }
                .animation(.vivo, value: f.color).padding(.vertical, 8).aparece(2, escalon: 0.022, desde: Self.lado)
                Segmentos(opciones: [(true, "Cumple todo", 131), (false, "Cumple algo", 131)], elegido: Binding(get: { f.todas }, set: { v in r.cambiar { $0.todas = v } }), plano: true).aparece(3, escalon: 0.022, desde: Self.lado)
                Text(f.todas ? "Entra lo que cumpla todas las condiciones activas." : "Entra lo que cumpla al menos una condición activa.")
                    .font(.system(size: 12.5)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 6).padding(.bottom, 3).aparece(4, escalon: 0.022, desde: Self.lado)
                Group {
                    condicion("Fecha", \.plazo, Plazo.allCases, .semana) { $0.nombre }.aparece(5, escalon: 0.022, desde: Self.lado)
                    condicion("Etiqueta", \.etiqueta, r.conocidas, r.conocidas.first) { $0 }.aparece(6, escalon: 0.022, desde: Self.lado)
                    condicion("Prioridad", \.prioridad, [.alta, .media, .baja, .ninguna], .alta) { $0.nombre }.aparece(7, escalon: 0.022, desde: Self.lado)
                    condicion("Lista", \.lista, r.listas.map(\.id), r.destino?.id) { id in r.listas.first { $0.id == id }?.nombre ?? "" }.aparece(8, escalon: 0.022, desde: Self.lado)
                }
                HStack(spacing: 8) {
                    if !nueva { Button("Eliminar") { r.eliminar(f) }.buttonStyle(.peligro) }
                    Spacer(minLength: 0)
                    Button("Cancelar") { r.soltarFiltro() }.buttonStyle(.accion)
                    Button(nueva ? "Crear lista" : "Guardar") { r.guardarFiltro() }.buttonStyle(.principal).disabled(f.vacio)
                }
                .lineLimit(1).fixedSize(horizontal: false, vertical: true).padding(.top, 8).aparece(9, escalon: 0.022, desde: Self.lado)
            }
            .padding(14).padding(.top, 6)
        }
        .scrollIndicators(.never).scrollBounceBehavior(.basedOnSize)
        .clipShape(.rect(cornerRadius: 24))
        .onAppear { if nueva { trasPintar { dentro = true } } }
        .onChange(of: r.cierra) { r.soltarFiltro() }
    }

    private static let lado = CGSize(width: 14, height: 0)

    /// El interruptor la enciende; el valor se elige pulsándolo.
    private func condicion<V: Hashable>(_ nombre: String, _ ruta: WritableKeyPath<Filtro, V?>, _ opciones: [V], _ primera: V?, _ texto: @escaping (V) -> String) -> some View {
        let valor = f[keyPath: ruta]
        return HStack(spacing: 10) {
            Text(nombre)
            Spacer(minLength: 6)
            Menu {
                ForEach(opciones, id: \.self) { o in Button(texto(o)) { recordatorios.cambiar { $0[keyPath: ruta] = o } } }
            } label: {
                HStack(spacing: 5) {
                    Text((valor ?? primera).map(texto) ?? "Ninguna").fontWeight(.semibold).lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.system(size: 9, weight: .semibold)).foregroundStyle(.tertiary)
                }
                .foregroundStyle(valor == nil ? .secondary : .primary).contentShape(.rect)
            }
            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(.plain).disabled(opciones.isEmpty)
            Toggle(nombre, isOn: Binding(get: { valor != nil }, set: { si in recordatorios.cambiar { $0[keyPath: ruta] = si ? primera : nil } })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(primera == nil)
        }
        .font(.system(size: 13.5)).padding(.horizontal, 14).frame(height: 44)
        .background(Color.filaFicha, in: .rect(cornerRadius: 14))
        .help(primera == nil ? "Aún no tienes ninguna" : "")
    }
}
