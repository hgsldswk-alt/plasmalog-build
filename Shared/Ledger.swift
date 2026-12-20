import Foundation

enum Launch {
    static let group = "group.com.hgsldswk.plasmalog"
    static let proID = "com.hgsldswk.plasmalog.unlock"
    static let freeHistoryDays = 90
    static let freeCenters = 1
    static let uiTesting = ProcessInfo.processInfo.arguments.contains("-ui-testing")
}

struct Ledger: Codable, Equatable {
    var version = 1
    var centers: [Center] = []
    var donations: [Donation] = []
    var settings = RuleSettings()
    var bonusNames: [String] = ["New donor", "Weekly 2nd visit", "Promo"]
    var healthConsent = false
    var purchasedPro = false

    var live: [Donation] { donations.filter { $0.deletedAt == nil }.sorted { $0.date > $1.date } }

    func visibleDonations(now: Date, pro: Bool) -> [Donation] {
        guard !pro else { return live }
        let cutoff = now.addingTimeInterval(-Double(Launch.freeHistoryDays) * 86_400)
        return live.filter { $0.date >= cutoff }
    }

    mutating func add(_ d: Donation) { donations.append(d) }

    mutating func softDelete(_ id: UUID, at now: Date) {
        if let i = donations.firstIndex(where: { $0.id == id }) { donations[i].deletedAt = now }
    }

    mutating func undoDelete(_ id: UUID) {
        if let i = donations.firstIndex(where: { $0.id == id }) { donations[i].deletedAt = nil }
    }

    mutating func purge(now: Date) {
        donations.removeAll { ($0.deletedAt.map { now.timeIntervalSince($0) > 30 * 86_400 }) ?? false }
    }

    func draft(now: Date) -> Donation {
        let last = live.first
        return Donation(date: now, centerID: last?.centerID ?? centers.first?.id,
                        basePay: last?.basePay ?? centers.first?.basePay ?? 0)
    }
}

enum LedgerStore {
    static var url: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Launch.group)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("ledger.json")
    }

    static func load(from url: URL = url) -> Ledger {
        guard let data = try? Data(contentsOf: url) else { return Ledger() }
        return (try? decoder.decode(Ledger.self, from: data)) ?? Ledger()
    }

    static func save(_ l: Ledger, to url: URL = url) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(l).write(to: url, options: .atomic)
    }

    static func snapshot(_ l: Ledger, now: Date, dir: URL? = nil) throws {
        let d = dir ?? url.deletingLastPathComponent().appendingPathComponent("snapshots")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        let file = d.appendingPathComponent("ledger-\(f.string(from: now)).json")
        if !FileManager.default.fileExists(atPath: file.path) { try encoder.encode(l).write(to: file, options: .atomic) }
        let all = try FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("ledger-") }.sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in all.dropFirst(30) { try? FileManager.default.removeItem(at: old) }
    }

    static func exportData(_ l: Ledger) throws -> Data { try encoder.encode(l) }

    enum ImportError: Error { case notBackup }
    static func importData(_ data: Data) throws -> Ledger {
        guard let l = try? decoder.decode(Ledger.self, from: data), l.version >= 1 else { throw ImportError.notBackup }
        return l
    }

    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]; return e }()
    static let decoder: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
}
