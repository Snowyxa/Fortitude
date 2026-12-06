import SwiftUI
import SwiftData

struct TodayView: View {
    @Environment(ExerciseLibrary.self) private var library
    @AppStorage(WeekPlan.storageKey) private var planRaw = WeekPlan.defaultRaw
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]

    @State private var swappedType: SessionType?
    @State private var selected = 0
    @State private var loggerBlocks: [SessionBlock] = []
    @State private var loggerSaveAs: SessionType = .pull
    @State private var showLogger = false
    @State private var showTennis = false
    @State private var showSettings = false
    @State private var showPlanner = false
    @State private var detail: Exercise?

    private var plan: WeekPlan { WeekPlan(raw: planRaw) }
    private var today: DayPlan { plan.day(for: .now) }

    /// What's on today (tennis first, then gym). A swap replaces the gym part.
    private var todaySessions: [SessionType] {
        guard let swappedType else { return today.sessions }
        return [swappedType]
    }
    private var current: SessionType? {
        let list = todaySessions
        guard !list.isEmpty else { return nil }
        return list[min(selected, list.count - 1)]
    }
    private var minutes: Int { swappedType == nil ? today.minutes : 60 }
    private var doneToday: [WorkoutSession] {
        sessions.filter { Calendar.current.isDateInToday($0.date) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    WeekStrip(plan: plan, sessions: sessions)
                        .onTapGesture { showPlanner = true }

                    if todaySessions.count > 1 {
                        HStack(spacing: 8) {
                            ForEach(Array(todaySessions.enumerated()), id: \.offset) { i, type in
                                Button { selected = i } label: {
                                    Chip(text: type.shortTitle, selected: min(selected, todaySessions.count - 1) == i)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if let current {
                        header(current)
                        actions(current)
                        ForEach(SessionTemplate.blocks(for: current, minutes: minutes)) { block in
                            VStack(alignment: .leading, spacing: 8) {
                                SectionLabel(text: block.title)
                                Card {
                                    VStack(spacing: 12) {
                                        ForEach(library.resolve(block.items)) { exercise in
                                            Button { detail = exercise } label: {
                                                ExerciseRow(exercise: exercise, showChevron: true)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                }
                            }
                        }
                    } else {
                        restDay
                    }
                }
                .padding()
            }
            .background(Color.black)
            .navigationTitle(Date.now.formatted(.dateTime.weekday(.wide)))
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        ForEach(SessionType.allCases) { type in
                            Button { swappedType = type; selected = 0 } label: { Label(type.title, systemImage: type.icon) }
                        }
                        if swappedType != nil {
                            Button("Back to my plan") { swappedType = nil; selected = 0 }
                        }
                    } label: {
                        Image(systemName: "arrow.triangle.swap")
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showPlanner = true } label: { Image(systemName: "calendar") }
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(item: $detail) { exercise in
                NavigationStack { ExerciseDetailView(exercise: exercise, showsDone: true) }
            }
            .fullScreenCover(isPresented: $showLogger) {
                WorkoutLoggerView(blocks: loggerBlocks, saveAs: loggerSaveAs)
            }
            .sheet(isPresented: $showTennis) {
                TennisLogSheet().presentationDetents([.medium])
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showPlanner) { PlanBuilderView() }
        }
    }

    private func header(_ type: SessionType) -> some View {
        Card {
            HStack(spacing: 14) {
                Image(systemName: type.icon)
                    .font(.title2)
                    .foregroundStyle(.black)
                    .frame(width: 52, height: 52)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text(type.title).font(.title3.weight(.semibold))
                    Text(type.subtitle).font(.subheadline).foregroundStyle(.secondary)
                    if type.isGym {
                        Label("\(minutes) min version", systemImage: "clock")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if swappedType != nil {
                        Text("Swapped from your plan").font(.caption).foregroundStyle(Theme.warning)
                    }
                }
            }
            if type.isGym && today.hasTennis && swappedType == nil {
                Label("Tennis day: keep this short. Upper body only.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(Theme.warning)
                    .padding(.top, 8)
            }
            if !doneToday.isEmpty {
                Label("Done today: " + doneToday.map(\.type.shortTitle).joined(separator: ", "),
                      systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.top, 10)
            }
        }
    }

    @ViewBuilder
    private func actions(_ type: SessionType) -> some View {
        switch type {
        case .tennis:
            VStack(spacing: 10) {
                Button("Log tennis") { showTennis = true }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Start after-tennis stretches") {
                    loggerBlocks = SessionTemplate.blocks(for: .tennis).filter { $0.title == "After tennis" }
                    loggerSaveAs = .recovery
                    showLogger = true
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        case .recovery:
            Button("Start mobility") { startLogger(type) }
                .buttonStyle(PrimaryButtonStyle())
        default:
            Button("Start workout") { startLogger(type) }
                .buttonStyle(PrimaryButtonStyle())
        }
    }

    private var restDay: some View {
        VStack(alignment: .leading, spacing: 14) {
            Card {
                HStack(spacing: 14) {
                    Image(systemName: "moon.zzz")
                        .font(.title2)
                        .frame(width: 52, height: 52)
                        .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Rest day").font(.title3.weight(.semibold))
                        Text("Recovery is training too.").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            Button("Do 15 min mobility anyway") { startLogger(.recovery) }
                .buttonStyle(SecondaryButtonStyle())
        }
    }

    private func startLogger(_ type: SessionType) {
        loggerBlocks = SessionTemplate.blocks(for: type, minutes: minutes)
        loggerSaveAs = type
        showLogger = true
    }
}

// MARK: - Week strip (Mon–Sun with checkmarks)

struct WeekStrip: View {
    let plan: WeekPlan
    let sessions: [WorkoutSession]

    var body: some View {
        let start = ActivityStats.weekStart(.now)
        let active = ActivityStats.activeDays(sessions)
        HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { i in
                let day = ActivityStats.calendar.date(byAdding: .day, value: i, to: start) ?? start
                let isToday = Calendar.current.isDateInToday(day)
                let done = active.contains(ActivityStats.calendar.startOfDay(for: day))
                VStack(spacing: 6) {
                    Text(WeekPlan.dayLetters[i])
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(isToday ? Theme.accent : .secondary)
                    Image(systemName: done ? "checkmark" : plan.days[i].icon)
                        .font(.caption.weight(done ? .bold : .regular))
                        .foregroundStyle(done ? Color.black : Color.white.opacity(0.7))
                        .frame(width: 34, height: 34)
                        .background(done ? Theme.accent : Theme.card, in: Circle())
                        .overlay(Circle().stroke(isToday ? Theme.accent : .clear, lineWidth: 1.5))
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Tennis log

struct TennisLogSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 120
    @State private var note = ""
    private let options = [60, 90, 120, 150, 180]

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                SectionLabel(text: "How long?")
                HStack(spacing: 8) {
                    ForEach(options, id: \.self) { m in
                        Button { minutes = m } label: {
                            Chip(text: label(m), selected: m == minutes)
                        }
                        .buttonStyle(.plain)
                    }
                }
                TextField("Note (optional)", text: $note)
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                Button("Save") {
                    context.insert(WorkoutSession(type: .tennis, durationMinutes: minutes, note: note))
                    try? context.save()
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                Text("Tip: do the after-tennis stretches tonight.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
            .navigationTitle("Log tennis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func label(_ m: Int) -> String {
        m % 60 == 0 ? "\(m / 60)h" : "\(m / 60)h\(m % 60)"
    }
}
