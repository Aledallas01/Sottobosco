import SwiftUI

/// "Guida da campo": tutte le specie del database, raggruppate per ordine.
struct GuideView: View {
    @EnvironmentObject private var store: Store
    @Binding var path: NavigationPath
    @Binding var showSettings: Bool
    @State private var query = ""
    @State private var onlyCollected = false

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        let all = store.guideSpecies
        let filtered = all.filter(matches)
        let grouped: [String: [Species]] = Dictionary(grouping: filtered, by: orderName)
        let orderKeys: [String] = grouped.keys.sorted()

        ZStack {
            Theme.paper.ignoresSafeArea()
            DottedBackground().ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    ScreenHeader(title: "Guida da campo", subtitle: "\(store.collectedCount) / \(all.count) specie") {
                        CircleIconButton(systemName: onlyCollected ? "checkmark.circle.fill" : "checkmark.circle") {
                            withAnimation { onlyCollected.toggle() }
                        }
                    } trailing: {
                        CircleIconButton(systemName: "gearshape") { showSettings = true }
                    }

                    searchField

                    ForEach(orderKeys, id: \.self) { key in
                        let items = grouped[key] ?? []
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                MonoLabel(text: key, size: 12, color: Theme.ink)
                                Rectangle().fill(Theme.line).frame(height: 1)
                                MonoLabel(text: "\(items.count)", size: 12)
                            }
                            LazyVGrid(columns: columns, spacing: 14) {
                                ForEach(items) { sp in
                                    GuideTile(species: sp, collected: store.isCollected(sp.id))
                                        .onTapGesture { path.append(Route.species(sp.id)) }
                                }
                            }
                        }
                        .padding(.horizontal, 20)
                    }

                    if filtered.isEmpty {
                        Text("Nessuna specie trovata")
                            .font(Theme.body(16))
                            .foregroundStyle(Theme.muted)
                            .padding(.top, 40)
                    }
                }
                .padding(.bottom, 110)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func orderName(_ sp: Species) -> String {
        sp.order.isEmpty ? "Altro" : sp.order
    }

    private func matches(_ sp: Species) -> Bool {
        if onlyCollected && !store.isCollected(sp.id) { return false }
        if query.isEmpty { return true }
        if sp.commonName.localizedCaseInsensitiveContains(query) { return true }
        if sp.scientificName.localizedCaseInsensitiveContains(query) { return true }
        return sp.family.localizedCaseInsensitiveContains(query)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.muted)
            TextField("Cerca per nome, specie o famiglia", text: $query)
                .font(Theme.body(16))
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.muted)
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 48)
        .background(Capsule().fill(Color.white.opacity(0.8)))
        .overlay(Capsule().stroke(Theme.line, lineWidth: 1))
        .padding(.horizontal, 20)
    }
}

struct GuideTile: View {
    @EnvironmentObject private var store: Store
    let species: Species
    let collected: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .topTrailing) {
                PlateView(species: species, compact: true, showGuides: false)
                    .opacity(collected || store.hasPlate(species) ? 1 : 0.55)
                if collected {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.moss)
                }
            }
            Text(species.commonName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.ink)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            MonoLabel(text: species.scientificName, size: 10)
                .lineLimit(1)
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.paper.opacity(collected ? 1 : 0.7))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(collected ? Theme.ink.opacity(0.18) : Theme.line,
                        style: StrokeStyle(lineWidth: 1, dash: collected ? [] : [4, 4]))
        )
        .contentShape(Rectangle())
    }
}
