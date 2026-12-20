import SwiftUI

struct RootView: View {
    @EnvironmentObject var model: AppModel
    var body: some View {
        TabView {
            HomeView().tabItem { Label("Home", systemImage: "drop.fill") }
            HistoryView().tabItem { Label("History", systemImage: "list.bullet") }
            TrendsView().tabItem { Label("Trends", systemImage: "chart.xyaxis.line") }
            SettingsView().tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var logging = false
    @State private var showPaywall = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScrollView {
                    VStack(spacing: 12) {
                        hero
                        if model.ledger.donations.isEmpty { emptyCard } else { alerts; monthCard; recentCard }
                        tiles
                        Color.clear.frame(height: 70)
                    }
                    .padding(.horizontal, 18)
                }
                .background(Palette.paper.ignoresSafeArea())
                PrimaryButton(title: "Log donation", symbol: "plus") { logging = true }
                    .padding(.horizontal, 18).padding(.bottom, 8)
                    .accessibilityIdentifier("home.log")
            }
            .navigationTitle("Plasma Log")
            .sheet(isPresented: $logging) { LogView(draft: model.ledger.draft(now: Date())) }
            .sheet(isPresented: $showPaywall) { PaywallView() }
        }
    }

    private var hero: some View {
        let e = model.eligibility
        let (pill, line, done): (String, String, Int) = {
            switch e {
            case .canGoNow(let w): return ("You can go today", "This week \(w) of \(model.ledger.settings.maxPer7Days)", w)
            case .notYet(let d, let w): return ("Next: \(d.formatted(.dateTime.weekday(.abbreviated).hour().minute()))", "This week \(w) of \(model.ledger.settings.maxPer7Days)", w)
            case .weekFull(let d): return ("2 of 2 this week", "Next window opens \(d.formatted(.dateTime.weekday(.abbreviated).hour().minute()))", 2)
            case .wholeBloodWait(let d): return ("Whole blood wait", "Plasma usually waits 8 weeks · \(d.formatted(date: .abbreviated, time: .omitted))", 0)
            }
        }()
        let canGo: Bool = { if case .canGoNow = e { return true }; return false }()
        return VStack(alignment: .leading, spacing: 8) {
            Text("Next visit").font(.footnote).opacity(0.85)
            Text(canGo ? "✓ " + pill : pill)
                .font(.subheadline.weight(.heavy))
                .padding(.horizontal, 12).padding(.vertical, 5)
                .background(canGo ? Color(red: 0.91, green: 0.95, blue: 0.86) : Color.white.opacity(0.16), in: Capsule())
                .foregroundStyle(canGo ? Palette.green : .white)
                .accessibilityIdentifier("home.eligibility")
            Text(line).font(.subheadline)
            Text("FDA: up to 2 in 7 days, 2 days apart").font(.caption).opacity(0.75)
            HStack(spacing: 10) {
                ForEach(0..<model.ledger.settings.maxPer7Days, id: \.self) { i in
                    HStack(spacing: 6) {
                        if i < done { Image("canGo").resizable().scaledToFit().frame(width: 24, height: 24) }
                        Text(i < done ? "Done" : "Open").font(.footnote.weight(.bold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(i < done ? Color.white.opacity(0.12) : Palette.gold.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                    .overlay { if i >= done { RoundedRectangle(cornerRadius: 13).strokeBorder(Palette.gold, lineWidth: 2) } }
                    .foregroundStyle(i < done ? .white : Palette.gold)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LinearGradient(colors: [Palette.ox, Color(red: 0.48, green: 0.16, blue: 0.05), Palette.brick], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(alignment: .topTrailing) { Image("hero").resizable().scaledToFit().frame(width: 120, height: 120).offset(x: 4, y: -6).accessibilityHidden(true) }
        .shadow(color: Palette.ox.opacity(0.28), radius: 20, y: 8)
    }

    private var monthCard: some View {
        let m = model.month
        return Card {
            VStack(alignment: .leading, spacing: 6) {
                Text(Date().formatted(.dateTime.month(.wide)) + " earnings").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(m.total.money).font(.system(size: 30, weight: .heavy, design: .rounded)).foregroundStyle(Palette.ox)
                        .accessibilityIdentifier("home.monthTotal")
                    Text("· \(m.visits) visits · avg \(m.average.money)" + (m.hourly.map { " · \($0.money)/hr" } ?? ""))
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
                ForEach(model.ledger.centers.prefix(model.pro ? 9 : 1)) { c in
                    let v = m.byCenter[c.id] ?? 0
                    HStack(spacing: 8) {
                        Text(c.name).font(.footnote).frame(width: 110, alignment: .leading).lineLimit(1)
                        GeometryReader { g in
                            Capsule().fill(Palette.centerColors[c.colorIndex % Palette.centerColors.count])
                                .frame(width: m.total == 0 ? 0 : g.size.width * CGFloat(truncating: (v / m.total) as NSDecimalNumber))
                        }.frame(height: 8)
                        Text(v.money).font(.footnote.weight(.bold))
                    }
                }
                if !model.pro && model.ledger.centers.count > 1 {
                    Button { showPaywall = true } label: { Label("Compare centers with Pro", systemImage: "lock.fill").font(.footnote.weight(.semibold)) }
                        .accessibilityIdentifier("home.compareLocked")
                }
            }
        }
    }

    private var recentCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(model.visible.prefix(2)) { d in
                    HStack(spacing: 10) {
                        let c = model.center(d.centerID)
                        Image(systemName: "house.fill").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 36, height: 36)
                            .background(Palette.centerColors[(c?.colorIndex ?? 0) % Palette.centerColors.count], in: RoundedRectangle(cornerRadius: 11))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(d.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · \(c?.name ?? "—")").font(.subheadline)
                            Text(d.deferred ? "Deferred – not counted" : (d.proteinGdL.map { String(format: "Protein %.1f", $0) } ?? "")).font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Text(d.total.money).font(.subheadline.weight(.bold))
                    }
                    .padding(.vertical, 8)
                }
            }
        }
    }

    @ViewBuilder private var alerts: some View {
        let all = model.ledger.donations
        let now = Date()
        if let last = Rules.countable(all).last, Rules.proteinOutside(last) {
            StateCard(tone: .amber, tag: "Protein", title: "Outside 6.0–9.0 g/dL",
                      detail: "That's the range centers use (21 CFR 630.15). Your center decides — ask staff.", image: "protein")
                .accessibilityIdentifier("home.alert.protein")
        }
        if Rules.symptomAlert(all) {
            StateCard(tone: .brick, tag: "Symptoms", title: "Symptoms two visits in a row",
                      detail: "Consider pausing and talking to your center or a doctor.", image: "symptoms")
                .accessibilityIdentifier("home.alert.symptoms")
        }
        if Rules.needsPhysicalReminder(now: now, all) {
            StateCard(tone: .grey, tag: "Long break", title: "Plan extra time next visit",
                      detail: "After 6 months away, centers often do a new physical.", image: "physical")
        }
        ForEach(model.ledger.centers.filter { c in c.bonusGoal.map { $0.deadline > now && $0.deadline.timeIntervalSince(now) <= 3 * 86_400 } ?? false }) { c in
            let g = c.bonusGoal!
            let done = Rules.countable(all).filter { $0.centerID == c.id && $0.date > g.deadline.addingTimeInterval(-30 * 86_400) }.count
            StateCard(tone: .gold, tag: "Bonus", title: "\(g.title): \(min(done, g.visitsNeeded)) of \(g.visitsNeeded)",
                      detail: "\(c.name) · ends \(g.deadline.formatted(date: .abbreviated, time: .omitted))", image: "bonus")
        }
        if model.month.visits == 0 {
            StateCard(tone: .white, tag: "This month", title: "No donations logged this month",
                      detail: "Your earnings show here after your next visit.", image: "emptyMonth")
        }
    }

    private var emptyCard: some View {
        StateCard(tone: .white, tag: "First time", title: "Log your first donation", detail: "We count FDA's 2-per-week rule for you.", image: "firstOpen")
            .accessibilityIdentifier("home.empty")
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            NavigationLink { HistoryView() } label: { IconTile(symbol: "clock.arrow.circlepath", title: "History", tint: Palette.ox) }
            NavigationLink { TrendsView() } label: { IconTile(symbol: "chart.xyaxis.line", title: "Trends", tint: Palette.olive) }
            NavigationLink { CentersView() } label: { IconTile(symbol: "house.fill", title: "Centers", tint: Palette.brick) }
            NavigationLink { IncomeSummaryView() } label: { IconTile(symbol: "dollarsign", title: "Income", tint: Palette.amber) }
        }
        .buttonStyle(.plain)
    }
}
