import Foundation


struct Center: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var name: String
    var colorIndex: Int = 0
    var basePay: Decimal = 0
    var defaultMinutes: Int = 0
    var note: String = ""
    var bonusGoal: BonusGoal?
}

struct BonusGoal: Codable, Equatable, Hashable {
    var title: String
    var visitsNeeded: Int
    var deadline: Date
}

struct Bonus: Codable, Equatable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var amount: Decimal
}

enum Symptom: String, Codable, CaseIterable, Hashable {
    case dizzy, fainted, bruise, tingling, tired
}

struct Donation: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var date: Date
    var centerID: UUID?
    var basePay: Decimal = 0
    var bonuses: [Bonus] = []
    var minutes: Int = 0
    var weightLb: Double?
    var proteinGdL: Double?
    var hct: Double?
    var symptoms: Set<Symptom> = []
    var deferred = false
    var deferralReason = ""
    var wholeBlood = false
    var note = ""
    var deletedAt: Date?

    var total: Decimal { deferred ? 0 : basePay + bonuses.reduce(0) { $0 + $1.amount } }
    var counts: Bool { !deferred && !wholeBlood && deletedAt == nil }
}

enum GapRule: String, Codable, CaseIterable {
    case hours48
    case calendarDay
}

struct RuleSettings: Codable, Equatable {
    var gap: GapRule = .hours48
    var maxPer7Days = 2
    var wholeBloodWeeks = 8
}

enum Eligibility: Equatable {
    case canGoNow(weekCount: Int)
    case notYet(from: Date, weekCount: Int)
    case weekFull(from: Date)
    case wholeBloodWait(until: Date)
}

enum Rules {
    static func countable(_ all: [Donation]) -> [Donation] {
        all.filter { $0.counts }.sorted { $0.date < $1.date }
    }

    static func earliestNext(after all: [Donation], settings: RuleSettings, calendar: Calendar = .current) -> Date? {
        let list = countable(all)
        var candidates: [Date] = []
        if let last = list.last {
            switch settings.gap {
            case .hours48:
                candidates.append(last.date.addingTimeInterval(48 * 3600))
            case .calendarDay:
                let startOfLast = calendar.startOfDay(for: last.date)
                candidates.append(calendar.date(byAdding: .day, value: 2, to: startOfLast)!)
            }
        }
        if settings.maxPer7Days > 0, list.count >= settings.maxPer7Days {
            let k = list[list.count - settings.maxPer7Days]
            candidates.append(k.date.addingTimeInterval(7 * 86_400))
        }
        if let wb = all.filter({ $0.wholeBlood && $0.deletedAt == nil }).map(\.date).max() {
            candidates.append(calendar.date(byAdding: .weekOfYear, value: settings.wholeBloodWeeks, to: wb)!)
        }
        return candidates.max()
    }

    static func countInWindow(ending now: Date, _ all: [Donation]) -> Int {
        countable(all).filter { $0.date > now.addingTimeInterval(-7 * 86_400) && $0.date <= now }.count
    }

    static func eligibility(now: Date, donations all: [Donation], settings: RuleSettings, calendar: Calendar = .current) -> Eligibility {
        let week = countInWindow(ending: now, all)
        if let wb = all.filter({ $0.wholeBlood && $0.deletedAt == nil }).map(\.date).max() {
            let until = calendar.date(byAdding: .weekOfYear, value: settings.wholeBloodWeeks, to: wb)!
            if until > now { return .wholeBloodWait(until: until) }
        }
        guard let next = earliestNext(after: all, settings: settings, calendar: calendar), next > now else {
            return .canGoNow(weekCount: week)
        }
        if week >= settings.maxPer7Days { return .weekFull(from: next) }
        return .notYet(from: next, weekCount: week)
    }

    enum Warning: Equatable { case tooSoon, thirdInWeek }

    static func warnings(for new: Donation, existing: [Donation], settings: RuleSettings, calendar: Calendar = .current) -> [Warning] {
        guard new.counts else { return [] }
        let others = countable(existing.filter { $0.id != new.id })
        var out: [Warning] = []
        if let prev = others.last(where: { $0.date <= new.date }) {
            let ok: Bool
            switch settings.gap {
            case .hours48: ok = new.date.timeIntervalSince(prev.date) >= 48 * 3600
            case .calendarDay: ok = calendar.dateComponents([.day], from: calendar.startOfDay(for: prev.date), to: calendar.startOfDay(for: new.date)).day! >= 2
            }
            if !ok { out.append(.tooSoon) }
        }
        let window = others.filter { $0.date > new.date.addingTimeInterval(-7 * 86_400) && $0.date <= new.date }
        if window.count >= settings.maxPer7Days { out.append(.thirdInWeek) }
        return out
    }

