import SwiftUI

/// Build your week in 4 quick steps. Then tweak any day by tapping it.
struct PlanBuilderView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(WeekPlan.storageKey) private var planRaw = WeekPlan.defaultRaw
    @AppStorage(PlanInputs.storageKey) private var inputsRaw = ""

    @State private var inputs = PlanInputs.standard
    @State private var draft = WeekPlan(raw: WeekPlan.defaultRaw)
    @State private var notes: [String] = []
    @State private var loaded = false
    @State private var skipNextChange = false
    @State private var aiNote = ""
    @State private var aiLoading = false
    @State private var aiError: String?
    @State private var saved = false

    private let minuteOptions = [30, 45, 60, 75, 90]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    step(1, "When do you play tennis?") {
                        DayPicker(selection: $inputs.tennisDays)
                    }

                    step(2, "When can you go to the gym?") {
                        DayPicker(selection: $inputs.gymDays)
                        Text("Pick all days that could work. The plan chooses the best ones.")
                            .font(.caption).foregroundStyle(.secondary)
                    }

                    step(3, "How many gym sessions?") {
                        Picker("Sessions", selection: $inputs.gymCount) {
                            Text("2").tag(2)
                            Text("3").tag(3)
                            Text("4").tag(4)
                        }
                        .pickerStyle(.segmented)
                        if !inputs.gymDays.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(inputs.gymDays.sorted(), id: \.self) { d in
                                    HStack {
                                        Text(WeekPlan.shortDayNames[d]).frame(width: 40, alignment: .leading)
                                        Picker("Minutes", selection: $inputs.minutes[d]) {
                                            ForEach(minuteOptions, id: \.self) { Text("\($0)").tag($0) }
                                        }
                                        .pickerStyle(.segmented)
                                        Text("min").font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                    }

                    step(4, "How busy is school?") {
                        Picker("School", selection: $inputs.busyness) {
                            ForEach(Busyness.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Text(inputs.busyness.explanation).font(.caption).foregroundStyle(.secondary)
                    }

                    preview

                    aiBox
                }
                .padding()
            }
            .background(Color.black)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Plan my week")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .onAppear {
                guard !loaded else { return }
                let stored = PlanInputs.load(inputsRaw)
                if stored != inputs {
                    skipNextChange = true   // loading old answers must not replace your plan
                    inputs = stored
                }
                draft = WeekPlan(raw: planRaw)
                loaded = true
            }
            .onChange(of: inputs) {
                guard loaded else { return }
                if skipNextChange { skipNextChange = false; return }
                inputsRaw = inputs.raw
                let suggestion = PlanGenerator.make(inputs)
                draft = suggestion.plan
                notes = suggestion.notes
                saved = false
            }
        }
    }

    // MARK: Preview + save

    private var preview: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Your week · tap a day to change it")
            VStack(spacing: 0) {
                ForEach(0..<7, id: \.self) { i in
                    DayRow(index: i, day: $draft.days[i], minuteOptions: minuteOptions)
                        .onChange(of: draft.days[i]) { saved = false }
                    if i < 6 { Divider().overlay(Color.white.opacity(0.08)) }
                }
            }
            .padding(.horizontal, 14)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            HStack(spacing: 16) {
                Label("\(draft.gymDays) gym", systemImage: "dumbbell")
                Label("\(draft.tennisDays) tennis", systemImage: "figure.tennis")
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)

            ForEach(notes, id: \.self) { note in
                Text("→ " + note).font(.subheadline)
            }
            ForEach(draft.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(Theme.warning)
            }

            Button(saved ? "Saved ✓" : "Use this plan") {
                planRaw = draft.raw
                saved = true
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 4)

            Button("Suggest again from my answers") {
                let suggestion = PlanGenerator.make(inputs)
                draft = suggestion.plan
                notes = suggestion.notes
                saved = false
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: AI

    @ViewBuilder
    private var aiBox: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Ask AI (optional)")
            TextField("e.g. Exam on Thursday. Tired legs after Sunday. Want more mobility.", text: $aiNote, axis: .vertical)
                .lineLimit(2...5)
                .padding(12)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            if ClaudeClient.hasKey {
                Button {
                    askAI()
                } label: {
                    if aiLoading {
                        ProgressView().tint(.white)
                    } else {
                        Label("Suggest with AI", systemImage: "sparkles")
                    }
                }
                .buttonStyle(SecondaryButtonStyle())
                .disabled(aiLoading)
            } else {
                Text("Add a Claude API key in Settings to use this.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let aiError {
                Text(aiError).font(.footnote).foregroundStyle(Theme.danger)
            }
        }
    }

    private func askAI() {
        aiLoading = true
        aiError = nil
        let currentInputs = inputs
        let current = draft
        let note = aiNote
        Task {
            do {
                let suggestion = try await PlanAI.suggest(inputs: currentInputs, current: current, note: note)
                draft = suggestion.plan
                notes = suggestion.notes
                saved = false
            } catch {
                aiError = error.localizedDescription
            }
            aiLoading = false
        }
    }

    // MARK: Helpers

    private func step<Content: View>(_ number: Int, _ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text("\(number)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.black)
                    .frame(width: 24, height: 24)
                    .background(Theme.accent, in: Circle())
                Text(title).font(.headline)
            }
            content()
        }
    }
}

