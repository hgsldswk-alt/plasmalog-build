import SwiftUI
import Charts

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    @State private var query = ""
    var body: some View {
        let rows = model.visible.filter { query.isEmpty || $0.note.localizedCaseInsensitiveContains(query) || (model.center($0.centerID)?.name.localizedCaseInsensitiveContains(query) ?? false) }
        let groups = Dictionary(grouping: rows) { Calendar.current.dateInterval(of: .month, for: $0.date)!.start }
        List {
            if rows.isEmpty {
                StateCard(tone: .white, tag: "No donations", title: "Nothing logged yet", detail: "Your visits will show here.", image: "emptyMonth").listRowBackground(Color.clear)
            }
            ForEach(groups.keys.sorted(by: >), id: \.self) { m in
                Section(m.formatted(.dateTime.month(.wide).year())) {
                    ForEach(groups[m]!.sorted { $0.date > $1.date }) { d in
                        HStack {
                            VStack(alignment: .leading) {
                                Text("\(d.date.formatted(date: .abbreviated, time: .shortened)) · \(model.center(d.centerID)?.name ?? "—")")
                                if d.deferred { Text("Deferred – not counted").font(.caption).foregroundStyle(Palette.muted) }
                            }
                            Spacer()
                            Text(d.total.money).bold()
                        }
                        .swipeActions { Button("Delete", role: .destructive) { model.delete(d) } }
                    }
                }
            }
            if !model.pro { Section { Text("Free keeps the last 90 days. Pro shows all history.").font(.footnote).foregroundStyle(Palette.muted) } }
        }
        .searchable(text: $query)
        .navigationTitle("History")
        .overlay(alignment: .bottom) {
            if model.lastDeleted != nil {
                Button("Moved to Recently Deleted · Undo") { model.undo() }
                    .padding().background(.thinMaterial, in: Capsule()).padding(.bottom, 12)
                    .accessibilityIdentifier("history.undo")
            }
        }
    }
}

struct TrendsView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        let pts = model.visible.filter { $0.proteinGdL != nil }.sorted { $0.date < $1.date }
        ScrollView {
            VStack(spacing: 12) {
                if pts.count < 3 {
                    StateCard(tone: .white, tag: "Not enough data", title: "Log 3 visits with protein", detail: "…to see your trend line.", image: "fewTrend")
                } else {
                    Card {
                        VStack(alignment: .leading) {
                            Text("Total protein (g/dL)").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted)
                            Chart {
                                RectangleMark(yStart: .value("low", Rules.proteinRange.lowerBound), yEnd: .value("high", Rules.proteinRange.upperBound))
                                    .foregroundStyle(Palette.olive.opacity(0.13))
                                ForEach(pts) { d in
                                    LineMark(x: .value("Date", d.date), y: .value("Protein", d.proteinGdL!)).foregroundStyle(Palette.brick)
                                    PointMark(x: .value("Date", d.date), y: .value("Protein", d.proteinGdL!)).foregroundStyle(Palette.brick)
                                }
                            }
                            .chartYScale(domain: 5...10).frame(height: 170)
                            Text("6.0–9.0 is the range centers use (21 CFR 630.15). Your center decides — this app does not.").font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(Calendar.current.component(.year, from: Date()).description) total").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted)
                        let y = Earnings.year(Calendar.current.component(.year, from: Date()), model.ledger.donations)
                        Text(y.total.money).font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(Palette.ox)
                        Text("\(y.visits) visits").font(.footnote).foregroundStyle(Palette.muted)
                    }
                }
            }
            .padding(18)
        }
        .background(Palette.paper.ignoresSafeArea())
        .navigationTitle("Trends")
    }
}

struct CentersView: View {
    @EnvironmentObject var model: AppModel
    @State private var name = ""
    @State private var base = ""
    @State private var paywall = false
    @State private var importText = ""
    var body: some View {
        List {
            ForEach(model.ledger.centers) { c in
                VStack(alignment: .leading) {
                    Text(c.name).bold()
                    Text("Default \(c.basePay.money)" + (c.defaultMinutes > 0 ? " · \(c.defaultMinutes) min" : "")).font(.caption).foregroundStyle(Palette.muted)
                }
                .swipeActions { ShareLink(item: CenterCode.encode(c, bonusNames: model.ledger.bonusNames)) { Label("Share", systemImage: "square.and.arrow.up") } }
            }
            Section("Add center") {
                TextField("Name", text: $name).accessibilityIdentifier("centers.name")
                TextField("Default base pay", text: $base).keyboardType(.decimalPad)
                Button("Add") {
                    if !model.pro && model.ledger.centers.count >= Launch.freeCenters { paywall = true; return }
                    model.addCenter(Center(name: name.trimmingCharacters(in: .whitespaces), colorIndex: model.ledger.centers.count, basePay: Decimal(string: base) ?? 0))
                    name = ""; base = ""
                }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).accessibilityIdentifier("centers.add")
            }
            Section("Import a center card (PL1:…)") {
                TextField("Paste code", text: $importText)
                Button("Import") {
                    if let p = CenterCode.decode(importText) {
                        model.addCenter(Center(name: p.name, colorIndex: model.ledger.centers.count, basePay: p.basePay, note: p.note)); importText = ""
                    }
                }.disabled(CenterCode.decode(importText) == nil)
            }
        }
        .navigationTitle("Centers")
        .sheet(isPresented: $paywall) { PaywallView() }
    }
}
