import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss

    @State private var apiKey = ""
    @State private var visionModel = ""
    @State private var imageModel = ""
    @AppStorage("useStyleAnchor") private var useStyleAnchor = true
    @AppStorage("onboarded") private var onboarded = true
    @State private var anchorReset = false
    @State private var testing = false
    @State private var testResult: String?
    @AppStorage("recognitionEngine") private var engine: String = RecognitionEngine.automatic.rawValue
    @AppStorage("plateEngine") private var plateEngine: String = PlateEngine.automatic.rawValue
    @State private var confirmRedrawAll = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Motore", selection: $engine) {
                        ForEach(RecognitionEngine.allCases) { e in
                            Text(e.title).tag(e.rawValue)
                        }
                    }
                    Label(AppleIntelligence.status,
                          systemImage: AppleIntelligence.canRecognize ? "checkmark.circle.fill" : "info.circle")
                        .font(Theme.body(14))
                        .foregroundStyle(AppleIntelligence.canRecognize ? Theme.moss : Theme.muted)
                } header: {
                    Text("Riconoscimento")
                } footer: {
                    Text("Automatico usa Apple Intelligence sull'iPhone (veloce, senza rete) e passa a Gemini se non è disponibile. Dal risultato puoi sempre chiedere una verifica a Gemini.")
                }

                Section {
                    Picker("Disegna con", selection: $plateEngine) {
                        ForEach(PlateEngine.allCases) { e in
                            Text(e.title).tag(e.rawValue)
                        }
                    }
                    Label(ApplePlates.status,
                          systemImage: ApplePlates.isSupported ? "checkmark.circle.fill" : "info.circle")
                        .font(Theme.body(14))
                        .foregroundStyle(ApplePlates.isSupported ? Theme.moss : Theme.muted)
                    Button("Ridisegna tutte le tavole") { confirmRedrawAll = true }
                } header: {
                    Text("Tavole illustrate")
                } footer: {
                    Text("Automatico disegna con Apple Intelligence sull'iPhone (gratis, senza rete) e usa Gemini se non è disponibile. I due motori hanno uno stile diverso: per avere tutte le tavole uguali scegline uno e usa \"Ridisegna tutte le tavole\".")
                }

                Section {
                    SecureField("Chiave API", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Theme.mono(15))
                    Link("Crea una chiave su aistudio.google.com",
                         destination: URL(string: "https://aistudio.google.com/apikey")!)
                    Button {
                        save()
                        testing = true
                        testResult = nil
                        Task {
                            testResult = await store.gemini.testConnection()
                            testing = false
                        }
                    } label: {
                        HStack {
                            Text("Prova la connessione")
                            Spacer()
                            if testing { ProgressView() }
                        }
                    }
                    .disabled(testing)
                    if let testResult {
                        Text(testResult)
                            .font(Theme.mono(12))
                            .foregroundStyle(Theme.inkSoft)
                            .textSelection(.enabled)
                    }
                } header: {
                    Text("Google Gemini")
                } footer: {
                    Text("La chiave resta su questo iPhone e viene usata solo per riconoscere gli insetti e disegnare le tavole.")
                }

                Section {
                    TextField(GeminiClient.defaultVisionModel, text: $visionModel)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Theme.mono(15))
                    TextField(GeminiClient.defaultImageModel, text: $imageModel)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Theme.mono(15))
                } header: {
                    Text("Modelli")
                } footer: {
                    Text("Il primo riconosce l'insetto, il secondo disegna la tavola. Lascia vuoto per usare quelli predefiniti. Lo sfondo trasparente funziona solo con gemini-nano-banana-3.")
                }

                Section {
                    Toggle("Stile coerente tra le tavole", isOn: $useStyleAnchor)
                    Button("Azzera la tavola di riferimento") {
                        store.resetStyleAnchor()
                        anchorReset = true
                    }
                    .disabled(!store.hasStyleAnchor && !anchorReset)
                } header: {
                    Text("Stile delle illustrazioni")
                } footer: {
                    Text(anchorReset
                         ? "Fatto: la prossima tavola disegnata diventerà il nuovo riferimento."
                         : "La prima tavola disegnata diventa il riferimento: Gemini la riceve insieme a ogni nuova richiesta per copiarne tecnica e colori. Puoi sceglierne un'altra dal menu di una specie.")
                }

                Section {
                    Button("Rivedi l'introduzione") {
                        save()
                        onboarded = false
                        dismiss()
                    }
                }
            }
            .navigationTitle("Impostazioni")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fine") {
                        save()
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Ridisegnare tutte le tavole?", isPresented: $confirmRedrawAll, titleVisibility: .visible) {
                Button("Ridisegna con \(PlateEngine.usesApple ? "Apple Intelligence" : "Gemini")") {
                    save()
                    store.redrawAllPlates()
                }
                Button("Annulla", role: .cancel) {}
            } message: {
                Text(PlateEngine.usesApple
                     ? "Le tavole verranno ridisegnate una alla volta sull'iPhone. Tieni l'app aperta finché non ha finito."
                     : "Ogni tavola è una richiesta a Gemini e consuma la tua quota.")
            }
            .onAppear {
                apiKey = Keychain.apiKey ?? ""
                visionModel = UserDefaults.standard.string(forKey: GeminiClient.visionModelKey) ?? ""
                imageModel = UserDefaults.standard.string(forKey: GeminiClient.imageModelKey) ?? ""
            }
        }
    }

    private func save() {
        Keychain.setAPIKey(apiKey)
        UserDefaults.standard.set(visionModel.trimmingCharacters(in: .whitespacesAndNewlines), forKey: GeminiClient.visionModelKey)
        UserDefaults.standard.set(imageModel.trimmingCharacters(in: .whitespacesAndNewlines), forKey: GeminiClient.imageModelKey)
    }
}
