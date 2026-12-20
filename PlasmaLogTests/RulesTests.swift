import XCTest

final class RulesTests: XCTestCase {
    let cal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "America/Chicago")!; return c }()
    func at(_ s: String) -> Date { let f = ISO8601DateFormatter(); f.timeZone = cal.timeZone; return f.date(from: s)! }
    func don(_ s: String, deferred: Bool = false, wholeBlood: Bool = false) -> Donation { Donation(date: at(s), basePay: 50, deferred: deferred, wholeBlood: wholeBlood) }

    func testEmptyCanGo() {
        XCTAssertEqual(Rules.eligibility(now: at("2026-12-20T10:00:00-06:00"), donations: [], settings: .init(), calendar: cal), .canGoNow(weekCount: 0))
    }

    func testFortyEightHourGap() {
        let d = [don("2026-12-15T09:40:00-06:00")]
        let next = Rules.earliestNext(after: d, settings: .init(), calendar: cal)
        XCTAssertEqual(next, at("2026-12-17T09:40:00-06:00"))
        XCTAssertEqual(Rules.eligibility(now: at("2026-12-16T12:00:00-06:00"), donations: d, settings: .init(), calendar: cal),
                       .notYet(from: at("2026-12-17T09:40:00-06:00"), weekCount: 1))
    }

    func testCalendarDayGap() {
        var s = RuleSettings(); s.gap = .calendarDay
        let d = [don("2026-12-15T21:00:00-06:00")]
        XCTAssertEqual(Rules.earliestNext(after: d, settings: s, calendar: cal), at("2026-12-17T00:00:00-06:00"))
    }

    func testTwoInSevenDaysBlocksThird() {
        let d = [don("2026-12-14T09:00:00-06:00"), don("2026-12-16T09:00:00-06:00")]
        let e = Rules.eligibility(now: at("2026-12-18T10:00:00-06:00"), donations: d, settings: .init(), calendar: cal)
        XCTAssertEqual(e, .weekFull(from: at("2026-12-21T09:00:00-06:00")))
    }

    func testDeferredNotCounted() {
        let d = [don("2026-12-14T09:00:00-06:00"), don("2026-12-16T09:00:00-06:00", deferred: true)]
        XCTAssertEqual(Rules.eligibility(now: at("2026-12-17T10:00:00-06:00"), donations: d, settings: .init(), calendar: cal), .canGoNow(weekCount: 1))
    }

    func testWholeBloodWaitsEightWeeks() {
        let d = [don("2026-12-01T09:00:00-06:00", wholeBlood: true)]
        guard case .wholeBloodWait(let until) = Rules.eligibility(now: at("2026-12-20T10:00:00-06:00"), donations: d, settings: .init(), calendar: cal) else { return XCTFail() }
        XCTAssertEqual(until, at("2027-01-26T09:00:00-06:00"))
    }

    func testWarnings() {
        let existing = [don("2026-12-14T09:00:00-06:00"), don("2026-12-16T09:00:00-06:00")]
        let w = Rules.warnings(for: don("2026-12-17T09:00:00-06:00"), existing: existing, settings: .init(), calendar: cal)
        XCTAssertEqual(Set(w.map { "\($0)" }), ["tooSoon", "thirdInWeek"])
        XCTAssertTrue(Rules.warnings(for: don("2026-12-22T09:00:00-06:00"), existing: existing, settings: .init(), calendar: cal).isEmpty)
    }

    func testProteinAndSymptoms() {
        var a = don("2026-12-14T09:00:00-06:00"); a.proteinGdL = 5.8; a.symptoms = [.dizzy]
        var b = don("2026-12-16T09:00:00-06:00"); b.proteinGdL = 7.0; b.symptoms = [.tired]
        XCTAssertTrue(Rules.proteinOutside(a)); XCTAssertFalse(Rules.proteinOutside(b))
        XCTAssertTrue(Rules.symptomAlert([a, b]))
        b.symptoms = []; XCTAssertFalse(Rules.symptomAlert([a, b]))
    }

    func testEarningsAndCSV() {
        let c = Center(name: "Northside, \"A\"", basePay: 50)
        var a = don("2026-12-14T09:00:00-06:00"); a.centerID = c.id; a.bonuses = [Bonus(name: "Weekly", amount: 20)]; a.minutes = 100
        var b = don("2026-12-16T09:00:00-06:00", deferred: true); b.centerID = c.id
        let m = Earnings.month(containing: at("2026-12-20T10:00:00-06:00"), [a, b], calendar: cal)
        XCTAssertEqual(m.total, 70); XCTAssertEqual(m.visits, 1); XCTAssertEqual(m.hourly, 42)
        let csv = Earnings.csv([a, b], centers: [c])
        XCTAssertEqual(csv.split(separator: "\n").count, 2)
        XCTAssertTrue(csv.contains("\"Northside, \"\"A\"\"\""))
    }

    func testCenterCodeRoundTripAndReject() {
        let c = Center(name: "Main St Center", basePay: 45, note: "Mon pays more")
        let code = CenterCode.encode(c, bonusNames: ["New donor"])
        let p = CenterCode.decode("Join me: " + code + " thanks")
        XCTAssertEqual(p?.name, "Main St Center"); XCTAssertEqual(p?.basePay, 45); XCTAssertEqual(p?.bonuses, ["New donor"])
        XCTAssertEqual(p?.note, "")  // private note is not shared
        XCTAssertNil(CenterCode.decode("PL1:!!!"))
        XCTAssertNil(CenterCode.decode("hello"))
    }
}
