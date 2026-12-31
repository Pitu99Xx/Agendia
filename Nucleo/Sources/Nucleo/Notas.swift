import Foundation

/// Las notas y el enlace se escriben en el mismo sitio. En un evento, si la primera línea es solo un enlace,
/// se guarda en su campo URL, que es donde lo buscan Calendario y las demás apps.
public enum Notas {
    /// Lo que se ve y se edita.
    public static func juntar(_ notas: String?, _ enlace: URL?) -> String {
        let n = notas ?? ""
        guard let u = enlace?.absoluteString, !n.contains(u) else { return n }
        return n.isEmpty ? u : u + "\n" + n
    }

    /// Un enlace que ya estaba se conserva mientras siga escrito en alguna parte.
    public static func separar(_ texto: String, antes: URL?) -> (notas: String?, enlace: URL?) {
        let partes = texto.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let primera = (partes.first ?? "").trimmingCharacters(in: .whitespaces)
        if let u = primera == antes?.absoluteString ? antes : solo(primera) {
            return (partes.count > 1 ? lleno(partes[1]) : nil, u)
        }
        return (lleno(texto), antes.flatMap { texto.contains($0.absoluteString) ? $0 : nil })
    }

    private static func lleno(_ t: String) -> String? { t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : t }

    private static func solo(_ t: String) -> URL? {
        guard let h = hallar(t).first, h.0 == t else { return nil }
        return h.1
    }

    /// Solo páginas web: un enlace de otro tipo, llegado en una invitación, no se ofrece para abrir.
    public static func enlaces(_ texto: String) -> [URL] {
        var salida: [URL] = []
        for (_, u) in hallar(texto) where !salida.contains(u) { salida.append(u) }
        return salida
    }

    /// Dónde está cada enlace dentro del texto.
    public static func trozos(_ texto: String) -> [(sitio: NSRange, enlace: URL)] {
        let t = texto as NSString
        var desde = 0
        return hallar(texto).compactMap { s, u in
            let r = t.range(of: s, range: NSRange(location: desde, length: t.length - desde))
            guard r.location != NSNotFound else { return nil }
            desde = NSMaxRange(r)
            return (r, u)
        }
    }

    private static let patron = try! NSRegularExpression(pattern: #"(?<![\w@/.])(?:https?://|www\.)[^\s<>"'«»]+"#, options: .caseInsensitive)

    private static func hallar(_ texto: String) -> [(String, URL)] {
        let t = texto as NSString
        return patron.matches(in: texto, range: NSRange(location: 0, length: t.length)).compactMap { m in
            var s = t.substring(with: m.range)
            // El punto o el paréntesis con que acaba la frase no son del enlace.
            while let c = s.last, ".,;:!?…".contains(c) || c == ")" && !s.contains("(") || c == "]" && !s.contains("[") { s.removeLast() }
            guard let u = URL(string: s.lowercased().hasPrefix("www.") ? "https://" + s : s), u.host?.contains(".") == true else { return nil }
            return (s, u)
        }
    }
}

extension Elemento {
    /// Páginas que se pueden abrir desde su ficha. La marca de un bloque no es una.
    public var enlaces: [URL] {
        let propio = enlace.flatMap { ["http", "https"].contains($0.scheme?.lowercased()) ? $0 : nil }
        return ([propio].compactMap { $0 } + Notas.enlaces([lugar, notas].compactMap { $0 }.joined(separator: "\n"))).reduce(into: []) { if !$0.contains($1) { $0.append($1) } }
    }

    /// El enlace de la reunión, esté en la URL, en el lugar o en las notas.
    public var videollamada: URL? { enlaces.first(where: Videollamada.es) }
}

public enum Videollamada {
    private static let sitios: [(sitio: String, camino: String)] = [
        ("meet.google.com", "/"), ("zoom.us", "/j/"), ("zoom.us", "/my/"), ("zoom.us", "/w/"), ("teams.microsoft.com", "/l/meetup-join"), ("teams.microsoft.com", "/meet/"),
        ("teams.live.com", "/meet"), ("webex.com", "/"), ("facetime.apple.com", "/join"), ("whereby.com", "/"), ("meet.jit.si", "/"), ("gotomeet.me", "/"), ("meet.goto.com", "/"), ("bluejeans.com", "/"),
    ]

    public static func es(_ u: URL) -> Bool {
        guard let host = u.host?.lowercased() else { return false }
        // El correo de Outlook envuelve los enlaces en uno suyo, que lleva dentro el de verdad.
        if host.hasSuffix("safelinks.protection.outlook.com") {
            let dentro = URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name.lowercased() == "url" }?.value
            return dentro.flatMap(URL.init(string:)).map { !($0.host?.lowercased().hasSuffix("safelinks.protection.outlook.com") ?? true) && es($0) } ?? false
        }
        return u.path.count > 1 && sitios.contains { (host == $0.sitio || host.hasSuffix("." + $0.sitio)) && u.path.hasPrefix($0.camino) }
    }
}
