import SwiftUI
import MapKit

/// Un singolo avvistamento: la tua foto, quando e dove, e le note modificabili.
struct SightingDetailView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let sightingID: UUID
    @Binding var path: NavigationPath

    @State private var notes = ""
    @State private var place = ""
    @State private var loaded = false
    @State private var confirmDelete = false
    @FocusState private var editing: Bool

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let s = store.sightings.first(where: { $0.id == sightingID }) {
                content(s)
            } else {
                VStack(spacing: 16) {
                    Text("Avvistamento eliminato").foregroundStyle(Theme.muted)
                    Button("Indietro") { dismiss() }
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func content(_ s: Sighting) -> some View {
        let sp = store.species[s.speciesID]

        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeader(title: sp?.commonName ?? "Avvistamento", subtitle: s.date.italianLong) {
                    CircleIconButton(systemName: "arrow.left") { save(s); dismiss() }
                } trailing: {
                    CircleIconButton(systemName: "trash") { confirmDelete = true }
                }

                SightingPhoto(sighting: s)
                    .frame(height: 320)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)

                if let sp {
                    Button {
                        save(s)
                        path.append(Route.species(sp.id))
                    } label: {
                        HStack(spacing: 14) {
                            PlateView(species: sp, autoGenerate: true, compact: true, showGuides: false)
                                .frame(width: 64, height: 64)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(sp.commonName)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                MonoLabel(text: sp.scientificName, size: 11)
                                if let c = s.confidence, c > 0 {
                                    MonoLabel(text: "Sicurezza \(Int((c * 100).rounded()))%", size: 10, color: Theme.moss)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 20).fill(Color.white.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Theme.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 20)
                }

                VStack(alignment: .leading, spacing: 8) {
                    MonoLabel(text: "Luogo", size: 11)
                    TextField("Dove l'hai visto?", text: $place)
                        .font(Theme.body(17))
                        .focused($editing)
                        .padding(.horizontal, 14)
                        .frame(height: 48)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))

                    if let coord = s.coordinate {
                        Map(initialPosition: .region(MKCoordinateRegion(
                            center: coord,
                            span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
                        ))) {
                            Marker(sp?.commonName ?? "", systemImage: "ladybug", coordinate: coord)
                                .tint(Theme.rust)
                        }
                        .frame(height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 20)

                VStack(alignment: .leading, spacing: 8) {
                    MonoLabel(text: "Osservazioni", size: 11)
                    TextEditor(text: $notes)
                        .font(Theme.body(17))
                        .focused($editing)
                        .scrollContentBackground(.hidden)
                        .frame(minHeight: 140)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.6)))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                }
                .padding(.horizontal, 20)

                if editing {
                    PillButton(title: "Salva note") { save(s); editing = false }
                        .padding(.horizontal, 20)
                }
            }
            .padding(.bottom, 40)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            if !loaded {
                notes = s.notes
                place = s.placeName
                loaded = true
            }
        }
        .onDisappear { save(s) }
        .confirmationDialog("Eliminare l'avvistamento?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Elimina", role: .destructive) {
                store.deleteSighting(s)
                dismiss()
            }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("La foto e le note verranno cancellate. La specie resta nella guida.")
        }
    }

    private func save(_ s: Sighting) {
        guard loaded, store.sightings.contains(where: { $0.id == s.id }) else { return }
        guard notes != s.notes || place != s.placeName else { return }
        var updated = s
        updated.notes = notes
        updated.placeName = place
        store.updateSighting(updated)
    }
}
