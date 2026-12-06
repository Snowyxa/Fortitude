import Foundation

// MARK: - Warning signs (always checked by the app itself, not by AI)

enum RedFlag: String, CaseIterable, Identifiable {
    case swelling, numbness, cantUse, pop, nightPain, fall, worse, unstable

    var id: String { rawValue }

    var text: String {
        switch self {
        case .swelling: return "Big swelling or bruising"
        case .numbness: return "Numbness, tingling or weakness"
        case .cantUse: return "Can't put weight on it / can't lift the arm"
        case .pop: return "Heard or felt a pop"
        case .nightPain: return "Pain at night or when resting"
        case .fall: return "Started after a fall or a hit"
        case .worse: return "Getting worse, or not better after 2 weeks"
        case .unstable: return "Joint locks, gives way or looks wrong"
        }
    }
}

struct CoachAdvice {
    enum Level { case urgent, caution, mild }

    let level: Level
    let headline: String
    let reasons: [String]
    let tips: [String]
    let avoid: [Exercise]
    let safe: [Exercise]
}

enum CoachEngine {
    static func advice(region: BodyRegion, pain: Int, flags: Set<RedFlag>, library: ExerciseLibrary) -> CoachAdvice {
        let blocked = Set([region] + region.neighbours)
        let avoid = library.exercises.filter { $0.stresses.contains(region) }
        let safe = library.exercises.filter { exercise in
            exercise.stresses.allSatisfy { !blocked.contains($0) }
        }

        var reasons = RedFlag.allCases.filter { flags.contains($0) }.map(\.text)
        if pain >= 7 { reasons.insert("Pain is \(pain)/10. That is high.", at: 0) }

        if !reasons.isEmpty {
            return CoachAdvice(
                level: .urgent,
                headline: "See a doctor or physio first",
                reasons: reasons,
                tips: ["Don't train the \(region.title.lowercased()) until it is checked.",
                       "Rest it. A cold pack for 15 minutes can ease the pain.",
                       "Very bad pain, or you can't move it? Go to a doctor today."],
                avoid: avoid,
                safe: safe)
        }

        if pain >= 4 {
            return CoachAdvice(
                level: .caution,
                headline: "Train around it, not through it",
                reasons: [],
                tips: region.tips + ["Pain during training must stay at 3/10 or lower.",
                                     "Not better in 1–2 weeks? See a physio."],
                avoid: avoid,
                safe: safe)
        }

        return CoachAdvice(
            level: .mild,
            headline: "Light pain: train smart",
            reasons: [],
            tips: region.tips + ["Stop any exercise that makes it worse.",
                                 "Still there after 2 weeks? See a physio."],
            avoid: avoid,
            safe: safe)
    }

    // MARK: AI prompt

    static let systemPrompt = """
    You are a careful sports-injury coach inside a personal training app.
    The user plays tennis 2-3 times a week (2+ hours) and trains 3-4 times a week in a gym. \
    They are moving from bodybuilding towards calisthenics. Their goal is strength, mobility and athleticism.
    You are NOT a doctor. Never diagnose.
    Rules:
    1. If anything sounds serious or unclear, or pain is 7/10 or higher, the first line must tell them to see a doctor or physio before training that area.
    2. Only suggest exercises from the exercise list you are given. Use the exact names.
    3. Be conservative. Pain during an exercise must stay at 3/10 or lower.
    4. The user is dyslexic. Use short sentences and short bullet lists. No long paragraphs.
    Use exactly this format:
    **See a professional?** one short line
    **Safe now**
    - bullets
    **Avoid**
    - bullets
    **Stop if**
    - bullets
    Keep it under 180 words.
    """

    static func userMessage(region: BodyRegion, pain: Int, flags: Set<RedFlag>, description: String, library: ExerciseLibrary) -> String {
        let flagText = flags.isEmpty ? "none" : RedFlag.allCases.filter { flags.contains($0) }.map(\.text).joined(separator: "; ")
        let names = library.exercises.map(\.name).joined(separator: ", ")
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines)
        return """
        Body part: \(region.title)
        Pain: \(pain)/10
        Warning signs: \(flagText)
        Description: \(text.isEmpty ? "not given" : text)

        Exercise list: \(names)
        """
    }
}

// MARK: - Claude API

enum ClaudeClient {
    static let keychainKey = "anthropicAPIKey"
    static let modelKey = "claudeModel"
    static let defaultModel = "claude-sonnet-5-5"

    struct APIError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static var hasKey: Bool { !(Keychain.load(key: keychainKey) ?? "").isEmpty }

    static func ask(system: String, user: String) async throws -> String {
        guard let key = Keychain.load(key: keychainKey), !key.isEmpty else {
            throw APIError(message: "No API key yet. Add one in Settings (gear icon on Today).")
        }
        guard let url = URL(string: "https://api.anthropic.com/v1/messages") else {
            throw APIError(message: "Bad URL.")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")

        let savedModel = UserDefaults.standard.string(forKey: modelKey) ?? ""
        let model = savedModel.isEmpty ? defaultModel : savedModel
        let body: [String: Any] = [
            "model": model,
            "max_tokens": 900,
            "system": system,
            "messages": [["role": "user", "content": user]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]

        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            let message = (json?["error"] as? [String: Any])?["message"] as? String
            throw APIError(message: message ?? "Error \(http.statusCode). Check your key and internet.")
        }

        let content = json?["content"] as? [[String: Any]] ?? []
        let text = content.compactMap { $0["text"] as? String }.joined(separator: "\n")
        guard !text.isEmpty else { throw APIError(message: "The answer was empty. Try again.") }
        return text
    }
}
