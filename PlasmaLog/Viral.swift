import SwiftUI
import StoreKit
import CoreImage.CIFilterBuiltins

enum Viral {
    static let hashtag = "#PlasmaLog"
    static let milestones = [5, 10, 25, 50, 100]

    static func link(for code: String) -> URL {
        var c = URLComponents(); c.scheme = "plasmalog"; c.host = "center"
        c.queryItems = [URLQueryItem(name: "c", value: code)]
        return c.url!
    }

    static func code(from url: URL) -> String? {
        guard url.scheme == "plasmalog" else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "c" }?.value
    }

    static func qr(_ text: String) -> UIImage? {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8); f.correctionLevel = "M"
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }

    static func milestone(visits: Int) -> Int? { milestones.contains(visits) ? visits : nil }
}

struct MilestoneID: Identifiable { let id: Int }

struct MilestoneCard: View {
    let visits: Int
    let total: String?
    let code: String?
    var body: some View {
        VStack(spacing: 10) {
            Image("milestone").resizable().scaledToFit().frame(width: 120, height: 120)
            Text("\(visits) donations").font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(Palette.ox)
            Text(total.map { "\($0) earned · \(Viral.hashtag)" } ?? Viral.hashtag).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
            if let code, let img = Viral.qr(Viral.link(for: code).absoluteString) {
                Image(uiImage: img).interpolation(.none).resizable().frame(width: 96, height: 96)
                Text("Scan to add my center").font(.caption).foregroundStyle(Palette.muted)
            }
        }
        .padding(22).frame(width: 320)
        .background(Palette.paper, in: RoundedRectangle(cornerRadius: 24))
    }
}

struct MilestoneSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.requestReview) private var requestReview
    let visits: Int
    @State private var showAmount = false
    var body: some View {
        let code = model.ledger.centers.first.map { CenterCode.encode($0, bonusNames: model.ledger.bonusNames) }
        let total = Earnings.summary(model.ledger.donations.filter { $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood }).total.money
        let card = MilestoneCard(visits: visits, total: showAmount ? total : nil, code: code)
        VStack(spacing: 16) {
            card
            Toggle("Show earnings on card", isOn: $showAmount).accessibilityIdentifier("milestone.amount")
            if let img = ImageRenderer(content: card).uiImage {
                ShareLink(item: Image(uiImage: img), preview: SharePreview("\(visits) donations", image: Image(uiImage: img))) {
                    Label("Share card", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).accessibilityIdentifier("milestone.share")
            }
            Button("Done") { dismiss() }.accessibilityIdentifier("milestone.done")
        }
        .padding(20)
        .onAppear { if visits >= 10 && !Launch.uiTesting { requestReview() } }
    }
}
