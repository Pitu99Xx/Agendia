import CoreLocation
import Nucleo
import Observation
import SwiftUI

/// El tiempo, de Open-Meteo: gratuito y sin cuenta. Solo sale de aquí una posición redondeada a unos diez kilómetros.
/// Sin permiso de ubicación o sin internet, Hoy se queda como estaba.
@MainActor @Observable
final class Meteo {
    private(set) var tiempo: Tiempo?
    @ObservationIgnored private let sitio = Sitio()
    @ObservationIgnored private var lugar: (donde: CLLocationCoordinate2D, cuando: Date)?
    @ObservationIgnored private var ultimo = Date.distantPast
    @ObservationIgnored private var ocupado = false
    static let web = URL(string: "https://open-meteo.com/")!

    /// Se puede llamar a menudo: pregunta una vez por hora y, si falla, a los diez minutos.
    func refrescar() {
        guard !ocupado, ultimo.timeIntervalSinceNow < -3600 else { return }
        ocupado = true
        Task {
            defer { ocupado = false }
            do {
                if lugar.map({ $0.cuando.timeIntervalSinceNow < -3 * 3600 }) ?? true {
                    if let d = await sitio.pedir() { lugar = (d, .now); Sitios.cerca = d }
                }
                guard let d = lugar?.donde else { throw CancellationError() }
                let (datos, r) = try await Self.red.data(from: Tiempo.direccion(latitud: d.latitude, longitud: d.longitude))
                guard (r as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
                let nuevo = try Tiempo(datos)
                withAnimation(.suave) { tiempo = nuevo }
                ultimo = .now
            } catch { ultimo = .now - 3000 }
        }
    }

    private static let red: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.httpShouldSetCookies = false; c.timeoutIntervalForRequest = 15
        return URLSession(configuration: c)
    }()

    /// Pide la posición una vez. La primera, macOS pregunta.
    private final class Sitio: NSObject, CLLocationManagerDelegate {
        private let gestor = CLLocationManager()
        private var espera: CheckedContinuation<CLLocationCoordinate2D?, Never>?

        override init() {
            super.init()
            gestor.delegate = self
            gestor.desiredAccuracy = kCLLocationAccuracyThreeKilometers
        }

        func pedir() async -> CLLocationCoordinate2D? {
            guard espera == nil else { return nil }
            return await withCheckedContinuation { c in espera = c; seguir() }
        }

        private func seguir() {
            guard espera != nil else { return }
            switch gestor.authorizationStatus {
            case .notDetermined: gestor.requestWhenInUseAuthorization()
            case .denied, .restricted: dar(nil)
            default: gestor.requestLocation()
            }
        }

        private func dar(_ d: CLLocationCoordinate2D?) { espera?.resume(returning: d); espera = nil }

        nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
            MainActor.assumeIsolated { if gestor.authorizationStatus != .notDetermined { seguir() } }
        }
        nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations l: [CLLocation]) {
            let d = l.last?.coordinate
            MainActor.assumeIsolated { dar(d) }
        }
        nonisolated func locationManager(_ m: CLLocationManager, didFailWithError e: any Error) { MainActor.assumeIsolated { dar(nil) } }
    }
}

/// Discreto, al final de la raya de cada parte del día. Lleva a la web del servicio, que pide que se le cite.
struct TiempoParte: View {
    let t: Tiempo.Parte
    let noche: Bool

    var body: some View {
        Link(destination: Meteo.web) {
            HStack(spacing: 5) {
                Image(systemName: icono).font(.system(size: 13, weight: .medium)).contentTransition(.symbolEffect(.replace))
                Rueda("\(t.grados)°").font(.system(size: 13)).monospacedDigit()
            }
            .foregroundStyle(.secondary).fixedSize().contentShape(.rect)
        }
        .buttonStyle(.plain).help("\(t.cielo.nombre) · Datos de Open-Meteo.com")
        .accessibilityLabel("\(t.cielo.nombre), \(t.grados) grados")
    }

    private var icono: String {
        switch t.cielo {
        case .despejado: noche ? "moon" : "sun.max"
        case .nubes: noche ? "cloud.moon" : "cloud.sun"
        case .cubierto: "cloud"
        case .niebla: "cloud.fog"
        case .lluvia: "cloud.rain"
        case .nieve: "cloud.snow"
        case .tormenta: "cloud.bolt.rain"
        }
    }
}
