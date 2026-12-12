import Foundation

enum GeminiError: LocalizedError {
    case missingKey
    case http(Int, String)
    case noImage(String)
    case badResponse(String)

    var errorDescription: String? {
        switch self {
        case .missingKey:
            return "Manca la chiave API di Gemini: aggiungila nelle Impostazioni."
        case .http(let code, let message):
            return "Gemini ha risposto con un errore (\(code)): \(message)"
        case .noImage(let reason):
            return "Gemini non ha restituito un'illustrazione. \(reason)"
        case .badResponse(let reason):
            return "Risposta di Gemini non valida: \(reason)"
        }
    }
}

/// Client REST minimale per l'API Gemini (generateContent, v1beta).
struct GeminiClient {
    static let defaultVisionModel = "gemini-flash-latest"
    static let defaultImageModel = "gemini-nano-banana-3"

    static let visionModelKey = "visionModel"
    static let imageModelKey = "imageModel"

    var visionModel: String { Self.setting(Self.visionModelKey, fallback: Self.defaultVisionModel) }
    var imageModel: String { Self.setting(Self.imageModelKey, fallback: Self.defaultImageModel) }

    private static func setting(_ key: String, fallback: String) -> String {
        let value = UserDefaults.standard.string(forKey: key)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value.isEmpty ? fallback : value
    }

    // MARK: - Riconoscimento

