import SwiftUI
import WidgetKit

@main
struct PlasmaLogApp: App {
    @StateObject private var model = AppModel()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(model)
                .tint(Palette.brick)
                .onOpenURL { model.importLink($0) }
                .sheet(item: Binding(get: { model.milestone.map(MilestoneID.init) }, set: { model.milestone = $0?.id })) {
                    MilestoneSheet(visits: $0.id).environmentObject(model)
                }
        }
    }
}

@MainActor
final class AppModel: ObservableObject {
    @Published var ledger: Ledger
    @Published var lastDeleted: UUID?
    @Published var milestone: Int?
    var now: () -> Date = Date.init

    init() {
        ledger = Launch.uiTesting ? Ledger() : LedgerStore.load()
        if Launch.uiTesting, ProcessInfo.processInfo.arguments.contains("-sample") { ledger = .sample(now: Date()) }
        ledger.purge(now: Date())
        try? LedgerStore.snapshot(ledger, now: Date())
    }

    var pro: Bool { ledger.purchasedPro }
    var visible: [Donation] { ledger.visibleDonations(now: now(), pro: pro) }
    var eligibility: Eligibility { Rules.eligibility(now: now(), donations: ledger.donations, settings: ledger.settings) }
    var month: MonthSummary { Earnings.month(containing: now(), ledger.donations) }

    func center(_ id: UUID?) -> Center? { ledger.centers.first { $0.id == id } }

    func save(_ d: Donation) {
        let isNew = !ledger.donations.contains { $0.id == d.id }
        if let i = ledger.donations.firstIndex(where: { $0.id == d.id }) { ledger.donations[i] = d } else { ledger.add(d) }
        persist()
        if isNew && !d.deferred && !d.wholeBlood {
            milestone = Viral.milestone(visits: ledger.donations.filter { $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood }.count)
        }
    }

    func importLink(_ url: URL) {
        guard let code = Viral.code(from: url), let p = CenterCode.decode(code),
              !ledger.centers.contains(where: { $0.name == p.name }) else { return }
        addCenter(Center(name: p.name, colorIndex: ledger.centers.count, basePay: p.basePay, note: p.note))
    }

    func delete(_ d: Donation) {
        ledger.softDelete(d.id, at: now()); lastDeleted = d.id; persist()
    }

    func undo() {
        if let id = lastDeleted { ledger.undoDelete(id); lastDeleted = nil; persist() }
    }

    func addCenter(_ c: Center) { ledger.centers.append(c); persist() }

    func persist() {
        guard !Launch.uiTesting else { return }
        try? LedgerStore.save(ledger)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

extension Ledger {
    static func sample(now: Date) -> Ledger {
        var l = Ledger()
        let a = Center(name: "Northside Center", colorIndex: 0, basePay: 50, defaultMinutes: 100)
        let b = Center(name: "Main St Center", colorIndex: 1, basePay: 45, defaultMinutes: 90)
        l.centers = [a, b]
        let day: Double = 86_400
        let rows: [(Double, Center, Decimal, Double)] = [(-2, a, 20, 7.2), (-5, b, 10, 7.4), (-9, a, 20, 7.0), (-12, b, 0, 7.3), (-16, a, 20, 6.9), (-19, b, 10, 7.1)]
        for (off, c, bonus, protein) in rows {
            let at = Calendar.current.date(bySettingHour: 10, minute: 30, second: 0, of: now.addingTimeInterval(off * day)) ?? now.addingTimeInterval(off * day)
            var d = Donation(date: at, centerID: c.id, basePay: c.basePay, minutes: c.defaultMinutes)
            if bonus > 0 { d.bonuses = [Bonus(name: "Weekly 2nd visit", amount: bonus)] }
            d.proteinGdL = protein; d.weightLb = 168
            l.donations.append(d)
        }
        l.healthConsent = true
        return l
    }
}
