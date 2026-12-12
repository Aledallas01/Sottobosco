import SwiftUI
import UIKit

/// Tutti i dati dell'app: specie, avvistamenti, foto e tavole illustrate (salvati su disco).
@MainActor
final class Store: ObservableObject {
    @Published private(set) var species: [String: Species] = [:]
    @Published private(set) var sightings: [Sighting] = []
    @Published private(set) var favorites: Set<String> = []
    @Published private(set) var plateStates: [String: PlateState] = [:]
    /// Cambia ogni volta che una tavola viene creata, per aggiornare le viste.
    @Published private(set) var plateVersion = 0

    static let useStyleAnchorKey = "useStyleAnchor"

    let gemini = GeminiClient()

    private var discovered: [String: Species] = [:]
    private var plateCache: [String: UIImage] = [:]
    private var photoCache: [String: UIImage] = [:]
    private var plateTasks: [String: Task<Void, Never>] = [:]

    private let fm = FileManager.default
    private let root: URL

    private struct Persisted: Codable {
        var discovered: [Species]
        var sightings: [Sighting]
        var favorites: [String]
    }

    init() {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )) ?? FileManager.default.temporaryDirectory
        root = base.appendingPathComponent("Sottobosco", isDirectory: true)
        try? fm.createDirectory(at: platesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: photosDir, withIntermediateDirectories: true)
        load()
    }

    // MARK: - Percorsi

    private var platesDir: URL { root.appendingPathComponent("plates", isDirectory: true) }
    private var photosDir: URL { root.appendingPathComponent("photos", isDirectory: true) }
    private var dataURL: URL { root.appendingPathComponent("taccuino.json") }
    private var anchorURL: URL { root.appendingPathComponent("style-reference.png") }

    private func plateURL(_ sp: Species) -> URL { platesDir.appendingPathComponent(sp.fileStem + ".png") }

    // MARK: - Caricamento e salvataggio

    private func load() {
        var all: [String: Species] = [:]
        for sp in Catalog.species { all[sp.id] = sp }
        if let data = try? Data(contentsOf: dataURL),
           let saved = try? JSONDecoder().decode(Persisted.self, from: data) {
            for sp in saved.discovered {
                discovered[sp.id] = sp
                if all[sp.id] == nil { all[sp.id] = sp }
            }
            sightings = saved.sightings
            favorites = Set(saved.favorites)
        }
        species = all
    }

    private func save() {
        let persisted = Persisted(
            discovered: Array(discovered.values),
            sightings: sightings,
            favorites: Array(favorites)
        )
        if let data = try? JSONEncoder().encode(persisted) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    // MARK: - Viste sui dati

    /// Tutte le specie della guida: prima quelle del catalogo, poi le scoperte.
    var guideSpecies: [Species] {
        let catalog = Catalog.species.compactMap { species[$0.id] }
        let extra = species.values.filter { !$0.fromCatalog }.sorted { $0.commonName < $1.commonName }
        return catalog + extra
    }

    /// Specie avvistate almeno una volta, dalla più recente.
    var collectedSpecies: [Species] {
        var latest: [String: Date] = [:]
        for s in sightings {
            if let d = latest[s.speciesID], d >= s.date { continue }
            latest[s.speciesID] = s.date
        }
        return latest
            .sorted { $0.value > $1.value }
            .compactMap { species[$0.key] }
    }

    var sortedSightings: [Sighting] { sightings.sorted { $0.date > $1.date } }

    func sightings(of speciesID: String) -> [Sighting] {
        sightings.filter { $0.speciesID == speciesID }.sorted { $0.date > $1.date }
    }

    func isCollected(_ speciesID: String) -> Bool { sightings.contains { $0.speciesID == speciesID } }

    func isFavorite(_ speciesID: String) -> Bool { favorites.contains(speciesID) }

    func toggleFavorite(_ speciesID: String) {
        if favorites.contains(speciesID) { favorites.remove(speciesID) } else { favorites.insert(speciesID) }
        save()
    }

    // MARK: - Avvistamenti

    /// La specie corrispondente all'identificazione: quella del database se esiste,
    /// altrimenti una nuova (non ancora salvata, finché non registri l'avvistamento).
    func candidateSpecies(for id: Identification) -> Species {
        let matched = id.matchedCatalogName.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Species.key(for: matched.isEmpty ? id.scientificName : matched)
        if let existing = species[key] { return existing }

        return Species(
            id: key,
            scientificName: id.scientificName,
            commonName: id.commonName.isEmpty ? id.scientificName : id.commonName,
            order: id.order,
            family: id.family,
            description: id.description,
            habitat: id.habitat,
            size: id.size,
            funFact: id.funFact,
            visualDescription: id.visualDescription,
            fromCatalog: false
        )
    }

    func isKnown(_ sp: Species) -> Bool { species[sp.id] != nil }

    /// Aggiunge al database una specie scoperta (se non c'è già).
    @discardableResult
    func register(_ sp: Species) -> Species {
        if let existing = species[sp.id] { return existing }
        discovered[sp.id] = sp
        species[sp.id] = sp
        save()
        return sp
    }

    @discardableResult
    func addSighting(
        species sp: Species, photo: UIImage, date: Date, placeName: String,
        latitude: Double?, longitude: Double?, notes: String, confidence: Double?
    ) -> Sighting {
        let id = UUID()
        let file = id.uuidString + ".jpg"
        if let data = photo.downscaled(maxDimension: 2000).jpegData(compressionQuality: 0.85) {
            try? data.write(to: photosDir.appendingPathComponent(file), options: .atomic)
        }
        let sighting = Sighting(
            id: id, speciesID: sp.id, date: date, placeName: placeName,
            latitude: latitude, longitude: longitude, notes: notes,
            photoFile: file, confidence: confidence
        )
        sightings.append(sighting)
        save()
        return sighting
    }

    func updateSighting(_ sighting: Sighting) {
        guard let i = sightings.firstIndex(where: { $0.id == sighting.id }) else { return }
        sightings[i] = sighting
        save()
    }

    func deleteSighting(_ sighting: Sighting) {
        sightings.removeAll { $0.id == sighting.id }
        try? fm.removeItem(at: photosDir.appendingPathComponent(sighting.photoFile))
        photoCache[sighting.photoFile] = nil
        save()
    }

    func photo(for sighting: Sighting) -> UIImage? {
        if let cached = photoCache[sighting.photoFile] { return cached }
        guard let image = UIImage(contentsOfFile: photosDir.appendingPathComponent(sighting.photoFile).path) else {
            return nil
        }
        photoCache[sighting.photoFile] = image
        return image
    }

    // MARK: - Tavole illustrate

    func plate(for sp: Species) -> UIImage? {
        if let cached = plateCache[sp.id] { return cached }
        guard let image = UIImage(contentsOfFile: plateURL(sp).path) else { return nil }
        plateCache[sp.id] = image
        return image
    }

    func hasPlate(_ sp: Species) -> Bool {
        plateCache[sp.id] != nil || fm.fileExists(atPath: plateURL(sp).path)
    }

    func plateState(_ sp: Species) -> PlateState { plateStates[sp.id] ?? .idle }

    var useStyleAnchor: Bool {
        UserDefaults.standard.object(forKey: Self.useStyleAnchorKey) as? Bool ?? true
    }

    var hasStyleAnchor: Bool { fm.fileExists(atPath: anchorURL.path) }

    func resetStyleAnchor() {
        try? fm.removeItem(at: anchorURL)
    }

    /// Usa la tavola di questa specie come riferimento di stile per tutte le prossime.
    func useAsStyleAnchor(_ sp: Species) {
        guard let data = try? Data(contentsOf: plateURL(sp)) else { return }
        try? data.write(to: anchorURL, options: .atomic)
    }

    /// Se la specie non ha ancora la sua tavola, la disegna ora
    /// (con Apple Intelligence sull'iPhone o con Gemini, secondo le impostazioni).
    func ensurePlate(for sp: Species, force: Bool = false) {
        if !force && hasPlate(sp) { return }
        if plateTasks[sp.id] != nil { return }
        let useApple = PlateEngine.usesApple
        if !useApple && !Keychain.hasKey {
            plateStates[sp.id] = .failed(GeminiError.missingKey.localizedDescription)
            return
        }
        plateStates[sp.id] = .generating
        plateTasks[sp.id] = Task { [weak self] in
            await self?.generatePlate(sp, useApple: useApple)
        }
    }

    /// Ridisegna tutte le tavole esistenti con il motore attuale, una alla volta.
    func redrawAllPlates() {
        let list = guideSpecies.filter { hasPlate($0) && plateTasks[$0.id] == nil }
        let useApple = PlateEngine.usesApple
        if !useApple && !Keychain.hasKey { return }
        for sp in list { plateStates[sp.id] = .generating }
        Task { [weak self] in
            for sp in list {
                guard let self else { return }
                if self.plateTasks[sp.id] != nil { continue }
                let task = Task { await self.generatePlate(sp, useApple: useApple) }
                self.plateTasks[sp.id] = task
                await task.value
            }
        }
    }

    /// Image Playground lavora meglio una richiesta alla volta: le mettiamo in fila.
    private var appleQueue: Task<Void, Never>?

    private func generatePlate(_ sp: Species, useApple: Bool) async {
        plateStates[sp.id] = .generating
        do {
            var data: Data
            if useApple {
                let previous = appleQueue
                let job = Task { () async throws -> Data in
                    await previous?.value
                    return try await ApplePlates.illustrate(species: sp)
                }
                appleQueue = Task { _ = try? await job.value }
                data = try await job.value
            } else {
                let anchor: Data? = useStyleAnchor ? (try? Data(contentsOf: anchorURL)) : nil
                data = try await gemini.illustrate(species: sp, styleReference: anchor)
                // Modelli senza trasparenza: scontorniamo l'insetto.
                if !gemini.imageModel.contains("nano-banana-3") {
                    let raw = data
                    if let lifted = await Task.detached(operation: { SubjectLifter.liftedPNG(from: raw) }).value {
                        data = lifted
                    }
                }
                // La prima tavola di Gemini diventa il riferimento di stile per le altre.
                if !fm.fileExists(atPath: anchorURL.path) {
                    try? data.write(to: anchorURL, options: .atomic)
                }
            }
            try data.write(to: plateURL(sp), options: .atomic)
            plateCache[sp.id] = UIImage(data: data)
            plateStates[sp.id] = .idle
            plateVersion += 1
        } catch {
            plateStates[sp.id] = .failed(error.localizedDescription)
        }
        plateTasks[sp.id] = nil
    }

    // MARK: - Riconoscimento

    /// Motore che verrà usato con le impostazioni attuali.
    func plannedSource(override: RecognitionEngine? = nil) -> RecognitionSource {
        switch override ?? RecognitionEngine.current {
        case .gemini: return .gemini
        case .apple: return .apple
        case .automatic: return AppleIntelligence.canRecognize ? .apple : .gemini
        }
    }

    /// Riconosce l'insetto. In automatico prova prima Apple Intelligence (sul dispositivo, veloce)
    /// e se non è disponibile o fallisce passa a Gemini.
    func identify(_ image: UIImage, engine override: RecognitionEngine? = nil) async throws -> (Identification, RecognitionSource) {
        let names = Catalog.species.map { $0.scientificName }
        let engine = override ?? RecognitionEngine.current

        if engine != .gemini && (engine == .apple || AppleIntelligence.canRecognize) {
            do {
                let result = try await AppleIntelligence.identify(image, catalogNames: names)
                return (result, .apple)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if engine == .apple { throw error }
                // In automatico: si passa a Gemini.
            }
        }

        guard let jpeg = image.downscaled(maxDimension: 1024).jpegData(compressionQuality: 0.75) else {
            throw GeminiError.badResponse("foto non leggibile")
        }
        let result = try await gemini.identify(photoJPEG: jpeg, catalogNames: names)
        return (result, .gemini)
    }

    // MARK: - Statistiche

    var collectedCount: Int { Set(sightings.map { $0.speciesID }).count }
}
