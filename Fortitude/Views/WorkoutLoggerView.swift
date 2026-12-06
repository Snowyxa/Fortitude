import SwiftUI
import SwiftData
import UIKit

struct DraftSet: Identifiable {
    let id = UUID()
    var reps: Int
    var weight: Double
    var seconds: Int
    var done = false
}

/// Log a workout. Sets are pre-filled from last time, so most sets are one tap (✓).
struct WorkoutLoggerView: View {
    let blocks: [SessionBlock]
    let saveAs: SessionType

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(ExerciseLibrary.self) private var library

    @State private var drafts: [String: [DraftSet]] = [:]
    @State private var lastText: [String: String] = [:]
    @State private var start = Date.now
    @State private var loaded = false
    @State private var detail: Exercise?
    @State private var confirmCancel = false

    private var doneCount: Int { drafts.values.flatMap { $0 }.filter(\.done).count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ForEach(blocks) { block in
                        VStack(alignment: .leading, spacing: 8) {
                            SectionLabel(text: block.title)
                            ForEach(library.resolve(block.items)) { exercise in
                                ExerciseLogCard(
                                    exercise: exercise,
                                    sets: binding(for: exercise),
                                    last: lastText[exercise.id],
                                    onInfo: { detail = exercise })
                            }
                        }
                    }
                    Button("Finish workout") { finish() }
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 8)
                }
                .padding()
            }
            .background(Color.black)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(saveAs.shortTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        if doneCount == 0 { dismiss() } else { confirmCancel = true }
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(start, style: .timer)
                        .font(.headline.monospacedDigit())
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Finish") { finish() }.bold()
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                    }
                }
            }
            .confirmationDialog("Discard this workout?", isPresented: $confirmCancel, titleVisibility: .visible) {
                Button("Discard", role: .destructive) { dismiss() }
            }
            .sheet(item: $detail) { exercise in
                NavigationStack { ExerciseDetailView(exercise: exercise, showsDone: true) }
            }
            .onAppear {
                if !loaded { prefill(); loaded = true }
            }
        }
    }

    private func binding(for exercise: Exercise) -> Binding<[DraftSet]> {
        Binding(
            get: { drafts[exercise.id] ?? [] },
            set: { drafts[exercise.id] = $0 })
    }

    /// Fill every exercise with last time's numbers (or the target).
    private func prefill() {
        for block in blocks {
            for exercise in library.resolve(block.items) {
                let last = lastSets(for: exercise.id)
                if last.isEmpty {
                    let target = exercise.targetNumber
                    drafts[exercise.id] = (0..<exercise.sets).map { _ in
                        DraftSet(reps: exercise.timed ? 0 : target, weight: 0, seconds: exercise.timed ? target : 0)
                    }
                } else {
                    drafts[exercise.id] = last.map { DraftSet(reps: $0.reps, weight: $0.weight, seconds: $0.seconds) }
                    lastText[exercise.id] = "Last: " + last.map(\.shortText).joined(separator: ", ")
                }
            }
        }
    }

    private func lastSets(for id: String) -> [SetEntry] {
        let descriptor = FetchDescriptor<SetEntry>(predicate: #Predicate<SetEntry> { $0.exerciseID == id })
        let all = (try? context.fetch(descriptor)) ?? []
        guard let latest = all.compactMap({ $0.session?.date }).max() else { return [] }
        return all.filter { $0.session?.date == latest }.sorted { $0.order < $1.order }
    }

    private func finish() {
        let minutes = max(1, Int(Date.now.timeIntervalSince(start) / 60))
        let session = WorkoutSession(type: saveAs, durationMinutes: minutes)
        context.insert(session)

        var order = 0
        var seen = Set<String>()
        for block in blocks {
            for exercise in library.resolve(block.items) where !seen.contains(exercise.id) {
                seen.insert(exercise.id)
                for draft in drafts[exercise.id] ?? [] where draft.done {
                    let entry = SetEntry(exerciseID: exercise.id, order: order,
                                         reps: draft.reps, weight: draft.weight, seconds: draft.seconds)
                    context.insert(entry)
                    entry.session = session
                    order += 1
                }
            }
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - One exercise in the logger

struct ExerciseLogCard: View {
    let exercise: Exercise
    @Binding var sets: [DraftSet]
    let last: String?
    let onInfo: () -> Void

    private var showWeight: Bool { exercise.category != .mobility }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ExerciseThumb(exercise: exercise, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(exercise.name).font(.headline)
                        Text("Target " + exercise.targetText)
                            .font(.subheadline).foregroundStyle(.secondary)
                        if let last {
                            Text(last).font(.caption).foregroundStyle(Theme.accent)
                        }
                    }
                    Spacer()
                    Button(action: onInfo) {
                        Image(systemName: "info.circle").font(.title3)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }

                ForEach($sets) { $set in
                    let number = (sets.firstIndex { $0.id == set.id } ?? 0) + 1
                    HStack(spacing: 10) {
                        Text("\(number)")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 18)
                        if exercise.timed {
                            NumberStepper(value: $set.seconds, step: 5, unit: "s")
                        } else {
                            NumberStepper(value: $set.reps)
                        }
                        Spacer(minLength: 4)
                        if showWeight {
                            HStack(spacing: 2) {
                                TextField("0", value: $set.weight, format: .number)
                                    .keyboardType(.decimalPad)
                                    .multilineTextAlignment(.trailing)
                                    .frame(width: 44)
                                Text("kg").font(.caption).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Theme.cardStrong, in: RoundedRectangle(cornerRadius: 8))
                        }
                        Button { set.done.toggle() } label: {
                            Image(systemName: "checkmark")
                                .font(.headline)
                                .foregroundStyle(set.done ? Color.black : Color.white.opacity(0.5))
                                .frame(width: 40, height: 40)
                                .background(set.done ? Theme.accent : Theme.cardStrong,
                                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                HStack {
                    Button {
                        let copy = sets.last ?? DraftSet(reps: exercise.timed ? 0 : exercise.targetNumber,
                                                         weight: 0,
                                                         seconds: exercise.timed ? exercise.targetNumber : 0)
                        sets.append(DraftSet(reps: copy.reps, weight: copy.weight, seconds: copy.seconds))
                    } label: {
                        Label("Add set", systemImage: "plus")
                    }
                    Spacer()
                    if !sets.isEmpty {
                        Button(role: .destructive) { sets.removeLast() } label: {
                            Label("Remove", systemImage: "minus")
                        }
                        .foregroundStyle(.secondary)
                    }
                }
                .font(.subheadline.weight(.medium))
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
            }
        }
    }
}
