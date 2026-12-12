import SwiftUI

/// Scheda di una specie: tavola grande, le tue foto e le informazioni.
struct SpeciesDetailView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    let speciesID: String
    @Binding var path: NavigationPath
    @State private var confirmRedraw = false

    var body: some View {
        ZStack {
            Theme.paper.ignoresSafeArea()
            if let sp = store.species[speciesID] {
                content(sp)
            } else {
                Text("Specie non trovata").foregroundStyle(Theme.muted)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func content(_ sp: Species) -> some View {
        let mine = store.sightings(of: sp.id)

        return ScrollView {
            VStack(spacing: 24) {
                ScreenHeader(title: sp.commonName, subtitle: sp.scientificName) {
                    CircleIconButton(systemName: "arrow.left") { dismiss() }
                } trailing: {
                    Menu {
                        Button {
                            store.toggleFavorite(sp.id)
                        } label: {
                            Label(store.isFavorite(sp.id) ? "Togli dai preferiti" : "Aggiungi ai preferiti",
                                  systemImage: store.isFavorite(sp.id) ? "bookmark.slash" : "bookmark")
                        }
                        if store.hasPlate(sp) {
                            Button {
                                store.useAsStyleAnchor(sp)
                            } label: {
                                Label("Usa come stile di riferimento", systemImage: "paintpalette")
                            }
                        }
                        Button {
                            confirmRedraw = true
                        } label: {
                            Label("Ridisegna la tavola", systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 48, height: 48)
                            .background(Circle().fill(Color.white.opacity(0.55)))
                            .overlay(Circle().stroke(Theme.line, lineWidth: 1))
                    }
                }

                PlateView(species: sp, autoGenerate: true)
                    .padding(.horizontal, 20)

                if !mine.isEmpty {
                    photoStrip(mine)
                }

                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .top, spacing: 16) {
                        FactRow(label: "Ordine", value: sp.order)
                        FactRow(label: "Famiglia", value: sp.family)
                    }
                    FactRow(label: "Dimensioni", value: sp.size)
                    FactRow(label: "Habitat", value: sp.habitat)
                    FactRow(label: "Descrizione", value: sp.description)
                    if !sp.funFact.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            MonoLabel(text: "Lo sapevi?", size: 11, color: Theme.rust)
                            Text(sp.funFact)
                                .font(Theme.body(16))
                                .foregroundStyle(Theme.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.paperDeep.opacity(0.6)))
                    }
                }
                .padding(.horizontal, 24)

                if !mine.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        MonoLabel(text: "I tuoi avvistamenti", size: 12, color: Theme.ink)
                        ForEach(mine) { s in
                            LogRow(sighting: s)
                                .onTapGesture { path.append(Route.sighting(s.id)) }
                        }
                    }
                    .padding(.horizontal, 20)
                } else {
                    MonoLabel(text: "Non ancora avvistata", size: 12)
                }
            }
            .padding(.bottom, 40)
        }
        .confirmationDialog("Ridisegnare la tavola?", isPresented: $confirmRedraw, titleVisibility: .visible) {
            Button("Ridisegna") { store.ensurePlate(for: sp, force: true) }
            Button("Annulla", role: .cancel) {}
        } message: {
            Text("Gemini creerà una nuova illustrazione al posto di quella attuale.")
        }
    }

    /// Le tue foto in cerchio, come le varianti della scheda.
    private func photoStrip(_ mine: [Sighting]) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(mine) { s in
                        SightingPhoto(sighting: s, circle: true)
                            .frame(width: 76, height: 76)
                            .overlay(Circle().stroke(Color.white, lineWidth: 3))
                            .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
                            .onTapGesture { path.append(Route.sighting(s.id)) }
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 6)
            }
            MonoLabel(text: "Le tue foto · \(mine.count)", size: 11)
        }
    }
}
