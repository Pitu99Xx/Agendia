import SwiftUI

struct AvisoVista: View {
    let aviso: Aviso?
    let deshacer: () -> Void

    var body: some View {
        ZStack {
            if let a = aviso {
                HStack(spacing: 12) {
                    Text(a.texto).font(.system(size: 14, weight: .medium)).lineLimit(2)
                    if a.deshacer != nil {
                        Button("Deshacer") { deshacer() }.buttonStyle(.plain).font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 34).background(.quaternary, in: .capsule).contentShape(.capsule)
                    }
                }
                .padding(.leading, 18).padding(.trailing, a.deshacer == nil ? 18 : 6).frame(minHeight: 46)
                .glassEffect(.regular, in: .capsule)
                .id(a.id)
                .transition(.offset(y: 24).combined(with: .scale(scale: 0.92)).combined(with: .opacity))
            }
        }
    }
}
