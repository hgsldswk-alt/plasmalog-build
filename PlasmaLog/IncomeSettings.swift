import SwiftUI
import StoreKit
import UIKit

struct IncomeSummaryView: View {
    @EnvironmentObject var model: AppModel
    @State private var year = Calendar.current.component(.year, from: Date())
    @State private var paywall = false
    var body: some View {
        let s = Earnings.year(year, model.ledger.donations)
        let byMonth = Dictionary(grouping: model.ledger.donations.filter { $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood && Calendar.current.component(.year, from: $0.date) == year }) { Calendar.current.component(.month, from: $0.date) }
        List {
            Picker("Year", selection: $year) { ForEach((year - 3)...(Calendar.current.component(.year, from: Date())), id: \.self) { Text(String($0)).tag($0) } }
                .pickerStyle(.segmented)
            Section("For you or your tax preparer · not tax advice") {
                ForEach(byMonth.keys.sorted(), id: \.self) { m in
                    let ms = Earnings.summary(byMonth[m]!)
                    HStack { Text(Calendar.current.monthSymbols[m - 1]); Spacer(); Text("\(ms.visits) visits").foregroundStyle(Palette.muted); Text(ms.total.money).bold() }
                }
                ForEach(model.ledger.centers) { c in
                    HStack { Text(c.name); Spacer(); Text((s.byCenter[c.id] ?? 0).money).bold() }
                }
                HStack { Text("Total").bold(); Spacer(); Text("\(s.visits) visits"); Text(s.total.money).font(.headline).foregroundStyle(Palette.ox) }
                    .accessibilityIdentifier("income.total")
            }
            Section {
                if model.pro {
                    ShareLink(item: csvFile(), preview: SharePreview("Plasma Log \(String(year)).csv")) { Label("Share CSV", systemImage: "tablecells") }
                    ShareLink(item: pdfFile(s), preview: SharePreview("Plasma Log \(String(year)).pdf")) { Label("Share PDF", systemImage: "doc.richtext") }
                } else {
                    Button { paywall = true } label: { Label("Export PDF / CSV with Pro", systemImage: "lock.fill") }.accessibilityIdentifier("income.locked")
                }
            }
        }
        .navigationTitle("Income summary")
        .sheet(isPresented: $paywall) { PaywallView() }
    }

    private func csvFile() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Plasma Log \(year).csv")
        let rows = model.ledger.donations.filter { Calendar.current.component(.year, from: $0.date) == year }
        try? Earnings.csv(rows, centers: model.ledger.centers).write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func pdfFile(_ s: MonthSummary) -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Plasma Log \(year).pdf")
        let r = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 612, height: 792))
        try? r.writePDF(to: url) { ctx in
            ctx.beginPage()
            var y: CGFloat = 48
            func line(_ t: String, _ font: UIFont = .systemFont(ofSize: 12)) { (t as NSString).draw(at: CGPoint(x: 48, y: y), withAttributes: [.font: font]); y += font.lineHeight + 6 }
            line("Plasma Log · Income summary \(year)", .boldSystemFont(ofSize: 18))
            line("For you or your tax preparer · not tax advice", .systemFont(ofSize: 10))
            y += 8
            let f = DateFormatter(); f.dateStyle = .medium
            for d in model.ledger.donations.filter({ $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood && Calendar.current.component(.year, from: $0.date) == year }).sorted(by: { $0.date < $1.date }) {
                if y > 740 { ctx.beginPage(); y = 48 }
                line("\(f.string(from: d.date))   \(model.center(d.centerID)?.name ?? "")   base \(d.basePay.money)   bonus \(d.bonuses.reduce(Decimal(0)) { $0 + $1.amount }.money)   total \(d.total.money)")
            }
            y += 8
            line("Total \(s.visits) visits   \(s.total.money)", .boldSystemFont(ofSize: 14))
        }
        return url
    }
}

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @State private var paywall = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Visit rule") {
                    Picker("Gap", selection: $model.ledger.settings.gap) {
                        Text("48 hours").tag(GapRule.hours48)
                        Text("One full day between").tag(GapRule.calendarDay)
                    }
                    Stepper("Max \(model.ledger.settings.maxPer7Days) in 7 days", value: $model.ledger.settings.maxPer7Days, in: 1...3)
                    Text("FDA: 21 CFR 640.65(b)(8). If rules change, adjust here.").font(.caption).foregroundStyle(Palette.muted)
                }
                Section("Backup") {
                    ShareLink(item: backupFile(), preview: SharePreview("Plasma Log backup")) { Label("Export backup", systemImage: "square.and.arrow.up") }
                }
                Section {
                    if model.pro { Label("Pro unlocked", systemImage: "checkmark.seal.fill") }
                    else { Button("Plasma Log Pro · one purchase") { paywall = true }.accessibilityIdentifier("settings.pro") }
                    Button("Restore purchase") { Task { try? await AppStore.sync(); await Store.refresh(model) } }
                    Link("Contact us", destination: URL(string: "mailto:2522855586@qq.com?subject=Plasma%20Log")!)
                }
                Section("About") {
                    Text("Not medical advice. Your plasma center decides eligibility. Numbers you log stay on this iPhone.").font(.footnote)
                }
            }
            .navigationTitle("Settings")
            .onChange(of: model.ledger.settings) { _, _ in model.persist() }
            .sheet(isPresented: $paywall) { PaywallView() }
        }
    }

    private func backupFile() -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("PlasmaLog.plasmalog")
        try? LedgerStore.exportData(model.ledger).write(to: url)
        return url
    }
}

