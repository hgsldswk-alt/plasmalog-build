import SwiftUI

struct LogView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State var draft: Donation
    @State private var showConsent = false
    @State private var bonusName = "Weekly 2nd visit"
    @State private var bonusText = ""
    @State private var baseText = ""
    @State private var minutesText = ""
    @State private var proteinText = ""
    @State private var weightText = ""
    @State private var hctText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Center", selection: $draft.centerID) {
                        ForEach(model.ledger.centers) { c in Text(c.name).tag(Optional(c.id)) }
                    }
                    .accessibilityIdentifier("log.center")
                    DatePicker("Date & time", selection: $draft.date)
                }
                Section("Pay") {
                    field("Base pay", text: $baseText, id: "log.base")
                    HStack {
                        Picker("Bonus", selection: $bonusName) { ForEach(model.ledger.bonusNames, id: \.self) { Text($0) } }
                        TextField("$0", text: $bonusText).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
                            .accessibilityIdentifier("log.bonus")
                    }
                    field("Time in center (min)", text: $minutesText, id: "log.minutes")
                }
                Section {
                    if model.ledger.healthConsent {
                        field("Total protein g/dL", text: $proteinText, id: "log.protein")
                        field("Weight lb", text: $weightText, id: "log.weight")
                        field("Hct %", text: $hctText, id: "log.hct")
                    } else {
                        Button("Add protein / weight / Hct") { showConsent = true }.accessibilityIdentifier("log.addHealth")
                    }
                } header: { Text("Numbers your center shows you") } footer: { Text("Only record numbers your center gives you. This app does not decide whether you can donate.") }
                Section("How do you feel?") {
                    ForEach(Symptom.allCases, id: \.self) { s in
                        Toggle(s.label, isOn: Binding(get: { draft.symptoms.contains(s) }, set: { if $0 { draft.symptoms.insert(s) } else { draft.symptoms.remove(s) } }))
                    }
                    Toggle("Deferred this time (not counted)", isOn: $draft.deferred).accessibilityIdentifier("log.deferred")
                    if draft.deferred { TextField("Reason (e.g. low protein)", text: $draft.deferralReason) }
                    Toggle("This was a whole blood donation", isOn: $draft.wholeBlood)
                    TextField("Note", text: $draft.note)
                }
                let warnings = Rules.warnings(for: built, existing: model.ledger.donations, settings: model.ledger.settings)
                if !warnings.isEmpty {
                    Section {
                        Label("FDA limits plasma to twice in 7 days, at least 2 days apart. Check the date, or ask your center. You can still save.", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Palette.amber).font(.footnote)
                            .accessibilityIdentifier("log.warning")
                    }
                }
            }
            .navigationTitle("Log donation")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save · \(built.total.money)") { model.save(built); dismiss() }.bold().accessibilityIdentifier("log.save")
                }
            }
            .alert("Before you add health numbers", isPresented: $showConsent) {
                Button("I understand") { model.ledger.healthConsent = true; model.persist() }
                Button("Not now", role: .cancel) {}
            } message: { Text("Only record numbers your center shows you. This app does not decide whether you can donate. Not medical advice.") }
            .onAppear {
                baseText = "\(draft.basePay)"
                minutesText = model.center(draft.centerID)?.defaultMinutes.description ?? ""
            }
        }
    }

    private var built: Donation {
        var d = draft
        d.basePay = Decimal(string: baseText) ?? 0
        if let b = Decimal(string: bonusText), b > 0 { d.bonuses = [Bonus(name: bonusName, amount: b)] } else { d.bonuses = [] }
        d.minutes = Int(minutesText) ?? 0
        d.proteinGdL = Double(proteinText); d.weightLb = Double(weightText); d.hct = Double(hctText)
        return d
    }

    private func field(_ title: String, text: Binding<String>, id: String) -> some View {
        HStack {
            Text(title)
            TextField("—", text: text).keyboardType(.decimalPad).multilineTextAlignment(.trailing).accessibilityIdentifier(id)
        }
    }
}

extension Symptom {
    var label: String {
        switch self {
        case .dizzy: "Dizzy"
        case .fainted: "Fainted"
        case .bruise: "Bruise"
        case .tingling: "Tingling"
        case .tired: "Very tired"
        }
    }
}
