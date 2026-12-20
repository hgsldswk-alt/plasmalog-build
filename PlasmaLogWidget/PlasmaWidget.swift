import WidgetKit
import SwiftUI

struct PlasmaEntry: TimelineEntry {
    let date: Date
    let eligibility: Eligibility
    let month: MonthSummary
    let weekCount: Int
}

struct PlasmaProvider: TimelineProvider {
    func placeholder(in context: Context) -> PlasmaEntry {
        PlasmaEntry(date: Date(), eligibility: .canGoNow(weekCount: 1), month: MonthSummary(total: 560, visits: 9, minutes: 900, byCenter: [:]), weekCount: 1)
    }
    func getSnapshot(in context: Context, completion: @escaping (PlasmaEntry) -> Void) { completion(entry(Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PlasmaEntry>) -> Void) {
        let now = Date()
        let l = LedgerStore.load()
        var dates = [now]
        if let next = Rules.earliestNext(after: l.donations, settings: l.settings), next > now { dates.append(next) }
        dates.append(Calendar.current.startOfDay(for: now.addingTimeInterval(86_400)))
        completion(Timeline(entries: dates.map { entry($0, ledger: l) }, policy: .atEnd))
    }
    private func entry(_ d: Date, ledger: Ledger? = nil) -> PlasmaEntry {
        let l = ledger ?? LedgerStore.load()
        return PlasmaEntry(date: d, eligibility: Rules.eligibility(now: d, donations: l.donations, settings: l.settings),
                           month: Earnings.month(containing: d, l.donations), weekCount: Rules.countInWindow(ending: d, l.donations))
    }
}

struct PlasmaWidgetView: View {
    let e: PlasmaEntry
    @Environment(\.widgetFamily) var family
    var headline: String {
        switch e.eligibility {
        case .canGoNow: "You can go today"
        case .notYet(let d, _): "Next: " + d.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        case .weekFull(let d): "Opens " + d.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        case .wholeBloodWait(let d): "Wait until " + d.formatted(.dateTime.month(.abbreviated).day())
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Plasma Log").font(.caption2.weight(.bold)).opacity(0.8)
            Text(headline).font(.headline).minimumScaleFactor(0.8).lineLimit(2)
            Text("This week \(e.weekCount) of 2").font(.caption)
            if family != .systemSmall || true {
                Spacer(minLength: 0)
                Text(e.month.total.formatted(.currency(code: "USD"))).font(.system(.title3, design: .rounded).weight(.heavy))
                Text("this month · \(e.month.visits) visits").font(.caption2).opacity(0.85)
            }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) {
            LinearGradient(colors: [Color(red: 0.27, green: 0.03, blue: 0), Color(red: 0.69, green: 0.25, blue: 0.07)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

@main
struct PlasmaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PlasmaNext", provider: PlasmaProvider()) { PlasmaWidgetView(e: $0) }
            .configurationDisplayName("Next visit")
            .description("When you can go next and this month's earnings.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
