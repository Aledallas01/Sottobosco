import Foundation
import UIKit
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Quale motore riconosce l'insetto.
enum RecognitionEngine: String, CaseIterable, Identifiable {
    case automatic, apple, gemini
    var id: String { rawValue }

    static let settingKey = "recognitionEngine"

    static var current: RecognitionEngine {
        RecognitionEngine(rawValue: UserDefaults.standard.string(forKey: settingKey) ?? "") ?? .automatic
    }

    var title: String {
        switch self {
        case .automatic: return "Automatico"
        case .apple: return "Apple Intelligence"
        case .gemini: return "Gemini"
        }
    }
}

/// Chi ha effettivamente riconosciuto l'insetto.
enum RecognitionSource: Equatable {
    case apple
    case gemini

    var label: String {
        switch self {
        case .apple: return "Apple Intelligence · sul dispositivo"
        case .gemini: return "Gemini"
        }
    }
}

enum AppleIntelligenceError: LocalizedError {
    case unavailable(String)

    var errorDescription: String? {
        switch self {
        case .unavailable(let reason): return "Apple Intelligence non è disponibile: \(reason)"
        }
    }
}

/// Riconoscimento sul dispositivo con il modello di Apple (Foundation Models, iOS 27+:
/// il modello accetta immagini). Niente rete, niente chiave, risposta in pochi secondi.
enum AppleIntelligence {
    /// true se il modello di sistema è pronto e sa leggere le immagini.
    static var canRecognize: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            let model = SystemLanguageModel.default
            return model.isAvailable && model.capabilities.contains(.vision)
        }
        #endif
        return false
    }

    /// Spiegazione leggibile dello stato, per le impostazioni.
    static var status: String {
        #if canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            let model = SystemLanguageModel.default
            switch model.availability {
            case .available:
                return model.capabilities.contains(.vision)
                    ? "Pronta: il riconoscimento avviene sull'iPhone."
                    : "Il modello di questo iPhone non legge le immagini."
            case .unavailable(let reason):
                switch reason {
                case .deviceNotEligible:
                    return "Questo iPhone non supporta Apple Intelligence."
                case .appleIntelligenceNotEnabled:
                    return "Attiva Apple Intelligence in Impostazioni › Apple Intelligence e Siri."
                case .modelNotReady:
                    return "Il modello si sta ancora scaricando. Riprova più tardi."
                @unknown default:
                    return "Non disponibile al momento."
                }
            @unknown default:
                return "Non disponibile al momento."
            }
        }
        #endif
        return "Serve iOS 27 su un iPhone compatibile con Apple Intelligence."
    }

    static func identify(_ image: UIImage, catalogNames: [String]) async throws -> Identification {
        #if canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            guard canRecognize else { throw AppleIntelligenceError.unavailable(status) }
            // Ridisegnare l'immagine la raddrizza: così il CGImage ha già l'orientamento giusto.
            guard let cgImage = image.downscaled(maxDimension: 768).cgImage else {
                throw GeminiError.badResponse("foto non leggibile")
            }
            return try await OnDeviceRecognizer.identify(cgImage: cgImage, catalogNames: catalogNames)
        }
        #endif
        throw AppleIntelligenceError.unavailable(status)
    }
}

#if canImport(FoundationModels)
@available(iOS 27.0, *)
@Generable
struct OnDeviceIdentification {
    @Guide(description: "true if the photo shows an insect or another small arthropod, false otherwise")
    var isInsect: Bool
    @Guide(description: "Common name in Italian, e.g. Coccinella dai sette punti")
    var commonName: String
    @Guide(description: "Binomial Latin name, e.g. Coccinella septempunctata. Use 'Genus sp.' if unsure of the species")
    var scientificName: String
    @Guide(description: "Order, Latin name, e.g. Coleoptera")
    var order: String
    @Guide(description: "Family, Latin name, e.g. Coccinellidae")
    var family: String
    @Guide(description: "How sure you are, from 0 to 1")
    var confidence: Double
    @Guide(description: "Short description in Italian, max 2 sentences")
    var summary: String
    @Guide(description: "Typical habitat in Italian, one short sentence")
    var habitat: String
    @Guide(description: "Typical adult size, e.g. 8–12 mm")
    var size: String
    @Guide(description: "One curious fact in Italian, one sentence")
    var funFact: String
    @Guide(description: "In English, 1–2 sentences describing the typical adult's body shape, colours and patterns for a scientific illustrator")
    var visualDescription: String
    @Guide(description: "Exact scientific name from the catalogue list if it is the same species, otherwise an empty string")
    var matchedCatalogName: String
}

@available(iOS 27.0, *)
enum OnDeviceRecognizer {
    static func identify(cgImage: CGImage, catalogNames: [String]) async throws -> Identification {
        let instructions = """
        You are an expert field entomologist. Identify the insect or small arthropod in the photo, \
        taken on a nature walk in Italy or Europe. Write commonName, description, habitat and funFact in Italian. \
        Catalogue of known species: \(catalogNames.joined(separator: "; ")).
        """
        let session = LanguageModelSession(instructions: instructions)
        let response = try await session.respond(
            generating: OnDeviceIdentification.self,
            includeSchemaInPrompt: true
        ) {
            "Identify the creature in this photo."
            Attachment<ImageAttachmentContent>(cgImage)
        }
        let r = response.content
        return Identification(
            isInsect: r.isInsect,
            commonName: r.commonName,
            scientificName: r.scientificName,
            order: r.order,
            family: r.family,
            confidence: min(max(r.confidence, 0), 1),
            description: r.summary,
            habitat: r.habitat,
            size: r.size,
            funFact: r.funFact,
            visualDescription: r.visualDescription,
            matchedCatalogName: r.matchedCatalogName
        )
    }
}
#endif
