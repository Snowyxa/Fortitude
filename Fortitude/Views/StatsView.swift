import SwiftUI
import SwiftData
import Charts

enum ActivityStats {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2          // Monday
        c.minimumDaysInFirstWeek = 4
        return c
    }

    static func weekStart(_ date: Date) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func activeDays(_ sessions: [WorkoutSession]) -> Set<Date> {
        Set(sessions.map { calendar.startOfDay(for: $0.date) })
    }

    static func daysActive(inWeekStarting start: Date, _ days: Set<Date>) -> Int {
        (0..<7).filter { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return false }
            return days.contains(day)
        }.count
    }

    /// Weeks in a row where you hit your plan (one missed day allowed).
    static func weekStreak(_ sessions: [WorkoutSession], plannedDays: Int) -> Int {
        let goal = max(1, plannedDays - 1)
        let days = activeDays(sessions)
        var week = weekStart(.now)
        var streak = 0
        // This week only counts once it is reached; it never breaks the streak.
        if daysActive(inWeekStarting: week, days) >= goal { streak += 1 }
        while true {
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { break }
            week = previous
            if daysActive(inWeekStarting: week, days) >= goal { streak += 1 } else { break }
        }
        return streak
    }
}

struct StatsView: View {
    @Query(sort: \WorkoutSession.date, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \WeightEntry.date) private var weights: [WeightEntry]
    @AppStorage(WeekPlan.storageKey) private var planRaw = WeekPlan.defaultRaw

    private var plan: WeekPlan { WeekPlan(raw: planRaw) }

    var body: some View {
        let days = ActivityStats.activeDays(sessions)
        let thisWeek = ActivityStats.daysActive(inWeekStarting: ActivityStats.weekStart(.now), days)
        let streak = ActivityStats.weekStreak(sessions, plannedDays: plan.activeDaysPerWeek)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        StatTile(title: "Week streak", value: "\(streak)", unit: streak == 1 ? "week" : "weeks")
                        StatTile(title: "This week", value: "\(thisWeek)/\(plan.activeDaysPerWeek)", unit: "days")
                        StatTile(title: "Total", value: "\(sessions.count)", unit: "sessions")
                    }

                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel(text: "Last 12 weeks")
                            ActivityGrid(sessions: sessions)
                            Text("A week counts for your streak when you hit your plan. One missed day is OK.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }

                    NavigationLink { WeightView() } label: { weightCard }
                        .buttonStyle(.plain)

                    SectionLabel(text: "History").padding(.top, 4)
                    if sessions.isEmpty {
                        Card { Text("No sessions yet. Start one on the Today tab.").foregroundStyle(.secondary) }
                    }
                    ForEach(sessions.prefix(60)) { session in
                        NavigationLink { SessionDetailView(session: session) } label: { HistoryRow(session: session) }
                            .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(Color.black)
            .navigationTitle("Progress")
        }
    }

    private var weightCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    SectionLabel(text: "Body weight")
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                }
                if let last = weights.last {
                    Text("\(last.kg.kgText) kg").font(.title.bold())
                    if weights.count > 1 {
                        Chart(weights.suffix(30)) { entry in
                            LineMark(x: .value("Date", entry.date), y: .value("kg", entry.kg))
                                .foregroundStyle(Theme.accent)
                                .interpolationMethod(.catmullRom)
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .chartXAxis(.hidden)
                        .chartYAxis(.hidden)
                        .frame(height: 70)
                    }
                } else {
                    Text("Tap to add your first weigh-in").foregroundStyle(.secondary)
                }
            }
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    let unit: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.bold().monospacedDigit()).foregroundStyle(Theme.accent)
            Text(unit).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// 12 columns (weeks) × 7 rows (Mon–Sun). Green = trained that day.
struct ActivityGrid: View {
    let sessions: [WorkoutSession]
    private let weeks = 12

    var body: some View {
        let cal = ActivityStats.calendar
        let counts = Dictionary(grouping: sessions) { cal.startOfDay(for: $0.date) }.mapValues(\.count)
        let thisWeek = ActivityStats.weekStart(.now)
        let firstWeek = cal.date(byAdding: .weekOfYear, value: -(weeks - 1), to: thisWeek) ?? thisWeek
        let today = cal.startOfDay(for: .now)

        HStack(alignment: .top, spacing: 5) {
            VStack(spacing: 5) {
                ForEach(0..<7, id: \.self) { row in
                    Text(row % 2 == 0 ? WeekPlan.dayLetters[row] : " ")
                        .font(.system(size: 9))
                        .foregroundStyle(.secondary)
                        .frame(width: 10, height: 18)
                }
            }
            ForEach(0..<weeks, id: \.self) { column in
                VStack(spacing: 5) {
                    ForEach(0..<7, id: \.self) { row in
                        let day = cal.date(byAdding: .day, value: column * 7 + row, to: firstWeek) ?? firstWeek
                        let count = counts[day] ?? 0
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(day > today ? Color.clear : (count > 0 ? Theme.accent.opacity(count > 1 ? 1 : 0.75) : Theme.card))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(day == today ? Color.white.opacity(0.8) : Color.clear, lineWidth: 1)
                            )
                            .frame(height: 18)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

struct HistoryRow: View {
    let session: WorkoutSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.type.icon)
                .foregroundStyle(Theme.accent)
                .frame(width: 40, height: 40)
                .background(Theme.cardStrong, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(session.type.title).font(.body.weight(.medium))
                Text(session.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + " · \(session.durationMinutes) min")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            if !session.sets.isEmpty {
                Text("\(session.sets.count) sets").font(.caption).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct SessionDetailView: View {
    let session: WorkoutSession
    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        let sorted = session.sets.sorted { $0.order < $1.order }
        var ids: [String] = []
        for entry in sorted where !ids.contains(entry.exerciseID) { ids.append(entry.exerciseID) }

        return List {
            Section {
                LabeledContent("Date", value: session.date.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Duration", value: "\(session.durationMinutes) min")
                if !session.note.isEmpty { LabeledContent("Note", value: session.note) }
            }
            ForEach(ids, id: \.self) { id in
                Section(library.exercise(id)?.name ?? id) {
                    ForEach(Array(sorted.filter { $0.exerciseID == id }.enumerated()), id: \.offset) { index, entry in
                        HStack {
                            Text("Set \(index + 1)").foregroundStyle(.secondary)
                            Spacer()
                            Text(detailText(entry)).monospacedDigit()
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.black)
        .navigationTitle(session.type.shortTitle)
        .toolbar {
            Button(role: .destructive) { confirmDelete = true } label: { Image(systemName: "trash") }
        }
        .confirmationDialog("Delete this session?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                context.delete(session)
                try? context.save()
                dismiss()
            }
        }
    }

    private func detailText(_ entry: SetEntry) -> String {
        if entry.seconds > 0 && entry.reps == 0 { return "\(entry.seconds) s" }
        if entry.weight > 0 { return "\(entry.reps) reps × \(entry.weight.kgText) kg" }
        return "\(entry.reps) reps"
    }
}
