import AuthenticationServices
import Nucleo
import SwiftUI

struct EntradaVista: View {
    @Environment(Modelo.self) private var modelo
    @Environment(\.webAuthenticationSession) private var web
    @FocusState private var foco: Campo?
    @State private var correo = ""
    @State private var clave = ""
    @State private var nueva = false
    @State private var ocupado = false
    @State private var mensaje: String?

    private enum Campo { case correo, clave }

    var body: some View {
        VStack(spacing: 16) {
            LogoVista().frame(width: 84, height: 84)
            Text("Agendia").font(.system(size: 32, weight: .bold)).tracking(-0.9).padding(.bottom, 8)
            campo("Correo") {
                TextField("Correo", text: $correo).textContentType(.username).focused($foco, equals: .correo)
                    .onSubmit { foco = .clave }
            }
            campo("Contraseña") {
                SecureField("Contraseña", text: $clave).textContentType(nueva ? .newPassword : .password)
                    .focused($foco, equals: .clave).onSubmit(enviar)
            }
            if let m = mensaje ?? modelo.cuenta.aviso {
                Text(m).font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true).transition(.opacity)
            }
            Button(action: enviar) {
                ZStack {
                    Text(nueva ? "Crear cuenta" : "Entrar").opacity(ocupado ? 0 : 1)
                    ProgressView().controlSize(.small).tint(Color.ahoraTexto).opacity(ocupado ? 1 : 0)
                }
                .font(.system(size: 16, weight: .semibold))
                .frame(maxWidth: ocupado ? 48 : .infinity).frame(height: 48)
                .foregroundStyle(Color.ahoraTexto).background(Color.ahora, in: .capsule).contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
            if Proyecto.clienteGoogle != nil {
                Button { hacer(entrarConGoogle) } label: {
                    Text("Continuar con Google").font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity).frame(height: 48).background(Color.tarjeta.opacity(0.8), in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain).opacity(ocupado ? 0 : 1)
            }
            HStack {
                Button(nueva ? "Ya tengo cuenta" : "Crear cuenta") { withAnimation(.suave) { nueva.toggle(); mensaje = nil } }
                Spacer()
                Button("He olvidado la contraseña") { hacer(recuperar) }.opacity(nueva ? 0 : 1).disabled(nueva)
            }
            .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 36).padding(.vertical, 40)
        .frame(width: 400)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .disabled(ocupado)
        .animation(.suave, value: ocupado)
        .animation(.suave, value: mensaje)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { foco = .correo }
    }

    private func campo<C: View>(_ titulo: String, @ViewBuilder _ contenido: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titulo).font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
            contenido().textFieldStyle(.plain).labelsHidden().font(.system(size: 15))
                .padding(.horizontal, 14).frame(height: 46)
                .background(Color.tarjeta.opacity(0.7), in: .rect(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary) }
        }
    }

    private func enviar() {
        let c = correo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { mensaje = ErrorAcceso.correoNoValido.texto; foco = .correo; return }
        guard !clave.isEmpty else { mensaje = "Escribe tu contraseña."; foco = .clave; return }
        hacer {
            if nueva { try await modelo.cuenta.crear(correo: c, clave: clave) } else { try await modelo.cuenta.entrar(correo: c, clave: clave) }
        }
    }

    private func recuperar() async throws {
        let c = correo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { throw ErrorAcceso.correoNoValido }
        try await modelo.cuenta.recuperar(correo: c)
        mensaje = "Si hay una cuenta con ese correo, te llegará un mensaje para cambiar la contraseña."
    }

    private func entrarConGoogle() async throws {
        guard let cliente = Proyecto.clienteGoogle else { return }
        let g = Google(cliente: cliente)
        do {
            let vuelta = try await web.authenticate(using: g.pagina, callback: .customScheme(g.esquema), additionalHeaderFields: [:])
            try await modelo.cuenta.entrar(google: try await g.pase(de: vuelta))
        } catch let e as ASWebAuthenticationSessionError where e.code == .canceledLogin {
            return
        }
    }

    private func hacer(_ accion: @escaping @MainActor () async throws -> Void) {
        guard !ocupado else { return }
        ocupado = true
        mensaje = nil
        Task {
            do { try await accion() } catch let e as ErrorAcceso { mensaje = e.texto } catch { mensaje = error.localizedDescription }
            ocupado = false
        }
    }
}

/// El logo «Línea», con las mismas medidas que en el prototipo.
struct LogoVista: View {
    var body: some View {
        Canvas { c, t in
            let gris = GraphicsContext.Shading.color(Color(.sRGB, red: 0.57, green: 0.60, blue: 0.65))
            func barra(_ x: Double, _ y: Double, _ ancho: Double, _ alto: Double) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: ancho, height: alto), cornerRadius: min(ancho, alto) / 2)
            }
            c.scaleBy(x: t.width / 540, y: t.height / 540)
            c.translateBy(x: -256, y: -242)
            c.fill(barra(315, 247, 30, 530), with: gris)
            c.fill(barra(452, 272, 250, 92), with: gris)
            c.fill(barra(452, 452, 330, 120), with: .color(.ahora))
            c.fill(barra(452, 660, 190, 92), with: gris)
            c.fill(barra(270, 452, 120, 120), with: .color(.accentColor))
        }
        .accessibilityLabel("Logo de Agendia")
    }
}
