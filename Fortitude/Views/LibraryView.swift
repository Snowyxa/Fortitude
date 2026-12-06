import SwiftUI
import SwiftData
import PhotosUI
import UIKit

struct LibraryView: View {
    @Environment(ExerciseLibrary.self) private var library
    @State private var search = ""
    @State private var category: ExerciseCategory?
    @State private var mode = 0   // 0 = exercises, 1 = progressions

    var body: some View {
        NavigationStack {
            List {
                if mode == 0 {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button { category = nil } label: { Chip(text: "All", selected: category == nil) }
                                ForEach(ExerciseCategory.allCases) { cat in
                                    Button { category = cat } label: { Chip(text: cat.title, selected: category == cat) }
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.vertical, 4)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))

                    ForEach(visibleCategories) { cat in
                        let items = filtered(cat)
                        if !items.isEmpty {
                            Section(cat.title) {
                                ForEach(items) { exercise in
                                    NavigationLink(value: exercise) { ExerciseRow(exercise: exercise) }
                                }
                            }
                        }
                    }
                } else {
                    ForEach(library.progressionNames, id: \.self) { name in
                        Section(name) {
                            ForEach(library.steps(name)) { exercise in
                                NavigationLink(value: exercise) {
                                    HStack(spacing: 12) {
                                        Text("\(exercise.level ?? 0)")
                                            .font(.headline.monospacedDigit())
                                            .frame(width: 28, height: 28)
                                            .foregroundStyle(isCurrent(exercise) ? Color.black : Color.white)
                                            .background(isCurrent(exercise) ? Theme.accent : Theme.cardStrong, in: Circle())
                                        ExerciseRow(exercise: exercise)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.black)
            .searchable(text: $search, prompt: "Search exercises")
            .navigationTitle("Library")
            .navigationDestination(for: Exercise.self) { ExerciseDetailView(exercise: $0) }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $mode) {
                        Text("Exercises").tag(0)
                        Text("Progressions").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 240)
                }
            }
        }
    }

    private var visibleCategories: [ExerciseCategory] {
        category.map { [$0] } ?? ExerciseCategory.allCases
    }

    private func filtered(_ cat: ExerciseCategory) -> [Exercise] {
        let items = library.exercises(in: cat)
        guard !search.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    private func isCurrent(_ exercise: Exercise) -> Bool {
        guard let p = exercise.progression else { return false }
        return library.currentLevel(p) == exercise.level
    }
}

// MARK: - Exercise detail

struct ExerciseDetailView: View {
    let exercise: Exercise
    var showsDone = false

    @Environment(ExerciseLibrary.self) private var library
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var photos: [ExercisePhoto]
    @Query private var history: [SetEntry]
    @State private var pickerItem: PhotosPickerItem?

    init(exercise: Exercise, showsDone: Bool = false) {
        self.exercise = exercise
        self.showsDone = showsDone
        let id = exercise.id
        _photos = Query(filter: #Predicate<ExercisePhoto> { $0.exerciseID == id }, sort: \ExercisePhoto.date)
        _history = Query(filter: #Predicate<SetEntry> { $0.exerciseID == id })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                gallery

                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label(exercise.images.isEmpty && photos.isEmpty ? "Add your own form photos" : "Add your own photo",
                          systemImage: "camera")
                        .font(.subheadline.weight(.medium))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(exercise.name).font(.largeTitle.bold())
                    HStack(spacing: 8) {
                        Chip(text: exercise.category.title)
                        Chip(text: exercise.targetText, selected: true)
                    }
                    Label(exercise.equipment, systemImage: "dumbbell")
                        .font(.subheadline).foregroundStyle(.secondary)
                }

                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        SectionLabel(text: "Why")
                        Text(exercise.why)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        SectionLabel(text: "Form cues")
                        ForEach(Array(exercise.cues.enumerated()), id: \.offset) { index, cue in
                            HStack(alignment: .top, spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.black)
                                    .frame(width: 22, height: 22)
                                    .background(Theme.accent, in: Circle())
                                Text(cue)
                            }
                        }
                    }
                }

                if let progression = exercise.progression {
                    progressionCard(progression)
                }

                if !history.isEmpty {
                    historyCard
                }

                if !exercise.images.isEmpty {
                    Text("Images: free-exercise-db (public domain).")
                        .font(.caption2).foregroundStyle(.tertiary)
                }
            }
            .padding()
        }
        .background(Color.black)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showsDone {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let small = BundleImages.compressed(data) {
                    context.insert(ExercisePhoto(exerciseID: exercise.id, data: small))
                    try? context.save()
                }
                pickerItem = nil
            }
        }
    }

    @ViewBuilder
    private var gallery: some View {
        if exercise.images.isEmpty && photos.isEmpty {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.card)
                .frame(height: 200)
                .overlay(
                    VStack(spacing: 8) {
                        Image(systemName: "photo.badge.plus").font(.largeTitle)
                        Text("No free image for this one.\nAdd 2–3 photos of your own form.")
                            .font(.subheadline)
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(.secondary)
                )
        } else {
            TabView {
                ForEach(exercise.images, id: \.self) { name in
                    if let image = BundleImages.load(name) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.white)
                    }
                }
                ForEach(photos) { photo in
                    if let image = UIImage(data: photo.data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color.black)
                            .contextMenu {
                                Button(role: .destructive) {
                                    context.delete(photo)
                                    try? context.save()
                                } label: { Label("Delete photo", systemImage: "trash") }
                            }
                    }
                }
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .frame(height: 280)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func progressionCard(_ name: String) -> some View {
        let steps = library.steps(name)
        let current = library.currentLevel(name)
        return Card {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel(text: "\(name) progression · easy → hard")
                ForEach(steps) { step in
                    HStack(spacing: 10) {
                        Text("\(step.level ?? 0)")
                            .font(.subheadline.weight(.bold).monospacedDigit())
                            .foregroundStyle(step.level == current ? Color.black : Color.white)
                            .frame(width: 26, height: 26)
                            .background(step.level == current ? Theme.accent : Theme.cardStrong, in: Circle())
                        Text(step.name)
                            .fontWeight(step.id == exercise.id ? .bold : .regular)
                        Spacer()
                        if step.level == current {
                            Text("My level").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                        }
                    }
                }
                if exercise.level != current, let level = exercise.level {
                    Button("Make this my level") { library.setLevel(level, for: name) }
                        .buttonStyle(SecondaryButtonStyle())
                        .padding(.top, 4)
                }
                Text("Move up when you can do all sets at the top of the rep range with good form.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var historyCard: some View {
        let grouped = Dictionary(grouping: history.filter { $0.session != nil }) { $0.session?.date ?? .distantPast }
        let dates = grouped.keys.sorted(by: >).prefix(5)
        return Card {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(text: "Your last sessions")
                ForEach(Array(dates), id: \.self) { date in
                    HStack {
                        Text(date, format: .dateTime.day().month(.abbreviated))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text((grouped[date] ?? []).sorted { $0.order < $1.order }.map(\.shortText).joined(separator: ", "))
                            .font(.subheadline.monospacedDigit())
                    }
                }
            }
        }
    }
}
