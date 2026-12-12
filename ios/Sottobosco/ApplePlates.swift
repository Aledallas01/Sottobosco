import Foundation
import UIKit
import CoreImage
import Vision
#if canImport(ImagePlayground)
import ImagePlayground
#endif

/// Chi disegna le tavole illustrate.
enum PlateEngine: String, CaseIterable, Identifiable {
    case automatic, apple, gemini
    var id: String { rawValue }

    static let settingKey = "plateEngine"

    static var current: PlateEngine {
        PlateEngine(rawValue: UserDefaults.standard.string(forKey: settingKey) ?? "") ?? .automatic
    }

    /// true se, con le impostazioni attuali, la prossima tavola la disegna Apple.
    static var usesApple: Bool {
        switch current {
        case .apple: return true
        case .gemini: return false
        case .automatic: return ApplePlates.isSupported
        }
    }

    var title: String {
        switch self {
        case .automatic: return "Automatico"
        case .apple: return "Apple Intelligence"
        case .gemini: return "Gemini"
        }
    }
}

enum ApplePlateError: LocalizedError {
    case unsupported
    case noImage

    var errorDescription: String? {
        switch self {
        case .unsupported:
            return "Image Playground non è disponibile su questo iPhone: serve Apple Intelligence attiva. Puoi usare Gemini nelle Impostazioni."
        case .noImage:
            return "Apple Intelligence non ha restituito un'immagine. Riprova."
        }
    }
}

/// Tavole disegnate sull'iPhone con Image Playground (Apple Intelligence).
/// Su iOS 27 usa lo stile libero ".any", che segue la descrizione da tavola naturalistica;
/// prima di iOS 27 ripiega sullo stile "illustrazione". Lo sfondo viene poi rimosso con Vision.
enum ApplePlates {
    static var isSupported: Bool {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            return ImagePlaygroundViewController.isAvailable
        }
        #endif
        return false
    }

    static var status: String {
        guard isSupported else {
            return "Image Playground non è disponibile: serve un iPhone con Apple Intelligence attiva."
        }
        if #available(iOS 27.0, *) {
            return "Pronta: stile libero da tavola naturalistica, disegnato sull'iPhone."
        }
        return "Pronta, ma prima di iOS 27 è disponibile solo lo stile \"illustrazione\" di Apple."
    }

    static func illustrate(species: Species) async throws -> Data {
        #if canImport(ImagePlayground)
        if #available(iOS 18.4, *) {
            guard isSupported else { throw ApplePlateError.unsupported }
            let creator = try await ImageCreator()
            let style = pickStyle(from: creator.availableStyles)

            let description = """
            Antique 19th-century natural history plate of a single \(species.commonName) \
            (\(species.scientificName)), seen from directly above, centred and symmetrical, \
            legs and antennae spread like a pinned museum specimen. \(species.visualDescription) \
            Fine ink linework with delicate hatching, watercolour colouring, muted natural colours, \
            plain flat off-white background, no text, no shadow.
            """
            let concepts: [ImagePlaygroundConcept] = [
                .extracted(from: description, title: species.commonName),
                .text("vintage scientific insect illustration on plain white background"),
            ]

            var created: CGImage?
            for try await image in creator.images(for: concepts, style: style, limit: 1) {
                created = image.cgImage
                break
            }
            guard let cgImage = created else { throw ApplePlateError.noImage }

            // Scontorna l'insetto: la tavola si fonde con la carta come quelle di Gemini.
            let final = SubjectLifter.lift(cgImage) ?? cgImage
            guard let png = UIImage(cgImage: final).pngData() else { throw ApplePlateError.noImage }
            return png
        }
        #endif
        throw ApplePlateError.unsupported
    }

    #if canImport(ImagePlayground)
    @available(iOS 18.4, *)
    private static func pickStyle(from styles: [ImagePlaygroundStyle]) -> ImagePlaygroundStyle {
        if #available(iOS 27.0, *) {
            if styles.contains(.any) { return .any }
        }
        if styles.contains(.illustration) { return .illustration }
        return styles.first ?? .illustration
    }
    #endif
}

/// Rimuove lo sfondo tenendo solo il soggetto (lo stesso "scontorna" di Foto).
enum SubjectLifter {
    static func lift(_ image: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
            guard let observation = request.results?.first, !observation.allInstances.isEmpty else { return nil }
            let buffer = try observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: false
            )
            let ciImage = CIImage(cvPixelBuffer: buffer)
            return CIContext().createCGImage(ciImage, from: ciImage.extent)
        } catch {
            return nil
        }
    }

    /// Versione per dati PNG/JPEG (usata per le tavole di Gemini senza trasparenza).
    static func liftedPNG(from data: Data) -> Data? {
        guard let image = UIImage(data: data)?.cgImage, let lifted = lift(image) else { return nil }
        return UIImage(cgImage: lifted).pngData()
    }
}
