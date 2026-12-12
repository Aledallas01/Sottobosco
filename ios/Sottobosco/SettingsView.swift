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

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField("Chiave API", text: $apiKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Theme.mono(15))
                    Link("Crea una chiave su aistudio.google.com",
                         destination: URL(string: "https://aistudio.google.com/apikey")!)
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
