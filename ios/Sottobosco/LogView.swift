import SwiftUI

/// "Taccuino": il registro degli avvistamenti, come una tavola di esemplari su carta puntinata.
struct LogView: View {
    @EnvironmentObject private var store: Store
    @Binding var path: NavigationPath
    @State private var asList = false

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        let entries = store.sortedSightings

        ZStack {
            Theme.paper.ignoresSafeArea()
            DottedBackground().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    ScreenHeader(title: "Taccuino", subtitle: "\(entries.count) avvistamenti") {
                        Color.clear.frame(width: 48, height: 48)
                    } trailing: {
                        CircleIconButton(systemName: asList ? "square.grid.2x2" : "list.bullet") {
                            withAnimation(.snappy) { asList.toggle() }
                        }
                    }

                    if entries.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "book")
                                .font(.system(size: 44, weight: .ultraLight))
                                .foregroundStyle(Theme.muted)
                            Text("Ancora nessuna annotazione.\nTocca il mirino per registrare il primo insetto.")
                                .font(Theme.body(16))
                                .foregroundStyle(Theme.muted)
                                .multilineTextAlignment(.center)
                        }
                        .padding(.top, 80)
                    } else if asList {
                        LazyVStack(spacing: 12) {
                            ForEach(entries) { s in
                                LogRow(sighting: s)
                                    .onTapGesture { path.append(Route.sighting(s.id)) }
                            }
                        }
                        .padding(.horizontal, 20)
                    } else {
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(entries) { s in
                                if let sp = store.species[s.speciesID] {
                                    VStack(spacing: 2) {
                                        PlateView(species: sp, autoGenerate: true, compact: true, showGuides: false)
                                        MonoLabel(text: s.date.italianShort, size: 10)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture { path.append(Route.sighting(s.id)) }
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
                .padding(.bottom, 110)
            }
        }
    }
}

struct LogRow: View {
    @EnvironmentObject private var store: Store
    let sighting: Sighting

    var body: some View {
        HStack(spacing: 14) {
            SightingPhoto(sighting: sighting)
                .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 4) {
                Text(store.species[sighting.speciesID]?.commonName ?? "Specie sconosciuta")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                MonoLabel(text: sighting.date.italianShort, size: 11)
                if !sighting.placeName.isEmpty {
                    Label(sighting.placeName, systemImage: "mappin")
                        .font(Theme.body(13))
                        .foregroundStyle(Theme.inkSoft)
                        .lineLimit(1)
                }
                if !sighting.notes.isEmpty {
                    Text(sighting.notes)
                        .font(Theme.body(13))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if let sp = store.species[sighting.speciesID] {
                PlateView(species: sp, compact: true, showGuides: false)
                    .frame(width: 54, height: 54)
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.paper))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1))
        .contentShape(Rectangle())
    }
}