    static let proteinRange = 6.0...9.0

    static func proteinOutside(_ d: Donation) -> Bool {
        guard let p = d.proteinGdL else { return false }
        return !proteinRange.contains(p)
    }

    static func symptomAlert(_ all: [Donation]) -> Bool {
        let list = all.filter { $0.deletedAt == nil && !$0.wholeBlood }.sorted { $0.date < $1.date }
        guard let last = list.last else { return false }
        if last.symptoms.contains(.fainted) { return true }
        guard list.count >= 2 else { return false }
        return !last.symptoms.isEmpty && !list[list.count - 2].symptoms.isEmpty
    }

    static func needsPhysicalReminder(now: Date, _ all: [Donation]) -> Bool {
        guard let last = countable(all).last else { return false }
        return now.timeIntervalSince(last.date) >= 182 * 86_400
    }
}

struct MonthSummary: Equatable {
    var total: Decimal
    var visits: Int
    var minutes: Int
    var byCenter: [UUID?: Decimal]
    var average: Decimal { visits == 0 ? 0 : total / Decimal(visits) }
    var hourly: Decimal? {
        guard minutes > 0 else { return nil }
        var raw = total * 60 / Decimal(minutes), out = Decimal()
        NSDecimalRound(&out, &raw, 2, .plain)
        return out
    }
}

enum Earnings {
    static func month(containing day: Date, _ all: [Donation], calendar: Calendar = .current) -> MonthSummary {
        let iv = calendar.dateInterval(of: .month, for: day)!
        return summary(all.filter { iv.contains($0.date) })
    }

    static func year(_ y: Int, _ all: [Donation], calendar: Calendar = .current) -> MonthSummary {
        summary(all.filter { calendar.component(.year, from: $0.date) == y })
    }

    static func summary(_ list: [Donation]) -> MonthSummary {
        let paid = list.filter { $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood }
        var by: [UUID?: Decimal] = [:]
        for d in paid { by[d.centerID, default: 0] += d.total }
        return MonthSummary(total: paid.reduce(0) { $0 + $1.total }, visits: paid.count,
                            minutes: paid.filter { $0.minutes > 0 }.reduce(0) { $0 + $1.minutes }, byCenter: by)
    }

    static func csv(_ all: [Donation], centers: [Center]) -> String {
        let names = Dictionary(uniqueKeysWithValues: centers.map { ($0.id, $0.name) })
        let f = ISO8601DateFormatter(); f.formatOptions = [.withFullDate]
        func esc(_ s: String) -> String { s.contains(where: { ",\"\n".contains($0) }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s }
        var rows = ["date,center,base,bonuses,total,minutes,notes"]
        for d in all.filter({ $0.deletedAt == nil && !$0.deferred && !$0.wholeBlood }).sorted(by: { $0.date < $1.date }) {
            let bonus = d.bonuses.reduce(Decimal(0)) { $0 + $1.amount }
            rows.append([f.string(from: d.date), esc(d.centerID.flatMap { names[$0] } ?? ""), "\(d.basePay)", "\(bonus)", "\(d.total)", "\(d.minutes)", esc(d.note)].joined(separator: ","))
        }
        return rows.joined(separator: "\n") + "\n"
    }
}

enum CenterCode {
    static let prefix = "PL1:"
    struct Payload: Codable, Equatable { var v = 1; var name: String; var basePay: Decimal; var note: String; var bonuses: [String] }

    static func encode(_ c: Center, bonusNames: [String]) -> String {
        let p = Payload(name: c.name, basePay: c.basePay, note: "", bonuses: bonusNames)  // private notes never leave the phone
        let data = try! JSONEncoder().encode(p)
        return prefix + data.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    static func decode(_ text: String) -> Payload? {
        guard let r = text.range(of: prefix) else { return nil }
        var b = String(text[r.upperBound...].prefix { !$0.isWhitespace })
        b = b.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        guard let d = Data(base64Encoded: b), d.count < 4096, let p = try? JSONDecoder().decode(Payload.self, from: d), p.v == 1,
              !p.name.trimmingCharacters(in: .whitespaces).isEmpty, p.name.count <= 60 else { return nil }
        return p
    }
}
