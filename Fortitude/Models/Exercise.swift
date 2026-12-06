import Foundation
import Observation

// MARK: - Categories and body regions

enum ExerciseCategory: String, Codable, CaseIterable, Identifiable {
    case pull, push, legs, core, shoulderCare, athletic, forearm, mobility

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pull: return "Pull"
        case .push: return "Push"
        case .legs: return "Legs"
        case .core: return "Core"
        case .shoulderCare: return "Shoulder care"
        case .athletic: return "Athletic"
        case .forearm: return "Forearm"
        case .mobility: return "Mobility"
        }
    }

    var icon: String {
        switch self {
        case .pull: return "arrow.down.to.line"
        case .push: return "arrow.up.to.line"
        case .legs: return "figure.walk"
        case .core: return "circle.grid.cross"
        case .shoulderCare: return "shield.lefthalf.filled"
        case .athletic: return "bolt"
        case .forearm: return "hand.raised"
        case .mobility: return "figure.flexibility"
        }
    }
}

enum BodyRegion: String, Codable, CaseIterable, Identifiable {
    case shoulder, elbow, wrist, lowerBack, hip, knee, ankle

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shoulder: return "Shoulder"
        case .elbow: return "Elbow"
        case .wrist: return "Wrist"
        case .lowerBack: return "Lower back"
        case .hip: return "Hip / groin"
        case .knee: return "Knee"
        case .ankle: return "Ankle / calf"
        }
    }

    /// Areas next to this one that often get irritated too.
    var neighbours: [BodyRegion] {
        switch self {
        case .shoulder: return []
        case .elbow: return [.wrist]
        case .wrist: return [.elbow]
        case .lowerBack: return [.hip]
        case .hip: return [.lowerBack]
        case .knee: return [.ankle]
        case .ankle: return [.knee]
        }
    }

    var tips: [String] {
        switch self {
        case .shoulder:
            return ["Keep the arm moving in a pain-free range.",
                    "Skip serves and overheads until they are pain-free."]
        case .elbow:
            return ["Hold the racket with a lighter grip.",
                    "Slow reverse wrist curls can help, but only if pain stays at 3/10 or lower."]
        case .wrist:
            return ["Do push-ups on fists or handles, not flat hands.",
                    "Avoid heavy grip work for now."]
        case .lowerBack:
            return ["Walking and gentle movement help more than bed rest.",
                    "Avoid heavy hinges and loaded rotation for now."]
        case .hip:
            return ["Avoid deep stretches that pinch.",
                    "Keep side steps and lunges short and easy."]
        case .knee:
            return ["Avoid deep squats and jumps for now.",
                    "Easy cycling is often fine."]
        case .ankle:
            return ["No jumping or court sprints yet.",
                    "Pain-free one-leg balance helps recovery."]
        }
    }
}

// MARK: - Exercise

struct Exercise: Codable, Identifiable, Hashable {
    let id: String
    let name: String
    let category: ExerciseCategory
    let cues: [String]
    let why: String
    let sets: Int
    let reps: String
    let timed: Bool
    let stresses: [BodyRegion]
    let equipment: String
    let images: [String]
    let progression: String?
    let level: Int?

    /// First number in the target, e.g. "8-12" -> 8, "30 s" -> 30.
    var targetNumber: Int {
        let digits = reps.prefix { !$0.isNumber }.count
        let number = reps.dropFirst(digits).prefix { $0.isNumber }
        return Int(number) ?? 10
    }

    var targetText: String { "\(sets) × \(reps)" }
}

private struct ExerciseFile: Codable {
    let exercises: [Exercise]
}

// MARK: - Library (loaded from exercises.json)

@Observable
final class ExerciseLibrary {
    let exercises: [Exercise]
    private let byID: [String: Exercise]
    private(set) var levels: [String: Int]

    private static let levelsKey = "progressionLevels"
    private static let defaultLevels = ["Pull-up": 3, "Push-up": 2, "Dip": 2, "Overhead press": 1]

    init() {
        var list: [Exercise] = []
        if let url = Bundle.main.url(forResource: "exercises", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let file = try? JSONDecoder().decode(ExerciseFile.self, from: data) {
            list = file.exercises
        }
        exercises = list
        byID = Dictionary(list.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let saved = UserDefaults.standard.dictionary(forKey: Self.levelsKey) as? [String: Int] ?? [:]
        levels = Self.defaultLevels.merging(saved) { _, new in new }
    }

    func exercise(_ id: String) -> Exercise? { byID[id] }

    func exercises(in category: ExerciseCategory) -> [Exercise] {
        exercises.filter { $0.category == category }
    }

    var progressionNames: [String] {
        Array(Set(exercises.compactMap(\.progression))).sorted()
    }

    func steps(_ progression: String) -> [Exercise] {
        exercises
            .filter { $0.progression == progression }
            .sorted { ($0.level ?? 0) < ($1.level ?? 0) }
    }

    func currentLevel(_ progression: String) -> Int { levels[progression] ?? 1 }

    func setLevel(_ level: Int, for progression: String) {
        levels[progression] = level
        UserDefaults.standard.set(levels, forKey: Self.levelsKey)
    }

    func current(_ progression: String) -> Exercise? {
        let all = steps(progression)
        return all.first { $0.level == currentLevel(progression) } ?? all.first
    }

    /// Turns template references into exercises. "prog:Pull-up" = your current step.
    func resolve(_ refs: [String]) -> [Exercise] {
        refs.compactMap { ref in
            if ref.hasPrefix("prog:") {
                return current(String(ref.dropFirst(5)))
            }
            return byID[ref]
        }
    }
}
