import SwiftUI

struct OnboardingView: View {
    var onFinish: () -> Void

    @State private var page = 0
    @State private var apiKey = ""

    private struct Page {
        let symbol: String
        let title: String
        let text: String
        let tint: Color
    }

    private let pages: [Page] = [
        Page(symbol: "ladybug",
             title: "Il taccuino del naturalista",
             text: "Durante le passeggiate fotografa gli insetti che incontri: Sottobosco li riconosce e li annota per te.",
             tint: Theme.moss),
        Page(symbol: "paintbrush.pointed",
             title: "Una tavola per ogni specie",
             text: "Ogni insetto ottiene la sua illustrazione da museo, sempre nello stesso stile. Se è una specie nuova, viene disegnata sul momento.",
             tint: Color(red: 0.86, green: 0.67, blue: 0.36)),
        Page(symbol: "key",
             title: "Collega Gemini",
             text: "Il riconoscimento e i disegni usano Google Gemini. Incolla la tua chiave API (la crei gratis su aistudio.google.com).",
             tint: Color(red: 0.55, green: 0.62, blue: 0.75)),
    ]

    var body: some View {
        ZStack {
            Theme.ink.ignoresSafeArea()

            VStack(spacing: 24) {
                TabView(selection: $page) {
                    ForEach(pages.indices, id: \.self) { i in
                        card(pages[i], index: i)
                            .padding(.horizontal, 20)
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack {
                    Button("Salta") { finish() }
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Theme.paper.opacity(0.6))
                        .frame(width: 80, alignment: .leading)

                    Spacer()

                    ZStack {
                        Circle()
                            .stroke(Theme.paper.opacity(0.15), lineWidth: 1.5)
                        Circle()
                            .trim(from: 0, to: CGFloat(page + 1) / CGFloat(pages.count))
                            .stroke(Theme.paper, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Circle().fill(Theme.paper).frame(width: 7, height: 7)
                    }
                    .frame(width: 52, height: 52)
                    .animation(.easeInOut, value: page)

                    Spacer()

                    Button {
                        if page < pages.count - 1 {
                            withAnimation { page += 1 }
                        } else {
                            finish()
                        }
                    } label: {
                        Text(page < pages.count - 1 ? "Avanti" : "Inizia")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .frame(width: 130, height: 56)
                            .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
            .padding(.top, 12)
        }
        .onAppear { apiKey = Keychain.apiKey ?? "" }
    }

    private func finish() {
        if !apiKey.trimmingCharacters(in: .whitespaces).isEmpty {
            Keychain.setAPIKey(apiKey)
        }
        onFinish()
    }

    private func card(_ p: Page, index: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Spacer()
                Text(String(format: "%02d / %02d", index + 1, pages.count))
                    .font(Theme.mono(15))
                    .foregroundStyle(Theme.ink.opacity(0.45))
            }

            ZStack {
                SpecimenGuides(color: Theme.ink.opacity(0.15))
                Image(systemName: p.symbol)
                    .font(.system(size: 110, weight: .ultraLight))
                    .foregroundStyle(Theme.ink.opacity(0.85))
            }
            .frame(maxWidth: .infinity)
            .frame(height: index == pages.count - 1 ? 200 : 280)
            .padding(.vertical, 8)

            Spacer(minLength: 8)

            Text(p.title)
                .font(Theme.title(30))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(p.text)
                .font(Theme.body(16))
                .foregroundStyle(Theme.inkSoft)
                .padding(.top, 10)
                .fixedSize(horizontal: false, vertical: true)

            if index == pages.count - 1 {
                SecureField("Chiave API di Gemini", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(Theme.mono(15))
                    .padding(.horizontal, 16)
                    .frame(height: 50)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.7)))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line, lineWidth: 1))
                    .padding(.top, 16)
                Link("Crea una chiave su aistudio.google.com", destination: URL(string: "https://aistudio.google.com/apikey")!)
                    .font(Theme.body(14))
                    .foregroundStyle(Theme.inkSoft)
                    .underline()
                    .padding(.top, 8)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(LinearGradient(colors: [p.tint, Theme.paper], startPoint: .topTrailing, endPoint: .center))
        )
    }
}
