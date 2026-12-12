import SwiftUI

/// La tavola illustrata di una specie. Se manca, la fa disegnare a Gemini (quando autoGenerate è attivo).
struct PlateView: View {
    @EnvironmentObject private var store: Store
    let species: Species
    var autoGenerate: Bool = false
    var compact: Bool = false
    var showGuides: Bool = true

    var body: some View {
        // Legge plateVersion così la vista si aggiorna quando arriva una tavola nuova.
        let _ = store.plateVersion
        ZStack {
            if showGuides { SpecimenGuides() }

            if let image = store.plate(for: species) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(compact ? 4 : 10)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            } else {
                placeholder
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .animation(.easeOut(duration: 0.35), value: store.plateVersion)
        .onAppear {
            if autoGenerate { store.ensurePlate(for: species) }
        }
    }

    @ViewBuilder
    private var placeholder: some View {
        switch store.plateState(species) {
        case .generating:
            DrawingIndicator(compact: compact)
        case .failed(let message):
            VStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: compact ? 18 : 26))
                    .foregroundStyle(Theme.rust)
                if !compact {
                    Text(message)
                        .font(Theme.body(13))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                        .lineLimit(4)
                        .padding(.horizontal, 24)
                    Button("Riprova") { store.ensurePlate(for: species, force: true) }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18).padding(.vertical, 8)
                        .background(Capsule().stroke(Theme.ink, lineWidth: 1))
                }
            }
        case .idle:
            VStack(spacing: 8) {
                Image(systemName: "ladybug")
                    .font(.system(size: compact ? 22 : 34, weight: .light))
                    .foregroundStyle(Theme.line)
                if !compact {
                    Button("Disegna la tavola") { store.ensurePlate(for: species) }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 18).padding(.vertical, 8)
                        .background(Capsule().stroke(Theme.ink, lineWidth: 1))
                }
            }
        }
    }
}

/// Cerchio tratteggiato che ruota mentre Gemini disegna.
struct DrawingIndicator: View {
    var compact: Bool = false
    @State private var spin = false

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Theme.ink.opacity(0.5), style: StrokeStyle(lineWidth: 1.2, dash: [4, 6]))
                    .frame(width: compact ? 34 : 70, height: compact ? 34 : 70)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                Image(systemName: "pencil.and.scribble")
                    .font(.system(size: compact ? 13 : 22))
                    .foregroundStyle(Theme.ink)
            }
            if !compact {
                MonoLabel(text: "Sto disegnando la tavola…", size: 12)
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 6).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}

/// Foto dell'utente ritagliata (quadrata o tonda).
struct SightingPhoto: View {
    @EnvironmentObject private var store: Store
    let sighting: Sighting
    var circle: Bool = false

    var body: some View {
        Color.clear
            .overlay {
                if let image = store.photo(for: sighting) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Theme.paperDeep.overlay(Image(systemName: "photo").foregroundStyle(Theme.muted))
                }
            }
            .clipShape(circle ? AnyShape(Circle()) : AnyShape(RoundedRectangle(cornerRadius: 16, style: .continuous)))
    }
}

/// Intestazione delle schermate: bottoni tondi ai lati, titolo e sottotitolo mono al centro.
struct ScreenHeader<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    var dark: Bool = false
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        VStack(spacing: 18) {
            HStack {
                leading()
                Spacer()
                trailing()
            }
            VStack(spacing: 6) {
                Text(title)
                    .font(Theme.title(32))
                    .foregroundStyle(dark ? Theme.paper : Theme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                if let subtitle {
                    MonoLabel(text: subtitle, color: dark ? Theme.paper.opacity(0.55) : Theme.muted)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}

/// Riga "etichetta · valore" per le schede.
struct FactRow: View {
    let label: String
    let value: String

    var body: some View {
        if !value.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                MonoLabel(text: label, size: 11)
                Text(value)
                    .font(Theme.body(16))
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
