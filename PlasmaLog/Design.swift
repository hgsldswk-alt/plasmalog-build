import SwiftUI

enum Palette {
    static let ox = Color(red: 0x44 / 255, green: 0x08 / 255, blue: 0x00 / 255)
    static let brick = Color(red: 0xB0 / 255, green: 0x41 / 255, blue: 0x11 / 255)
    static let olive = Color(red: 0xA7 / 255, green: 0x9D / 255, blue: 0x2C / 255)
    static let gold = Color(red: 0xD4 / 255, green: 0xA7 / 255, blue: 0x3A / 255)
    static let amber = Color(red: 0xE3 / 255, green: 0x9A / 255, blue: 0x2E / 255)
    static let cream = Color(red: 0xF9 / 255, green: 0xF0 / 255, blue: 0xBE / 255)
    static let paper = Color(red: 0xFB / 255, green: 0xF6 / 255, blue: 0xE4 / 255)
    static let ink = Color(red: 0x2A / 255, green: 0x1A / 255, blue: 0x12 / 255)
    static let muted = Color(red: 0x6E / 255, green: 0x5E / 255, blue: 0x52 / 255)
    static let green = Color(red: 0x4E / 255, green: 0x7A / 255, blue: 0x3A / 255)
    static let centerColors = [brick, olive, amber, ox, green]
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: Palette.ox.opacity(0.07), radius: 12, y: 4)
    }
}

struct IconTile: View {
    let symbol: String
    let title: String
    let tint: Color
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(tint, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            Text(title).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: Palette.ox.opacity(0.06), radius: 10, y: 3)
    }
}

struct PrimaryButton: View {
    let title: String
    var symbol: String? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let symbol { Image(systemName: symbol) }
                Text(title)
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Palette.brick, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct StateCard: View {
    enum Tone { case main, green, amber, brick, gold, grey, white }
    let tone: Tone
    let tag: String
    let title: String
    let detail: String
    let image: String

    private var bg: AnyShapeStyle {
        switch tone {
        case .main: AnyShapeStyle(LinearGradient(colors: [Palette.ox, Color(red: 0.48, green: 0.16, blue: 0.05)], startPoint: .topLeading, endPoint: .bottomTrailing))
        case .green: AnyShapeStyle(Palette.green)
        case .amber: AnyShapeStyle(Palette.amber)
        case .brick: AnyShapeStyle(Palette.brick)
        case .gold: AnyShapeStyle(Palette.gold)
        case .grey: AnyShapeStyle(Color(red: 0.95, green: 0.92, blue: 0.83))
        case .white: AnyShapeStyle(Color.white)
        }
    }
    private var fg: Color { [.grey, .white, .amber, .gold].contains(tone) ? Palette.ink : .white }

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(tag).font(.caption.weight(.heavy)).padding(.horizontal, 8).padding(.vertical, 3)
                    .background(fg.opacity(0.15), in: Capsule())
                Text(title).font(.headline)
                Text(detail).font(.footnote).opacity(0.9)
            }
            Spacer(minLength: 0)
            Image(image).resizable().scaledToFit().frame(width: 84, height: 84).accessibilityHidden(true)
        }
        .foregroundStyle(fg)
        .padding(14)
        .background(bg, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            if tone == .white {
                RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color(red: 0.88, green: 0.81, blue: 0.63), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
            }
        }
    }
}

extension Decimal {
    var money: String {
        let f = NumberFormatter(); f.numberStyle = .currency; f.currencyCode = "USD"; f.maximumFractionDigits = 2
        return f.string(from: self as NSDecimalNumber) ?? "$\(self)"
    }
}