/// Seven round day buttons. Tap to turn on/off.
struct DayPicker: View {
    @Binding var selection: [Int]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { d in
                let on = selection.contains(d)
                Button {
                    if on { selection.removeAll { $0 == d } } else { selection.append(d); selection.sort() }
                } label: {
                    Text(WeekPlan.shortDayNames[d])
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(on ? Color.black : Color.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(on ? Theme.accent : Theme.cardStrong, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// One day in the preview. Tap to pick sessions and time.
struct DayRow: View {
    let index: Int
    @Binding var day: DayPlan
    let minuteOptions: [Int]

    var body: some View {
        Menu {
            Section("Gym") {
                Button("No gym") { setGym(nil) }
                ForEach(SessionType.gymTypes) { type in
                    Button { setGym(type) } label: {
                        if day.gym == type { Label(type.shortTitle, systemImage: "checkmark") } else { Text(type.shortTitle) }
                    }
                }
            }
            Section {
                Button { toggle(.tennis) } label: {
                    Label(day.hasTennis ? "Remove tennis" : "Add tennis", systemImage: "figure.tennis")
                }
                Button { toggle(.recovery) } label: {
                    Label(day.sessions.contains(.recovery) ? "Remove mobility" : "Add mobility", systemImage: "figure.mind.and.body")
                }
            }
            if day.gym != nil {
                Section("Gym time") {
                    ForEach(minuteOptions, id: \.self) { m in
                        Button { day.minutes = m } label: {
                            if day.minutes == m { Label("\(m) min", systemImage: "checkmark") } else { Text("\(m) min") }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Text(WeekPlan.shortDayNames[index])
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, alignment: .leading)
                Image(systemName: day.icon)
                    .frame(width: 24)
                    .foregroundStyle(day.isRest ? Color.secondary : Theme.accent)
                Text(day.summary).foregroundStyle(.white)
                Spacer()
                if day.gym != nil {
                    Text("\(day.minutes) min").font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.tertiary)
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
    }

    private func setGym(_ type: SessionType?) {
        var sessions = day.sessions.filter { !$0.isGym }
        if let type { sessions.append(type) }
        day.sessions = order(sessions)
    }

    private func toggle(_ type: SessionType) {
        if day.sessions.contains(type) {
            day.sessions.removeAll { $0 == type }
        } else {
            day.sessions = order(day.sessions + [type])
        }
    }

    /// Tennis first, then gym, then mobility.
    private func order(_ sessions: [SessionType]) -> [SessionType] {
        sessions.sorted { rank($0) < rank($1) }
    }

    private func rank(_ type: SessionType) -> Int {
        if type == .tennis { return 0 }
        if type.isGym { return 1 }
        return 2
    }
}