    func identify(photoJPEG: Data, catalogNames: [String]) async throws -> Identification {
        let prompt = """
        You are an expert field entomologist helping a naturalist keep an illustrated notebook.
        Identify the insect (or other small arthropod such as a spider or woodlouse) in this photo, \
        taken during a nature walk, most likely in Italy or elsewhere in Europe.

        Rules:
        - scientificName: binomial Latin name of the species. If only the genus is certain, use "Genus sp.".
        - commonName, description, habitat, size and funFact: write them in Italian, short and friendly \
        (description max 2 sentences, funFact 1 sentence, size like "8–12 mm").
        - order and family: Latin names.
        - confidence: from 0 to 1.
        - visualDescription: in English, 1–3 sentences describing the typical adult of this species for a \
        scientific illustrator (body shape, colours, patterns, legs, antennae, wings). Describe the species, \
        not the photo (ignore background, angle and lighting).
        - matchedCatalogName: if the species is the same as one of these catalogue species, copy its \
        scientific name exactly; otherwise an empty string. Catalogue: \(catalogNames.joined(separator: "; ")).
        - If there is no arthropod in the photo, set isInsect to false, confidence to 0 and leave the other \
        text fields empty.
        """

        let stringFields = [
            "commonName", "scientificName", "order", "family", "description",
            "habitat", "size", "funFact", "visualDescription", "matchedCatalogName",
        ]
        var properties: [String: [String: String]] = [:]
        for field in stringFields { properties[field] = ["type": "STRING"] }
        properties["isInsect"] = ["type": "BOOLEAN"]
        properties["confidence"] = ["type": "NUMBER"]

        var schema: [String: Any] = [:]
        schema["type"] = "OBJECT"
        schema["properties"] = properties
        schema["required"] = stringFields + ["isInsect", "confidence"]

        let textPart: [String: Any] = ["text": prompt]
        let imagePart: [String: Any] = [
            "inline_data": ["mime_type": "image/jpeg", "data": photoJPEG.base64EncodedString()] as [String: String],
        ]
        let content: [String: Any] = ["role": "user", "parts": [textPart, imagePart]]

        var generationConfig: [String: Any] = [:]
        generationConfig["responseMimeType"] = "application/json"
        generationConfig["responseSchema"] = schema
        generationConfig["temperature"] = 0.2

        let body: [String: Any] = ["contents": [content], "generationConfig": generationConfig]

        let json = try await post(model: visionModel, body: body)
        var text = Self.parts(of: json)
            .filter { ($0["thought"] as? Bool) != true }
            .compactMap { $0["text"] as? String }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("```") {
            text = text
                .replacingOccurrences(of: "```json", with: "")
                .replacingOccurrences(of: "```", with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !text.isEmpty, let data = text.data(using: .utf8) else {
            throw GeminiError.badResponse(Self.blockReason(of: json) ?? "nessun testo")
        }
        do {
            return try JSONDecoder().decode(Identification.self, from: data)
        } catch {
            throw GeminiError.badResponse("JSON non leggibile")
        }
    }

    // MARK: - Tavola illustrata

    /// Lo stile è fisso e identico per ogni tavola; se c'è una tavola di riferimento la passiamo
    /// a Gemini perché copi tecnica e resa (non l'insetto).
    func illustrate(species: Species, styleReference: Data?) async throws -> Data {
        let model = imageModel
        let supportsTransparency = model.contains("nano-banana-3")

        let background = supportsTransparency
            ? "BACKGROUND: fully transparent. No paper texture, no shadow, no frame, no vignette."
            : "BACKGROUND: perfectly flat, plain warm off-white (#F3EFE9) with no texture, no shadow, no frame."

        var prompt = """
        Antique natural-history plate illustration of a single specimen: \(species.commonName) \
        (\(species.scientificName)), order \(species.order), family \(species.family).
        Specimen appearance: \(species.visualDescription)

        STYLE (follow exactly, it must be identical for every plate of this series): hand-painted \
        19th-century scientific entomology plate, fine black ink linework with delicate hatching, \
        coloured with layered watercolour and gouache; rich but slightly muted natural colours; \
        soft even light from the top left with small glossy highlights on hard surfaces; \
        anatomically accurate, every leg segment, tarsus, antenna and hair visible; \
        realistic proportions, no cartoon, no stylisation, no 3D render look.

        COMPOSITION: strict top-down dorsal view, specimen perfectly centred and bilaterally symmetrical, \
        legs and antennae neatly spread as in a pinned museum specimen (wings fully open for butterflies, \
        moths, dragonflies and other winged insects), filling about 80% of the square frame, nothing cropped.

        \(background)
        NO text, labels, letters, numbers, pins, scale bars, signatures or watermarks.
        """

        var parts: [[String: Any]] = []
        if let styleReference {
            prompt += """


            The attached image is the reference plate of this series. Copy its drawing technique, \
            line weight, colour treatment, level of detail, lighting and framing exactly, \
            but draw the new species described above. Do not reproduce the insect of the reference.
            """
            let textPart: [String: Any] = ["text": prompt]
            let inline: [String: String] = ["mime_type": "image/png", "data": styleReference.base64EncodedString()]
            let imagePart: [String: Any] = ["inline_data": inline]
            parts.append(textPart)
            parts.append(imagePart)
        } else {
            let textPart: [String: Any] = ["text": prompt]
            parts.append(textPart)
        }

        var imageConfig: [String: String] = ["aspectRatio": "1:1"]
        if supportsTransparency {
            imageConfig["background"] = "TRANSPARENT"
            imageConfig["imageSize"] = "1K"
        }

        var generationConfig: [String: Any] = [:]
        generationConfig["responseModalities"] = ["TEXT", "IMAGE"]
        generationConfig["imageConfig"] = imageConfig

        let content: [String: Any] = ["role": "user", "parts": parts]
        let body: [String: Any] = ["contents": [content], "generationConfig": generationConfig]

        let json = try await post(model: model, body: body)
        let images = Self.parts(of: json)
            .filter { ($0["thought"] as? Bool) != true }
            .compactMap { part -> Data? in
                let inline = (part["inlineData"] as? [String: Any]) ?? (part["inline_data"] as? [String: Any])
                guard let b64 = inline?["data"] as? String else { return nil }
                return Data(base64Encoded: b64)
            }
        guard let image = images.last else {
            throw GeminiError.noImage(Self.blockReason(of: json) ?? "Riprova tra poco.")
        }
        return image
    }

    // MARK: - HTTP

    private func post(model: String, body: [String: Any]) async throws -> [String: Any] {
        guard let key = Keychain.apiKey, !key.isEmpty else { throw GeminiError.missingKey }
        let escaped = model.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? model
        guard let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(escaped):generateContent") else {
            throw GeminiError.badResponse("nome del modello non valido")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let json = ((try? JSONSerialization.jsonObject(with: data)) as? [String: Any]) ?? [:]
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let message = ((json["error"] as? [String: Any])?["message"] as? String)
                ?? String(decoding: data.prefix(300), as: UTF8.self)
            throw GeminiError.http(status, message)
        }
        return json
    }

    private static func parts(of json: [String: Any]) -> [[String: Any]] {
        guard let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { return [] }
        return parts
    }

    private static func blockReason(of json: [String: Any]) -> String? {
        if let feedback = json["promptFeedback"] as? [String: Any], let reason = feedback["blockReason"] as? String {
            return "Richiesta bloccata (\(reason))."
        }
        if let candidates = json["candidates"] as? [[String: Any]],
           let reason = candidates.first?["finishReason"] as? String, reason != "STOP" {
            return "Motivo: \(reason)."
        }
        return nil
    }
}
