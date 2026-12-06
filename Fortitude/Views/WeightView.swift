import SwiftUI
import SwiftData
import Charts

struct WeightView: View {
    enum WeightRange: String, CaseIterable, Identifiable {
        case month = "1M", threeMonths = "3M", year = "1Y", all = "All"
        var id: String { rawValue }
        var days: Int? {
            switch self {
            case .month: return 30
            case .threeMonths: return 90
            case .year: return 365
            case .all: return nil
            }
        }
    }

    @Environment(\.modelContext) private var context
    @Query(sort: \WeightEntry.date, order: .reverse) private var entries: [WeightEntry]
    @State private var value = 75.0
    @State private var range: WeightRange = .threeMonths
    @State private var didLoad = false
    @State private var saved = false

    private var chartEntries: [WeightEntry] {
        guard let days = range.days,
              let from = Calendar.current.date(byAdding: .day, value: -days, to: .now) else { return entries }
        return entries.filter { $0.date >= from }
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 16) {
                    Text("\(String(format: "%.1f", value)) kg")
                        .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                    HStack(spacing: 10) {
                        stepButton("−1", -1)
                        stepButton("−0.1", -0.1)
                        stepButton("+0.1", 0.1)
                        stepButton("+1", 1)
                    }
                    Button(saved ? "Saved ✓" : "Save today") { save() }
                        .buttonStyle(PrimaryButtonStyle())
                }
                .padding(.vertical, 8)
            }
            .listRowBackground(Theme.card)

            if chartEntries.count > 1 {
                Section {
                    Picker("Range", selection: $range) {
                        ForEach(WeightRange.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Chart(chartEntries) { entry in
                        LineMark(x: .value("Date", entry.date), y: .value("kg", entry.kg))
                            .foregroundStyle(Theme.accent)
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("Date", entry.date), y: .value("kg", entry.kg))
                            .foregroundStyle(Theme.accent)
                            .symbolSize(20)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 220)
                    .padding(.vertical, 8)
                }
                .listRowBackground(Theme.card)
            }

            Section("Entries") {
                ForEach(entries) { entry in
                    HStack {
                        Text(entry.date, format: .dateTime.day().month(.abbreviated).year())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(entry.kg.kgText) kg").monospacedDigit()
                    }
                }
                .onDelete { offsets in
                    for i in offsets { context.delete(entries[i]) }
                    try? context.save()
                }
            }
            .listRowBackground(Theme.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle("Body weight")
        .onAppear {
            if !didLoad, let last = entries.first { value = last.kg }
            didLoad = true
        }
    }

    private func stepButton(_ title: String, _ delta: Double) -> some View {
        Button {
            value = max(0, (value + delta) * 10).rounded() / 10
            saved = false
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// One entry per day: saving again today updates it.
    private func save() {
        if let today = entries.first(where: { Calendar.current.isDateInToday($0.date) }) {
            today.kg = value
            today.date = .now
        } else {
            context.insert(WeightEntry(kg: value))
        }
        try? context.save()
        saved = true
    }
}
