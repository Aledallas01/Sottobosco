import SwiftUI

@main
struct SottoboscoApp: App {
    @StateObject private var store = Store()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
        }
    }
}

enum MainTab: Hashable {
    case guide, collection, log
}

/// Destinazioni di navigazione.
enum Route: Hashable {
    case species(String)
    case sighting(UUID)
}

struct RootView: View {
    @EnvironmentObject private var store: Store
    @AppStorage("onboarded") private var onboarded = false
    @State private var tab: MainTab = .collection
    @State private var path = NavigationPath()
    @State private var showNewSighting = false
    @State private var showSettings = false

    var body: some View {
        if !onboarded {
            OnboardingView { onboarded = true }
        } else {
            NavigationStack(path: $path) {
                ZStack(alignment: .bottom) {
                    Group {
                        switch tab {
                        case .guide:
                            GuideView(path: $path, showSettings: $showSettings)
                        case .collection:
                            CollectionView(path: $path, showNewSighting: $showNewSighting, tab: $tab)
                        case .log:
                            LogView(path: $path)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    BottomBar(tab: $tab, dark: tab == .collection) { showNewSighting = true }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .species(let id):
                        SpeciesDetailView(speciesID: id, path: $path)
                    case .sighting(let id):
                        SightingDetailView(sightingID: id, path: $path)
                    }
                }
            }
            .fullScreenCover(isPresented: $showNewSighting) {
                NewSightingView { sighting in
                    showNewSighting = false
                    if let sighting {
                        tab = .collection
                        path.append(Route.species(sighting.speciesID))
                    }
                }
                .environmentObject(store)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView().environmentObject(store)
            }
        }
    }
}

/// Barra in basso: tre sezioni a sinistra, scanner a destra.
struct BottomBar: View {
    @Binding var tab: MainTab
    var dark: Bool
    var onScan: () -> Void

    var body: some View {
        HStack {
            HStack(spacing: 4) {
                item(.guide, "ladybug")
                item(.collection, "rectangle.stack")
                item(.log, "book")
            }
            .padding(5)
            .background(Capsule().fill(dark ? Color.white.opacity(0.08) : Color.white.opacity(0.85)))
            .overlay(Capsule().stroke(dark ? Color.white.opacity(0.1) : Theme.line.opacity(0.6), lineWidth: 1))

            Spacer()

            Button(action: onScan) {
                Image(systemName: "viewfinder")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(dark ? Theme.paper : Theme.ink)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(dark ? Color.white.opacity(0.08) : Color.white.opacity(0.85)))
                    .overlay(Circle().stroke(dark ? Color.white.opacity(0.1) : Theme.line.opacity(0.6), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nuovo avvistamento")
        }
    }

    private func item(_ value: MainTab, _ icon: String) -> some View {
        let selected = tab == value
        return Button {
            withAnimation(.snappy) { tab = value }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 19, weight: .medium))
                .foregroundStyle(selected ? Theme.ink : (dark ? Theme.paper : Theme.ink))
                .frame(width: 56, height: 54)
                .background(Circle().fill(selected ? (dark ? Theme.paper : Theme.paperDeep) : Color.clear))
        }
        .buttonStyle(.plain)
    }
}
