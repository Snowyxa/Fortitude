import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ExerciseLibrary.self) private var library
    @AppStorage(WeekPlan.storageKey) private var planRaw = WeekPlan.defaultRaw
    @AppStorage(ClaudeClient.modelKey) private var model = ""
    @AppStorage(AccentStyle.storageKey) private var accent = AccentStyle.ink.rawValue
    @State private var apiKey = ""
    @State private var hasKey = ClaudeClient.hasKey
    @State private var showPlanner = false
    @State private var iconName: String?
    @State private var iconError: String?

    private var plan: WeekPlan { WeekPlan(raw: planRaw) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { showPlanner = true } label: {
                        Label("Plan my week", systemImage: "calendar.badge.plus")
                            .font(.headline)
                    }
                    ForEach(0..<7, id: \.self) { i in
                        LabeledContent(WeekPlan.dayNames[i], value: plan.days[i].summary)
                    }
                } header: {
                    Text("Weekly plan")
                } footer: {
                    let warnings = plan.warnings
                    if !warnings.isEmpty {
                        Text(warnings.map { "⚠️ " + $0 }.joined(separator: "\n"))
                    }
                }

                Section {
                    ForEach(library.progressionNames, id: \.self) { name in
                        Picker(name, selection: levelBinding(name)) {
                            ForEach(library.steps(name)) { step in
                                Text("\(step.level ?? 0). \(step.name)").tag(step.level ?? 0)
                            }
                        }
                    }
                } header: {
                    Text("Calisthenics levels")
                } footer: {
                    Text("Your workouts use the step you pick here.")
                }

                Section("Look") {
                    Picker("Colour", selection: $accent) {
                        ForEach(AccentStyle.allCases) { Text($0.title).tag($0.rawValue) }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("App icon")
                        HStack(spacing: 14) {
                            ForEach(AppIconChoice.allCases) { choice in
                                Button { setIcon(choice) } label: {
                                    VStack(spacing: 6) {
                                        iconPreview(choice)
                                        Text(choice.title).font(.caption2).foregroundStyle(.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        if let iconError {
                            Text(iconError).font(.caption).foregroundStyle(Theme.danger)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    if hasKey {
                        Label("API key saved", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Theme.accent)
                        Button("Remove key", role: .destructive) {
                            Keychain.delete(key: ClaudeClient.keychainKey)
                            hasKey = false
                        }
                    } else {
                        SecureField("Paste your Claude API key", text: $apiKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button("Save key") {
                            Keychain.save(apiKey.trimmingCharacters(in: .whitespacesAndNewlines), key: ClaudeClient.keychainKey)
                            apiKey = ""
                            hasKey = ClaudeClient.hasKey
                        }
                        .disabled(apiKey.isEmpty)
                    }
                    TextField("Model (default \(ClaudeClient.defaultModel))", text: $model)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("AI (plan + injury coach)")
                } footer: {
                    Text("Optional. Get a key at console.anthropic.com. It stays in your iPhone Keychain. Each question costs about a cent.")
                }

                Section("About") {
                    Text("Exercise images: free-exercise-db by yuhonas (public domain, Unlicense).")
                    Text("Logo kanji font: Ma Shan Zheng (SIL Open Font License). 忍 = endure, persevere.")
                    Text("Fortitude is a training helper, not medical advice.")
                }
                .font(.footnote)
                .foregroundStyle(.secondary)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $showPlanner) { PlanBuilderView() }
            .onAppear { iconName = UIApplication.shared.alternateIconName }
        }
    }

    private func iconPreview(_ choice: AppIconChoice) -> some View {
        let selected = iconName == choice.iconName
        return Group {
            if let image = BundleImages.load(choice.preview) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Theme.cardStrong
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(selected ? Theme.accent : Color.white.opacity(0.15), lineWidth: selected ? 2.5 : 1)
        )
    }

    private func setIcon(_ choice: AppIconChoice) {
        guard UIApplication.shared.supportsAlternateIcons else {
            iconError = "This device can't change icons."
            return
        }
        UIApplication.shared.setAlternateIconName(choice.iconName) { error in
            DispatchQueue.main.async {
                if let error {
                    iconError = error.localizedDescription
                } else {
                    iconError = nil
                    iconName = choice.iconName
                }
            }
        }
    }

    private func levelBinding(_ name: String) -> Binding<Int> {
        Binding(
            get: { library.currentLevel(name) },
            set: { library.setLevel($0, for: name) })
    }
}
