import SwiftUI

struct CoachView: View {
    @Environment(ExerciseLibrary.self) private var library

    @State private var region: BodyRegion?
    @State private var pain = 3.0
    @State private var flags: Set<RedFlag> = []
    @State private var text = ""
    @State private var advice: CoachAdvice?
    @State private var aiText: String?
    @State private var aiError: String?
    @State private var aiLoading = false
    @State private var detail: Exercise?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Label("Not a doctor. For serious or unclear pain, see a doctor or physio.",
                          systemImage: "stethoscope")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    SectionLabel(text: "Where does it hurt?")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], alignment: .leading, spacing: 8) {
                        ForEach(BodyRegion.allCases) { r in
                            Button { region = r; reset() } label: {
                                Chip(text: r.title, selected: region == r).frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    SectionLabel(text: "Pain right now: \(Int(pain)) / 10")
                    Slider(value: $pain, in: 0...10, step: 1)
                        .onChange(of: pain) { reset() }

                    SectionLabel(text: "Any of these? (tap all that fit)")
                    VStack(spacing: 8) {
                        ForEach(RedFlag.allCases) { flag in
                            Button {
                                if flags.contains(flag) { flags.remove(flag) } else { flags.insert(flag) }
                                reset()
                            } label: {
                                HStack {
                                    Image(systemName: flags.contains(flag) ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(flags.contains(flag) ? Theme.danger : .secondary)
                                    Text(flag.text).foregroundStyle(.white)
                                    Spacer()
                                }
                                .font(.subheadline)
                                .padding(12)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    SectionLabel(text: "Describe it (optional)")
                    TextField("e.g. Pain on the outside of my elbow after backhands", text: $text, axis: .vertical)
                        .lineLimit(3...6)
                        .padding(12)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    Button("Get advice") { getAdvice() }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(region == nil)
                        .opacity(region == nil ? 0.4 : 1)

                    if let advice {
                        AdviceSection(advice: advice, onTap: { detail = $0 })
                        aiSection
                    }
                }
                .padding()
            }
            .background(Color.black)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Injury coach")
            .sheet(item: $detail) { exercise in
                NavigationStack { ExerciseDetailView(exercise: exercise, showsDone: true) }
            }
        }
    }

    @ViewBuilder
    private var aiSection: some View {
        if let aiText {
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    SectionLabel(text: "AI coach")
                    Text(markdown(aiText))
                    Text("AI can be wrong. This is not a diagnosis.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } else if aiLoading {
            HStack(spacing: 10) {
                ProgressView()
                Text("Asking the AI coach…").foregroundStyle(.secondary)
            }
        } else if ClaudeClient.hasKey {
            Button("Ask AI coach for more detail") { askAI() }
                .buttonStyle(SecondaryButtonStyle())
        } else {
            Text("Want AI advice too? Add a Claude API key in Settings (gear icon on Today).")
                .font(.footnote).foregroundStyle(.secondary)
        }
        if let aiError {
            Text(aiError).font(.footnote).foregroundStyle(Theme.danger)
        }
    }

    private func reset() {
        advice = nil
        aiText = nil
        aiError = nil
    }

    private func getAdvice() {
        guard let region else { return }
        advice = CoachEngine.advice(region: region, pain: Int(pain), flags: flags, library: library)
    }

    private func askAI() {
        guard let region else { return }
        let message = CoachEngine.userMessage(region: region, pain: Int(pain), flags: flags,
                                              description: text, library: library)
        aiLoading = true
        aiError = nil
        Task {
            do {
                let answer = try await ClaudeClient.ask(system: CoachEngine.systemPrompt, user: message)
                aiText = answer
            } catch {
                aiError = error.localizedDescription
            }
            aiLoading = false
        }
    }

    private func markdown(_ string: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: string, options: options)) ?? AttributedString(string)
    }
}

struct AdviceSection: View {
    let advice: CoachAdvice
    let onTap: (Exercise) -> Void

    private var color: Color {
        switch advice.level {
        case .urgent: return Theme.danger
        case .caution: return Theme.warning
        case .mild: return Theme.accent
        }
    }

    private var icon: String {
        switch advice.level {
        case .urgent: return "exclamationmark.triangle.fill"
        case .caution: return "hand.raised.fill"
        case .mild: return "checkmark.shield.fill"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Label(advice.headline, systemImage: icon)
                    .font(.headline)
                    .foregroundStyle(color)
                ForEach(advice.reasons, id: \.self) { reason in
                    Text("• " + reason).font(.subheadline)
                }
                ForEach(advice.tips, id: \.self) { tip in
                    Text("→ " + tip).font(.subheadline)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(color.opacity(0.6), lineWidth: 1))

            if !advice.avoid.isEmpty {
                exerciseList(title: "Avoid for now", items: advice.avoid, mark: "xmark.circle.fill", markColor: Theme.danger)
            }

            let safeStrength = advice.safe.filter { $0.category != .mobility }
            let safeMobility = advice.safe.filter { $0.category == .mobility }
            exerciseList(title: advice.level == .urgent ? "Other areas (only if your doctor agrees)" : "Safe to train",
                         items: safeStrength, mark: "checkmark.circle.fill", markColor: Theme.accent)
            if !safeMobility.isEmpty {
                exerciseList(title: "Gentle mobility", items: safeMobility, mark: "checkmark.circle.fill", markColor: Theme.accent)
            }
        }
    }

    private func exerciseList(title: String, items: [Exercise], mark: String, markColor: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionLabel(text: title)
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(items) { exercise in
                        Button { onTap(exercise) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: mark).foregroundStyle(markColor)
                                Text(exercise.name).foregroundStyle(.white)
                                Spacer()
                                Text(exercise.category.title).font(.caption).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
