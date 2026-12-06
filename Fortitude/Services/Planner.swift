import Foundation

enum Busyness: String, CaseIterable, Identifiable, Codable {
    case normal, busy, exams

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "Normal"
        case .busy: return "Busy"
        case .exams: return "Exams"
        }
    }

    var explanation: String {
        switch self {
        case .normal: return "Full plan."
        case .busy: return "Max 3 gym days, max 60 min."
        case .exams: return "2 short full-body sessions + mobility. Keep the habit, save your energy."
        }
    }
}

/// What you tell the plan builder. Saved, so it remembers your answers.
struct PlanInputs: Codable, Equatable {
    var tennisDays: [Int]          // 0 = Monday
    var gymDays: [Int]             // days you CAN go
    var gymCount: Int              // how many you want (2–4)
    var minutes: [Int]             // gym time per day, 7 values
    var busyness: Busyness

    static let storageKey = "planInputs.v1"

    /// Tennis on Fri/Sat/Sun. Gym Mon + Wed + one more.
    static let standard = PlanInputs(
        tennisDays: [4, 5, 6],
        gymDays: [0, 2, 3, 5],
        gymCount: 3,
        minutes: [60, 60, 60, 60, 60, 45, 45],
        busyness: .normal)

    static func load(_ raw: String) -> PlanInputs {
        guard let data = raw.data(using: .utf8),
              let inputs = try? JSONDecoder().decode(PlanInputs.self, from: data),
              inputs.minutes.count == 7 else { return .standard }
        return inputs
    }

    var raw: String {
        guard let data = try? JSONEncoder().encode(self) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}

struct PlanSuggestion: Equatable {
    let plan: WeekPlan
    let notes: [String]
}

/// Rule-based planner. Tries every option and keeps the one with the fewest problems.
enum PlanGenerator {
    static func make(_ input: PlanInputs) -> PlanSuggestion {
        var notes: [String] = []
        let tennis = Set(input.tennisDays)
        let available = Array(Set(input.gymDays)).sorted()

        var count = min(max(input.gymCount, 1), 4)
        var maxMinutes = 120
        switch input.busyness {
        case .normal: break
        case .busy:
            if count > 3 { count = 3; notes.append("Busy week: 3 gym days instead of 4.") }
            maxMinutes = 60
        case .exams:
            if count > 2 { notes.append("Exam period: 2 short full-body sessions. Enough to keep your strength.") }
            count = min(count, 2)
            maxMinutes = 45
        }
        if available.count < count {
            notes.append("You picked \(available.count) possible gym day\(available.count == 1 ? "" : "s"), so the plan has \(available.count).")
            count = available.count
        }

        let types = sessionTypes(for: count)
        var best: (score: Int, days: [Int], types: [SessionType])?
        for days in combinations(available, count) {
            for order in permutations(types) {
                let s = score(days: days, types: order, tennis: tennis)
                if best == nil || s < best!.score { best = (s, days, order) }
            }
        }

        var week: [DayPlan] = (0..<7).map { _ in DayPlan(sessions: [], minutes: 60) }
        for d in tennis where (0..<7).contains(d) {
            week[d].sessions.append(.tennis)
        }
        if let best {
            for (d, type) in zip(best.days, best.types) {
                week[d].sessions.append(type)
                week[d].minutes = min(input.minutes[d], maxMinutes)
                if tennis.contains(d) {
                    notes.append("\(WeekPlan.dayNames[d]): \(type.shortTitle) after tennis. Upper body only, keep it short.")
                }
            }
        }
        // Free days get a short mobility session.
        for d in 0..<7 where week[d].sessions.isEmpty {
            week[d] = DayPlan(sessions: [.recovery], minutes: 15)
        }

        let plan = WeekPlan(days: week)
        if let best, best.score >= 50 {
            notes.append("Hard to fit legs away from tennis with these days. Check the warnings.")
        }
        if count >= 3 {
            notes.append("Legs and jumps are kept away from the day after tennis.")
        }
        return PlanSuggestion(plan: plan, notes: notes)
    }

    static func sessionTypes(for count: Int) -> [SessionType] {
        switch count {
        case 0: return []
        case 1: return [.fullBody]
        case 2: return [.fullBody, .fullBody]
        case 3: return [.pull, .legs, .push]
        default: return [.pull, .legs, .push, .athletic]
        }
    }

