import SwiftUI

// Palette e tipografia: carta avorio, inchiostro bruno, etichette in monospace.
enum Theme {
    static let paper = Color(red: 0.953, green: 0.937, blue: 0.914)      // #F3EFE9
    static let paperDeep = Color(red: 0.902, green: 0.878, blue: 0.847)  // #E6E0D8
    static let ink = Color(red: 0.137, green: 0.110, blue: 0.098)        // #231C19
    static let inkSoft = Color(red: 0.247, green: 0.212, blue: 0.196)    // #3F3632
    static let muted = Color(red: 0.522, green: 0.494, blue: 0.471)      // #857E78
    static let line = Color(red: 0.765, green: 0.741, blue: 0.714)       // #C3BDB6
    static let moss = Color(red: 0.537, green: 0.659, blue: 0.333)       // #89A855
    static let rust = Color(red: 0.776, green: 0.353, blue: 0.180)       // #C65A2E

    static func title(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold, design: .default) }
    static func body(_ size: CGFloat = 16) -> Font { .system(size: size, weight: .regular) }
    static func mono(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .regular, design: .monospaced) }
}

/// Etichetta in maiuscolo monospace, come "47 SPECIE".
struct MonoLabel: View {
    let text: String
    var size: CGFloat = 13
    var color: Color = Theme.muted

    var body: some View {
        Text(text.uppercased())
            .font(Theme.mono(size))
            .tracking(1.2)
            .foregroundStyle(color)
    }
}

/// Bottone tondo con icona (indietro, griglia, più...).
struct CircleIconButton: View {
    let systemName: String
    var dark: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(dark ? Theme.paper : Theme.ink)
                .frame(width: 48, height: 48)
                .background(
                    Circle().fill(dark ? Color.white.opacity(0.06) : Color.white.opacity(0.55))
                )
                .overlay(
                    Circle().stroke(dark ? Color.white.opacity(0.14) : Theme.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// Cerchi e assi tratteggiati dietro all'esemplare, come una tavola da museo.
struct SpecimenGuides: View {
    var color: Color = Theme.line

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width, geo.size.height)
            ZStack {
                Circle()
                    .stroke(color, style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .frame(width: s * 0.98, height: s * 0.98)
                Circle()
                    .stroke(color.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
                    .frame(width: s * 0.62, height: s * 0.62)
                Path { p in
                    p.move(to: CGPoint(x: geo.size.width / 2, y: 0))
                    p.addLine(to: CGPoint(x: geo.size.width / 2, y: geo.size.height))
                    p.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                    p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                }
                .stroke(color.opacity(0.7), style: StrokeStyle(lineWidth: 0.6, dash: [2, 6]))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// Sfondo a puntini della guida.
struct DottedBackground: View {
    var color: Color = Theme.line
    var spacing: CGFloat = 18

    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = spacing / 2
            while y < size.height {
                var x: CGFloat = spacing / 2
                while x < size.width {
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(color))
                    x += spacing
                }
                y += spacing
            }
        }
        .allowsHitTesting(false)
    }
}

/// Bottone pieno chiaro/scuro a pillola.
struct PillButton: View {
    let title: String
    var systemImage: String? = nil
    var filledDark: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage { Image(systemName: systemImage) }
                Text(title).font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(filledDark ? Theme.paper : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(Capsule().fill(filledDark ? Theme.ink : Color.white))
        }
        .buttonStyle(.plain)
    }
}

extension Date {
    var italianShort: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMM yyyy"
        return f.string(from: self)
    }

    var italianLong: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "it_IT")
        f.dateFormat = "d MMMM yyyy · HH:mm"
        return f.string(from: self)
    }
}
