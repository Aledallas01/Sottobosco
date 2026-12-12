import SwiftUI
import Photos
import PhotosUI
import CoreLocation

/// Nuovo avvistamento: scatti o carichi una foto, Gemini riconosce l'insetto,
/// la tavola viene disegnata sul momento se la specie non ce l'ha ancora, poi salvi nel taccuino.
struct NewSightingView: View {
    @EnvironmentObject private var store: Store
    var onClose: (Sighting?) -> Void

    private enum Phase: Equatable {
        case pick
        case analyzing
        case result
        case notInsect
        case failed(String)
    }

    @State private var phase: Phase = .pick
    @State private var photo: UIImage?
    @State private var photoItem: PhotosPickerItem?
    @State private var showCamera = false

    @State private var analysisTask: Task<Void, Never>?
    @State private var analysisStart = Date()
    @State private var plannedSource: RecognitionSource = .gemini
    @State private var source: RecognitionSource?

    @State private var identification: Identification?
    @State private var candidate: Species?

    @State private var date = Date()
    @State private var place = ""
    @State private var location: CLLocation?
    @State private var locating = false
    @State private var notes = ""

    @State private var locationService = LocationService()

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            DottedBackground().ignoresSafeArea().opacity(0.6)

            VStack(spacing: 0) {
                HStack {
                    CircleIconButton(systemName: "xmark") {
                        analysisTask?.cancel()
                        onClose(nil)
                    }
                    Spacer()
                    MonoLabel(text: "Nuovo avvistamento", size: 12, color: Theme.ink)
                    Spacer()
                    Color.clear.frame(width: 48, height: 48)
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                switch phase {
                case .pick:
                    pickView
                case .analyzing:
                    analyzingView
                case .result:
                    resultView
                case .notInsect:
                    messageView(
                        icon: "questionmark.circle",
                        title: "Nessun insetto riconosciuto",
                        text: "Prova con una foto più ravvicinata, con l'insetto a fuoco e ben illuminato."
                    )
                case .failed(let message):
                    messageView(icon: "exclamationmark.triangle", title: "Qualcosa non ha funzionato", text: message)
                }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                showCamera = false
                if let image { start(with: image, data: nil) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    start(with: image, data: data)
                } else {
                    phase = .failed("Non riesco ad aprire questa foto.")
                }
                photoItem = nil
            }
        }
    }

    // MARK: - Scelta della foto

    private var pickView: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                SpecimenGuides()
                Circle()
                    .stroke(Theme.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [5, 6]))
                    .frame(width: 150, height: 150)
                Image(systemName: "viewfinder")
                    .font(.system(size: 54, weight: .ultraLight))
                    .foregroundStyle(Theme.ink)
            }
            .frame(width: 280, height: 280)

            Text("Chi hai incontrato?")
                .font(Theme.title(30))
                .foregroundStyle(Theme.ink)
            Text("Fotografa l'insetto da vicino oppure carica una foto che hai già scattato.")
                .font(Theme.body(16))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)

            if AppleIntelligence.canRecognize || PlateEngine.usesApple {
                Label(appleSummary, systemImage: "apple.intelligence")
                    .font(Theme.body(14))
                    .foregroundStyle(Theme.moss)
                    .padding(.horizontal, 24)
                    .multilineTextAlignment(.center)
            }
            if !Keychain.hasKey && !(AppleIntelligence.canRecognize && PlateEngine.usesApple) {
                Label(AppleIntelligence.canRecognize
                      ? "Per disegnare le tavole con Gemini serve la chiave (Guida › Impostazioni)"
                      : "Aggiungi la chiave Gemini nelle impostazioni della Guida",
                      systemImage: "key")
                    .font(Theme.body(14))
                    .foregroundStyle(Theme.rust)
                    .padding(.horizontal, 24)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            VStack(spacing: 12) {
                PillButton(title: "Scatta una foto", systemImage: "camera") { showCamera = true }
                    .disabled(!UIImagePickerController.isSourceTypeAvailable(.camera))
                    .opacity(UIImagePickerController.isSourceTypeAvailable(.camera) ? 1 : 0.4)

                PhotosPicker(selection: $photoItem, matching: .images, preferredItemEncoding: .current, photoLibrary: .shared()) {
                    HStack(spacing: 8) {
                        Image(systemName: "photo.on.rectangle")
                        Text("Carica dalla libreria").font(.system(size: 17, weight: .semibold))
                    }
                    .foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(Capsule().fill(Color.white))
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Analisi

    private var analyzingView: some View {
        VStack(spacing: 26) {
            Spacer()
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 220, height: 220)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Color.white, lineWidth: 4))
                    .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
            }
            DrawingIndicator(compact: true)
            Text("Sto riconoscendo l'insetto…")
                .font(Theme.title(24))
                .foregroundStyle(Theme.ink)
            TimelineView(.periodic(from: analysisStart, by: 1)) { context in
                let seconds = max(0, Int(context.date.timeIntervalSince(analysisStart)))
                VStack(spacing: 8) {
                    MonoLabel(text: engineLabel + " · \(seconds) s", size: 11)
                    if seconds >= 15 && plannedSource == .gemini {
                        Text("Ci sta mettendo più del solito. Dopo \(Int(GeminiClient.identifyTimeout)) secondi mi fermo e ti mostro l'errore.")
                            .font(Theme.body(14))
                            .foregroundStyle(Theme.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                }
            }
            Spacer()
            Button("Annulla") { cancelAnalysis() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 26).padding(.vertical, 12)
                .background(Capsule().stroke(Theme.ink, lineWidth: 1))
            Spacer()
        }
    }

    // MARK: - Risultato

    private var resultView: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let sp = candidate, let id = identification {
                    ZStack(alignment: .bottomTrailing) {
                        PlateView(species: sp)
                            .padding(.horizontal, 36)
                        if let photo {
                            Image(uiImage: photo)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 78, height: 78)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.white, lineWidth: 3))
                                .shadow(color: .black.opacity(0.15), radius: 6, y: 3)
                                .padding(.trailing, 28)
                        }
                    }

                    VStack(spacing: 6) {
                        if !store.isKnown(sp) {
                            MonoLabel(text: "Nuova specie per la guida", size: 11, color: Theme.moss)
                        }
                        Text(sp.commonName)
                            .font(Theme.title(30))
                            .foregroundStyle(Theme.ink)
                            .multilineTextAlignment(.center)
                        MonoLabel(text: sp.scientificName)
                        if id.confidence > 0 {
                            MonoLabel(text: "Sicurezza \(Int((id.confidence * 100).rounded()))% · \(sp.family)", size: 11)
                        }
                        if let source {
                            MonoLabel(text: "Riconosciuto da \(source.label)", size: 10, color: Theme.moss)
                        }
                        if source == .apple {
                            Button {
                                if let photo { start(with: photo, data: nil, keepPlace: true, engine: .gemini) }
                            } label: {
                                Label("Verifica con Gemini", systemImage: "checkmark.seal")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                    .padding(.horizontal, 14).padding(.vertical, 7)
                                    .background(Capsule().stroke(Theme.ink.opacity(0.4), lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 20)

                    if !sp.description.isEmpty {
                        Text(sp.description)
                            .font(Theme.body(15))
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 28)
                    }

                    form
                        .padding(.horizontal, 20)
                        .padding(.top, 6)

                    PillButton(title: "Salva nel taccuino", systemImage: "book") { saveSighting() }
                        .padding(.horizontal, 20)

                    HStack(spacing: 22) {
                        Button("Riprova il riconoscimento") {
                            if let photo { start(with: photo, data: nil, keepPlace: true) }
                        }
                        Button("Cambia foto") { reset() }
                    }
                    .font(Theme.body(14))
                    .foregroundStyle(Theme.muted)
                    .padding(.bottom, 30)
                }
            }
            .padding(.top, 8)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                MonoLabel(text: "Luogo", size: 11)
                HStack(spacing: 8) {
                    TextField(locating ? "Cerco la posizione…" : "Dove l'hai visto?", text: $place)
                        .font(Theme.body(17))
                    Button {
                        Task { await locateNow() }
                    } label: {
                        if locating {
                            ProgressView()
                        } else {
                            Image(systemName: "location").foregroundStyle(Theme.ink)
                        }
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .frame(height: 48)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: 6) {
                MonoLabel(text: "Data", size: 11)
                DatePicker("", selection: $date, in: ...Date())
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "it_IT"))
            }

            VStack(alignment: .leading, spacing: 6) {
                MonoLabel(text: "Osservazioni", size: 11)
                TextEditor(text: $notes)
                    .font(Theme.body(16))
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                    .overlay(alignment: .topLeading) {
                        if notes.isEmpty {
                            Text("Cosa stava facendo? Su che pianta era?")
                                .font(Theme.body(16))
                                .foregroundStyle(Theme.muted.opacity(0.7))
                                .padding(.horizontal, 13)
                                .padding(.vertical, 16)
                                .allowsHitTesting(false)
                        }
                    }
            }
        }
    }

    private func messageView(icon: String, title: String, text: String) -> some View {
        VStack(spacing: 16) {
            Spacer()
            if let photo {
                Image(uiImage: photo)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 160, height: 160)
                    .clipShape(Circle())
                    .opacity(0.8)
            }
            Image(systemName: icon)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.rust)
            Text(title)
                .font(Theme.title(24))
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(text)
                .font(Theme.body(15))
                .foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
            VStack(spacing: 12) {
                if let photo {
                    PillButton(title: "Riprova") { start(with: photo, data: nil, keepPlace: true) }
                }
                PillButton(title: "Scegli un'altra foto", filledDark: false) { reset() }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }

    // MARK: - Logica

    private func reset() {
        phase = .pick
        photo = nil
        identification = nil
        candidate = nil
        place = ""
        location = nil
        notes = ""
        date = Date()
    }

    private func cancelAnalysis() {
        analysisTask?.cancel()
        analysisTask = nil
        reset()
    }

    private var appleSummary: String {
        switch (AppleIntelligence.canRecognize, PlateEngine.usesApple) {
        case (true, true): return "Apple Intelligence riconosce l'insetto e disegna la tavola, direttamente sull'iPhone"
        case (true, false): return "Riconoscimento con Apple Intelligence, direttamente sull'iPhone"
        default: return "Tavola disegnata da Apple Intelligence sull'iPhone"
        }
    }

    private var engineLabel: String {
        plannedSource == .apple ? "Apple Intelligence · sul dispositivo" : "Gemini · \(store.gemini.visionModel)"
    }

    private func start(with image: UIImage, data: Data?, keepPlace: Bool = false, engine: RecognitionEngine? = nil) {
        analysisTask?.cancel()
        photo = image
        analysisStart = Date()
        plannedSource = store.plannedSource(override: engine)
        phase = .analyzing
        identification = nil
        candidate = nil
        source = nil

        // Data e luogo dall'EXIF (foto caricate); altrimenti adesso e posizione attuale.
        if !keepPlace {
            let meta = data.map { PhotoMetadata.read(from: $0) } ?? PhotoMetadata()
            date = meta.date ?? Date()
            location = meta.location
            place = ""
            Task {
                if let exifLocation = meta.location {
                    if let name = await LocationService.placeName(for: exifLocation) { place = name }
                } else {
                    await locateNow()
                }
            }
        }

        analysisTask = Task {
            do {
                let (result, usedSource) = try await store.identify(image, engine: engine)
                if Task.isCancelled { return }
                source = usedSource
                let hasName = !Species.key(for: result.scientificName).isEmpty
                guard result.isInsect, hasName else {
                    phase = .notInsect
                    return
                }
                let sp = store.candidateSpecies(for: result)
                identification = result
                candidate = sp
                // Se la specie non ha ancora la sua tavola, la disegniamo subito.
                store.ensurePlate(for: sp)
                withAnimation(.easeOut) { phase = .result }
            } catch is CancellationError {
                return
            } catch {
                if Task.isCancelled { return }
                phase = .failed(error.localizedDescription)
            }
        }
    }

    private func locateNow() async {
        locating = true
        defer { locating = false }
        guard let loc = await locationService.currentLocation() else { return }
        location = loc
        if let name = await LocationService.placeName(for: loc), place.isEmpty {
            place = name
        }
    }

    private func saveSighting() {
        guard let sp = candidate, let photo else { return }
        let registered = store.register(sp)
        let sighting = store.addSighting(
            species: registered,
            photo: photo,
            date: date,
            placeName: place.trimmingCharacters(in: .whitespacesAndNewlines),
            latitude: location?.coordinate.latitude,
            longitude: location?.coordinate.longitude,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            confidence: identification?.confidence
        )
        onClose(sighting)
    }
}

/// Fotocamera di sistema.
struct CameraPicker: UIViewControllerRepresentable {
    var onPick: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPick: (UIImage?) -> Void
        init(onPick: @escaping (UIImage?) -> Void) { self.onPick = onPick }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            onPick(info[.originalImage] as? UIImage)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onPick(nil)
        }
    }
}
