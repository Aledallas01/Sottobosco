import Foundation
import CoreLocation

/// Una specie della guida: arriva dal catalogo iniziale o viene scoperta con una foto.
struct Species: Codable, Identifiable, Hashable {
    var id: String               // chiave normalizzata dal nome scientifico
    var scientificName: String
    var commonName: String
    var order: String
    var family: String
    var description: String
    var habitat: String
    var size: String
    var funFact: String
    var visualDescription: String // in inglese, per l'illustratore AI
    var fromCatalog: Bool

    /// "Coccinella  Septempunctata L." -> "coccinella septempunctata"
    static func key(for scientificName: String) -> String {
        let cleaned = scientificName
            .lowercased()
            .replacingOccurrences(of: "(", with: " ")
            .replacingOccurrences(of: ")", with: " ")
            .split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
            .map(String.init)
        let words = Array(cleaned.prefix(2))
        return words.joined(separator: " ")
    }

    var fileStem: String {
        id.replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: "/", with: "-")
    }
}

/// Un avvistamento: la tua foto, dove e quando, e le tue note.
struct Sighting: Codable, Identifiable, Hashable {
    var id: UUID
    var speciesID: String
    var date: Date
    var placeName: String
    var latitude: Double?
    var longitude: Double?
    var notes: String
    var photoFile: String
    var confidence: Double?

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

/// Quello che Gemini restituisce analizzando la foto.
struct Identification: Codable, Equatable {
    var isInsect: Bool
    var commonName: String
    var scientificName: String
    var order: String
    var family: String
    var confidence: Double
    var description: String
    var habitat: String
    var size: String
    var funFact: String
    var visualDescription: String
    var matchedCatalogName: String
}

/// Stato della tavola illustrata di una specie.
enum PlateState: Equatable {
    case idle
    case generating
    case failed(String)
}