enum Store {
    @MainActor static func refresh(_ model: AppModel) async {
        for await r in Transaction.currentEntitlements {
            if case .verified(let t) = r, t.productID == Launch.proID { model.ledger.purchasedPro = true; model.persist() }
        }
    }
}

struct PaywallView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var product: Product?
    @State private var failed = false
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                Image("milestone").resizable().scaledToFit().frame(width: 140, height: 140)
                Text("Plasma Log Pro").font(.title.bold())
                Text("One purchase. Yours forever.").foregroundStyle(Palette.muted)
                feat("house.fill", Palette.brick, "Unlimited centers + $/hr", "See which center really pays more")
                feat("clock.arrow.circlepath", Palette.ox, "All history & full-year trends", "Free keeps the last 90 days")
                feat("dollarsign", Palette.amber, "Income summary PDF / CSV", "Every visit, ready for tax time")
                feat("star.fill", Palette.olive, "Bonus deadlines & new-donor progress", "Reminds you 3 days before")
                PrimaryButton(title: "Unlock for \(product?.displayPrice ?? "$2.99")") {
                    Task {
                        guard let p = product else { failed = true; return }
                        if case .success(.verified(let t)) = try? await p.purchase() { await t.finish(); model.ledger.purchasedPro = true; model.persist(); dismiss() } else { failed = true }
                    }
                }
                .accessibilityIdentifier("paywall.buy")
                if failed { Text("Purchase didn't go through. You weren't charged.").font(.footnote).foregroundStyle(Palette.brick) }
                Text("No subscription · no ads").font(.footnote).foregroundStyle(Palette.muted)
                Button("Restore purchase") { Task { try? await AppStore.sync(); await Store.refresh(model); if model.pro { dismiss() } } }.font(.footnote)
                Button("Not now") { dismiss() }.font(.footnote).accessibilityIdentifier("paywall.close")
            }
            .padding(20)
        }
        .background(LinearGradient(colors: [Color(red: 1, green: 0.97, blue: 0.87), Palette.paper], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .task { product = try? await Product.products(for: [Launch.proID]).first }
    }

    private func feat(_ s: String, _ c: Color, _ t: String, _ d: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: s).foregroundStyle(.white).frame(width: 36, height: 36).background(c, in: RoundedRectangle(cornerRadius: 11))
            VStack(alignment: .leading) { Text(t).font(.subheadline.bold()); Text(d).font(.caption).foregroundStyle(Palette.muted) }
            Spacer()
        }
        .padding(10).background(Color.white, in: RoundedRectangle(cornerRadius: 14))
    }
}
