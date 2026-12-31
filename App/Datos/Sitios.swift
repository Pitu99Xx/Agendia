import EventKit
import MapKit
import Nucleo
import Observation
import SwiftUI

/// Los sitios de Apple Maps. Se guardan en el evento como los guarda Calendario, con su ficha del mapa,
/// para que Mapas los ofrezca en el iPhone y en el coche.
@MainActor
enum Sitios {
    /// Todo lo que Mapas sabe de cada punto. El resto de la app solo maneja el nombre y las coordenadas.
    private static var enteros: [Punto: EKStructuredLocation] = [:]
    /// Más o menos dónde está el Mac, para que salga antes lo de cerca.
    static var cerca: CLLocationCoordinate2D?

    static func recordar(_ s: EKStructuredLocation?) {
        guard let s, let c = s.geoLocation?.coordinate, let copia = s.copy() as? EKStructuredLocation else { return }
        enteros[Punto(latitud: c.latitude, longitud: c.longitude)] = copia
    }

    static func lugar(_ m: MKMapItem, _ nombre: String) -> Lugar {
        let s = EKStructuredLocation(mapItem: m)
        s.geoLocation = s.geoLocation ?? m.location
        recordar(s)
        let c = s.geoLocation!.coordinate
        return Lugar(nombre: m.name ?? nombre, direccion: m.address?.fullAddress ?? "", punto: Punto(latitud: c.latitude, longitud: c.longitude))
    }

    /// Lo que se escribe en el evento. El título es el texto entero: es lo que ven las cuentas que no guardan el punto.
    static func para(_ l: Lugar) -> EKStructuredLocation {
        let s = l.punto.flatMap { enteros[$0]?.copy() as? EKStructuredLocation } ?? EKStructuredLocation(title: l.texto)
        s.title = l.texto
        if let p = l.punto, s.geoLocation == nil { s.geoLocation = CLLocation(latitude: p.latitud, longitude: p.longitud) }
        return s
    }

    // MARK: Usados

    private struct Usado: Codable { var texto: String; var latitud, longitud: Double }

    /// Los últimos que se han elegido. Se quedan en este Mac.
    static var usados: [Lugar] {
        (UserDefaults.standard.array(forKey: "lugares") as? [Data] ?? []).compactMap { try? JSONDecoder().decode(Usado.self, from: $0) }
            .map { Lugar(texto: $0.texto, punto: Punto(latitud: $0.latitud, longitud: $0.longitud)) }
    }
    static func usar(_ l: Lugar) {
        guard l.punto != nil else { return }
        let lista = ([l] + usados.filter { $0.texto != l.texto }).prefix(4)
        UserDefaults.standard.set(lista.compactMap { x in x.punto.flatMap { try? JSONEncoder().encode(Usado(texto: x.texto, latitud: $0.latitud, longitud: $0.longitud)) } }, forKey: "lugares")
    }
}

/// Las sugerencias de Apple Maps mientras se escribe.
@MainActor @Observable
final class BuscaSitios: NSObject, MKLocalSearchCompleterDelegate {
    private(set) var salen: [MKLocalSearchCompletion] = []
    private(set) var buscando = false
    @ObservationIgnored private lazy var sugiere: MKLocalSearchCompleter = {
        let s = MKLocalSearchCompleter()
        s.delegate = self
        s.resultTypes = [.address, .pointOfInterest]
        if let c = Sitios.cerca { s.region = MKCoordinateRegion(center: c, latitudinalMeters: 60_000, longitudinalMeters: 60_000) }
        return s
    }()

    func buscar(_ t: String) {
        let t = t.trimmingCharacters(in: .whitespaces)
        guard t.count > 1 else { if buscando || !salen.isEmpty { sugiere.cancel(); sugiere.queryFragment = "" }; buscando = false; return poner([]) }
        buscando = true
        sugiere.queryFragment = t
    }

    /// Una sugerencia es solo un nombre: el punto hay que pedirlo.
    func resolver(_ s: MKLocalSearchCompletion) async -> Lugar? {
        let r = try? await MKLocalSearch(request: MKLocalSearch.Request(completion: s)).start()
        return r?.mapItems.first.map { Sitios.lugar($0, s.title) }
    }

    private func poner(_ s: [MKLocalSearchCompletion]) { withAnimation(.suave) { salen = s } }

    nonisolated func completerDidUpdateResults(_ c: MKLocalSearchCompleter) {
        MainActor.assumeIsolated {
            buscando = false
            // La respuesta puede llegar cuando ya se ha borrado lo escrito.
            poner(sugiere.queryFragment.count > 1 ? Array(sugiere.results.prefix(4)) : [])
        }
    }
    nonisolated func completer(_ c: MKLocalSearchCompleter, didFailWithError e: any Error) { MainActor.assumeIsolated { buscando = false; poner([]) } }
}