    /// Lower = better.
    static func score(days: [Int], types: [SessionType], tennis: Set<Int>) -> Int {
        var s = 0
        for (d, t) in zip(days, types) {
            let previous = (d + 6) % 7
            let next = (d + 1) % 7
            if t.isHeavyLegs {
                if tennis.contains(d) { s += 100 }                         // legs on a tennis day
                if tennis.contains(previous) { s += t == .fullBody ? 15 : 50 } // legs the day after
                if tennis.contains(next) { s += 8 }                        // tired legs for tennis
            } else if tennis.contains(previous) {
                s += 2
            }
            if tennis.contains(d) { s += 4 }                               // double day
        }
        let set = Set(days)
        for d in days where set.contains((d + 1) % 7) { s += 3 }           // back-to-back gym days
        // Two leg-heavy days in a row = no recovery for the legs.
        for (d, t) in zip(days, types) where t.isHeavyLegs {
            if let i = days.firstIndex(of: (d + 1) % 7), types[i].isHeavyLegs { s += 10 }
        }
        // Push and pull on back-to-back days both load the shoulders.
        for (d, t) in zip(days, types) where t == .push || t == .pull {
            if let i = days.firstIndex(of: (d + 1) % 7), types[i] == .push || types[i] == .pull { s += 1 }
        }
        return s
    }

    static func combinations(_ items: [Int], _ k: Int) -> [[Int]] {
        guard k > 0 else { return [[]] }
        guard items.count >= k else { return [] }
        if k == items.count { return [items] }
        let first = items[0]
        let rest = Array(items.dropFirst())
        return combinations(rest, k - 1).map { [first] + $0 } + combinations(rest, k)
    }

    static func permutations(_ items: [SessionType]) -> [[SessionType]] {
        guard items.count > 1 else { return [items] }
        var result: [[SessionType]] = []
        var seen = Set<String>()
        for (i, item) in items.enumerated() {
            var rest = items
            rest.remove(at: i)
            for p in permutations(rest) {
                let candidate = [item] + p
                let key = candidate.map(\.rawValue).joined(separator: ",")
                if seen.insert(key).inserted { result.append(candidate) }
            }
        }
        return result
    }
}

// MARK: - AI planner (optional, uses your Claude key)

enum PlanAI {
    private struct Reply: Decodable {
        let days: [[String]]
        let minutes: [Int]?
        let notes: [String]?
    }

    static func suggest(inputs: PlanInputs, current: WeekPlan, note: String) async throws -> PlanSuggestion {
        let names = WeekPlan.dayNames
        let tennis = inputs.tennisDays.sorted().map { names[$0] }.joined(separator: ", ")
        let gym = inputs.gymDays.sorted().map { names[$0] }.joined(separator: ", ")
        let minutes = (0..<7).map { "\(names[$0]): \(inputs.minutes[$0]) min" }.joined(separator: ", ")
        let currentText = (0..<7).map { "\(names[$0]): \(current.days[$0].summary)" }.joined(separator: "; ")

        let system = """
        You plan training weeks for a 23-year-old student who plays tennis (2+ hour sessions) and trains in a gym.
        Goal: strong, mobile, athletic. Not bodybuilding. Moving towards calisthenics.
        Session ids you may use: pull, legs, push, athletic, fullBody, tennis, recovery.
        Rules:
        - Never put legs, athletic or fullBody on a tennis day or the day after a tennis day, unless there is no other option.
        - A gym session on a tennis day must be pull or push, max 45 minutes.
        - With 3 gym days use pull, legs, push. With 4 add athletic. With 2 use fullBody twice.
        - Gym only on days the user can go. Tennis on the user's tennis days.
        - Busy school week: max 3 gym days, max 60 min. Exams: 2 fullBody sessions, max 45 min.
        - Free days get "recovery" (15 min mobility).
        - Respect the user's extra note.
        Reply with ONLY JSON, no other text:
        {"days": [[...Monday ids], [...Tuesday], ... 7 arrays], "minutes": [7 numbers for gym time], "notes": ["max 3 short sentences explaining the plan"]}
        """
        let user = """
        Tennis days: \(tennis.isEmpty ? "none" : tennis)
        Days I can go to the gym: \(gym.isEmpty ? "none" : gym)
        Gym sessions wanted: \(inputs.gymCount)
        Time per day: \(minutes)
        School: \(inputs.busyness.title)
        Current plan: \(currentText)
        Extra note: \(note.isEmpty ? "none" : note)
        """

        let text = try await ClaudeClient.ask(system: system, user: user)
        guard let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") else {
            throw ClaudeClient.APIError(message: "The AI answer had no plan in it. Try again.")
        }
        let json = Data(text[start...end].utf8)
        let reply = try JSONDecoder().decode(Reply.self, from: json)
        guard reply.days.count == 7 else {
            throw ClaudeClient.APIError(message: "The AI plan did not have 7 days. Try again.")
        }

        var week: [DayPlan] = []
        for i in 0..<7 {
            let sessions = reply.days[i].compactMap { SessionType(rawValue: $0) }
            let m = reply.minutes?.indices.contains(i) == true ? reply.minutes![i] : inputs.minutes[i]
            week.append(DayPlan(sessions: sessions, minutes: sessions == [.recovery] ? 15 : max(15, m)))
        }
        return PlanSuggestion(plan: WeekPlan(days: week), notes: Array((reply.notes ?? []).prefix(3)))
    }
}
