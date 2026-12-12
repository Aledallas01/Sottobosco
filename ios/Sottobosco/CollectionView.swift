import SwiftUI

/// "La mia collezione": le specie che hai avvistato, come un mazzo di schede da sfogliare.
struct CollectionView: View {
    @EnvironmentObject private var store: Store
    @Binding var path: NavigationPath
    @Binding var showNewSighting: Bool
    @Binding var tab: MainTab
    @State private var current = 0

    var body: some View {
        let collected = store.collectedSpecies

        ZStack {
            Theme.ink.ignoresSafeArea()

            VStack(spacing: 0) {
                ScreenHeader(
                    title: "La mia collezione",
                    subtitle: "\(collected.count) specie · \(store.sightings.count) avvistamenti",
                    dark: true
                ) {
                    CircleIconButton(systemName: "plus", dark: true) { showNewSighting = true }
                } trailing: {
                    CircleIconButton(systemName: "square.grid.2x2", dark: true) {
                        withAnimation(.snappy) { tab = .log }
                    }
                }

                if collected.isEmpty {
                    emptyState
                } else {
                    deck(collected)
                }

                Spacer(minLength: 96)
            }
        }
    }

    private func deck(_ collected: [Species]) -> some View {
        ZStack(alignment: .top) {
            // Le schede "dietro", per l'effetto mazzo.
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white.opacity(0.16))
                .padding(.horizontal, 64)
                .frame(height: 60)
                .offset(y: 4)
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.white.opacity(0.32))
                .padding(.horizontal, 46)
                .frame(height: 60)
                .offset(y: 20)

            TabView(selection: $current) {
                ForEach(Array(collected.enumerated()), id: \.element.id) { index, sp in
                    SpeciesCard(species: sp, number: index + 1)
                        .padding(.horizontal, 28)
                        .tag(index)
                        .onTapGesture { path.append(Route.species(sp.id)) }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .padding(.top, 36)
        }
        .padding(.top, 22)
        .onChange(of: collected.count) { _, _ in current = 0 }
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Spacer()
            ZStack {
                SpecimenGuides(color: Color.white.opacity(0.15))
                Image(systemName: "ladybug")
                    .font(.system(size: 70, weight: .ultraLight))
                    .foregroundStyle(Theme.paper.opacity(0.8))
            }
            .frame(width: 220, height: 220)
            Text("La collezione è vuota")
                .font(Theme.title(24))
                .foregroundStyle(Theme.paper)
            Text("Fotografa il primo insetto che incontri o carica una foto dalla libreria.")
                .font(Theme.body(16))
                .foregroundStyle(Theme.paper.opacity(0.6))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            PillButton(title: "Nuovo avvistamento", systemImage: "camera", filledDark: false) {
                showNewSighting = true
            }
            .padding(.horizontal, 56)
            .padding(.top, 6)
            Spacer()
        }
    }
}

/// Scheda avorio con numero, segnalibro, tavola e nome.
struct SpeciesCard: View {
    @EnvironmentObject private var store: Store
    let species: Species
    let number: Int

    var body: some View {
        let latest = store.sightings(of: species.id).first

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Text(String(format: "%02d", number))
                    .font(.system(size: 22, weight: .regular))
                    .foregroundStyle(Theme.muted)
                Spacer()
                Button {
                    store.toggleFavorite(species.id)
                } label: {
                    Image(systemName: store.isFavorite(species.id) ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 20))
                        .foregroundStyle(Theme.ink.opacity(0.7))
                }
                .buttonStyle(.plain)
            }

            PlateView(species: species, autoGenerate: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)

            Spacer(minLength: 4)

            Text(species.commonName)
                .font(Theme.title(26))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            MonoLabel(text: latest?.placeName.isEmpty == false ? latest!.placeName : species.scientificName, size: 13)
                .lineLimit(1)
                .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.paper)
        )
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}
