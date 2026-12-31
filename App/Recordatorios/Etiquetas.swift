import Nucleo
import SwiftUI

/// En la barra lateral, debajo de las listas. Solo salen las que lleva algún recordatorio pendiente.
struct EtiquetasBarra: View {
    let modelo: Modelo

    var body: some View {
        let r = modelo.recordatorios
        if !r.usadas.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("Etiquetas").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).padding(.horizontal, 12)
                Flujo {
                    ForEach(r.usadas, id: \.self) { t in
                        Pildora(texto: t, puesta: modelo.seccion == .recordatorios && r.etiquetasVistas?.contains(t) == true, alto: 28) {
                            if modelo.seccion == .recordatorios, r.etiquetasVistas == [t] { r.ver(.todo) } else { r.ver(.etiquetas([t])) }
                            modelo.ir(a: .recordatorios)
                        }
                        .contextMenu { Button("Eliminar etiqueta", role: .destructive) { r.eliminarEtiqueta(t) } }
                        .transition(.ficha)
                    }
                }
                .padding(.horizontal, 8)
            }
            .animation(.vivo, value: r.usadas)
            .transition(.offset(y: 8).combined(with: .opacity))
        }
    }
}

/// Encima de los recordatorios, para combinar varias.
struct EtiquetasFiltro: View {
    let recordatorios: Recordatorios

    var body: some View {
        Flujo(hueco: 8) {
            ForEach(recordatorios.usadas, id: \.self) { t in
                Pildora(texto: t, puesta: recordatorios.etiquetasVistas?.contains(t) == true, alto: 32) { recordatorios.alternar(etiqueta: t) }.transition(.ficha)
            }
        }
        .animation(.vivo, value: recordatorios.usadas)
    }
}

/// Las de un recordatorio, en su panel.
struct EtiquetasCaja: View {
    let recordatorios: Recordatorios
    let e: Elemento
    @State private var nueva = ""
    @FocusState private var dentro: Bool

    var body: some View {
        let puestas = recordatorios.etiquetas(e)
        Caja(icono: "tag", titulo: "Etiquetas") {
            if !recordatorios.conocidas.isEmpty {
                Flujo {
                    ForEach(recordatorios.conocidas, id: \.self) { t in
                        Pildora(texto: t, puesta: puestas.contains(t), alto: 28) { recordatorios.alternar(t, en: e) }.transition(.ficha)
                    }
                }
                .animation(.vivo, value: recordatorios.conocidas)
            }
            HStack(spacing: 9) {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                TextField("Nueva etiqueta", text: $nueva, prompt: Text("Nueva etiqueta").foregroundStyle(.secondary)).textFieldStyle(.plain).font(.system(size: 13.5)).focused($dentro)
                    .onSubmit {
                        recordatorios.poner(nueva, en: e)
                        nueva = ""
                        trasPintar { dentro = true }
                    }
            }
            .padding(.horizontal, 11).frame(height: 32).background(Color.marca.opacity(0.6), in: .rect(cornerRadius: 11))
        }
        .onChange(of: e.id) { nueva = "" }
    }
}

/// En qué sección de su lista está. Solo sale si la lista tiene.
struct SeccionCaja: View {
    let recordatorios: Recordatorios
    let e: Elemento
    let secciones: [Apartado]

    var body: some View {
        let actual = recordatorios.anexo(e)?.apartado
        Caja(icono: "rectangle.split.1x2", titulo: "Sección") {
            Flujo {
                ForEach(secciones) { s in
                    Pildora(texto: s.nombre, puesta: s.id == actual, alto: 28) { recordatorios.poner(e, en: s.id == actual ? nil : s) }
                }
            }
        }
    }
}

/// El título de una sección: se pulsa para plegarla y se escribe en el mismo sitio.
struct SeccionFila: View {
    let recordatorios: Recordatorios
    let s: Apartado
    let pendientes: Int
    @State private var nombre = ""
    @State private var encima = false
    @FocusState private var dentro: Bool

    var body: some View {
        let escribe = recordatorios.escribiendo?.id == s.id
        HStack(spacing: 8) {
            if escribe {
                TextField("Nombre de la sección", text: $nombre).textFieldStyle(.plain).font(.system(size: 15, weight: .bold)).focused($dentro)
                    .onSubmit { recordatorios.terminarSeccion(nombre) }
                    .onAppear { nombre = s.nombre; trasPintar { dentro = true } }
                    .onChange(of: dentro) { if !dentro { recordatorios.terminarSeccion(nombre) } }
                    .onChange(of: recordatorios.cierra) { recordatorios.terminarSeccion("") }
            } else {
                Text(s.nombre).font(.system(size: 15, weight: .bold)).lineLimit(1)
                Spacer(minLength: 8)
                Rueda(pendientes == 0 ? "" : "\(pendientes)").font(.system(size: 13)).monospacedDigit().foregroundStyle(.secondary)
                Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(encima ? .primary : .secondary)
                    .rotationEffect(.degrees(s.plegado ? -90 : 0)).frame(width: 20)
            }
        }
        .padding(.horizontal, 28).padding(.top, 8).frame(maxHeight: .infinity).contentShape(.rect)
        .onTapGesture { if !escribe { recordatorios.plegar(s) } }
        .onHover { encima = $0 }
        .accessibilityElement(children: escribe ? .contain : .combine).accessibilityAddTraits([.isHeader, .isButton]).accessibilityValue(s.plegado ? "Plegada" : "Abierta")
        .contextMenu {
            let todas = recordatorios.secciones
            Button("Cambiar nombre") { recordatorios.renombrar(s) }
            Button("Subir") { recordatorios.mover(s, -1) }.disabled(todas.first?.id == s.id)
            Button("Bajar") { recordatorios.mover(s, 1) }.disabled(todas.last?.id == s.id)
            Divider()
            Button("Eliminar sección", role: .destructive) { recordatorios.eliminar(s) }
        }
    }
}
