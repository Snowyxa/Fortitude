import Foundation

enum SessionType: String, CaseIterable, Identifiable, Codable {
    case pull, legs, push, athletic, fullBody, tennis, recovery

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pull: return "Gym · Pull"
        case .legs: return "Gym · Legs"
        case .push: return "Gym · Push + shoulders"
        case .athletic: return "Gym · Athletic"
        case .fullBody: return "Gym · Full body"
        case .tennis: return "Tennis"
        case .recovery: return "Rest + mobility"
        }
    }

    var shortTitle: String {
        switch self {
        case .pull: return "Pull"
        case .legs: return "Legs"
        case .push: return "Push"
        case .athletic: return "Athletic"
        case .fullBody: return "Full body"
        case .tennis: return "Tennis"
        case .recovery: return "Mobility"
        }
    }

    var subtitle: String {
        switch self {
        case .pull: return "Pull-up progression, rows, shoulder care, core"
        case .legs: return "Single-leg strength, hamstrings, groin, core"
        case .push: return "Push-up, dip and overhead progressions, Lu raises"
        case .athletic: return "Jumps, rotation power, carries, core"
        case .fullBody: return "A bit of everything. For busy weeks."
        case .tennis: return "Warm up before. Stretch after."
        case .recovery: return "15 minutes of easy mobility"
        }
    }

    var icon: String {
        switch self {
        case .pull: return "figure.strengthtraining.traditional"
        case .legs: return "figure.cross.training"
        case .push: return "figure.strengthtraining.functional"
        case .athletic: return "bolt.fill"
        case .fullBody: return "figure.mixed.cardio"
        case .tennis: return "figure.tennis"
        case .recovery: return "figure.mind.and.body"
        }
    }

    /// Hard on the legs: keep away from tennis.
    var isHeavyLegs: Bool { self == .legs || self == .athletic || self == .fullBody }
    var isGym: Bool { [.pull, .legs, .push, .athletic, .fullBody].contains(self) }

    static var gymTypes: [SessionType] { allCases.filter(\.isGym) }
}

struct SessionBlock: Identifiable {
    let title: String
    let items: [String]   // exercise ids, or "prog:<name>" for your current step
    var id: String { title }
}

enum SessionTemplate {
    static let mainTitles: Set<String> = ["Main", "Power"]

    /// The full session.
    static func blocks(for type: SessionType) -> [SessionBlock] {
        switch type {
        case .pull:
            return [
                SessionBlock(title: "Warm-up", items: ["arm_circles", "band_pull_apart"]),
                SessionBlock(title: "Main", items: ["prog:Pull-up", "db_row"]),
                SessionBlock(title: "Shoulder care", items: ["face_pull", "band_er"]),
                SessionBlock(title: "Core", items: ["dead_bug", "pallof"]),
                SessionBlock(title: "Forearm", items: ["reverse_wrist_curl"])
            ]
        case .legs:
            return [
                SessionBlock(title: "Warm-up", items: ["worlds_greatest", "hip_flexor"]),
                SessionBlock(title: "Main", items: ["goblet_squat", "split_squat", "sl_rdl", "nordic"]),
                SessionBlock(title: "Injury prevention", items: ["copenhagen", "calf_raise"]),
                SessionBlock(title: "Core", items: ["side_plank", "woodchop"])
            ]
        case .push:
            return [
                SessionBlock(title: "Warm-up", items: ["arm_circles", "scap_pushup"]),
                SessionBlock(title: "Main", items: ["prog:Push-up", "prog:Dip", "prog:Overhead press"]),
                SessionBlock(title: "Shoulder care", items: ["lu_raise", "cuban_press", "ytw"]),
                SessionBlock(title: "Core", items: ["plank", "hanging_leg_raise"])
            ]
        case .athletic:
            return [
                SessionBlock(title: "Warm-up", items: ["worlds_greatest", "cone_hops"]),
                SessionBlock(title: "Power", items: ["box_jump", "lateral_bound", "kb_swing", "landmine_180"]),
                SessionBlock(title: "Strength", items: ["farmer_walk", "wrist_curl"]),
                SessionBlock(title: "Core", items: ["ab_rollout", "pallof"])
            ]
        case .fullBody:
            return [
                SessionBlock(title: "Warm-up", items: ["arm_circles", "worlds_greatest"]),
                SessionBlock(title: "Main", items: ["prog:Pull-up", "goblet_squat", "prog:Push-up", "sl_rdl"]),
                SessionBlock(title: "Shoulder care", items: ["lu_raise", "face_pull"]),
                SessionBlock(title: "Core", items: ["pallof", "side_plank"])
            ]
        case .tennis:
            return [
                SessionBlock(title: "Before tennis", items: ["arm_circles", "worlds_greatest", "band_er"]),
                SessionBlock(title: "After tennis", items: ["calf_stretch", "hamstring_9090", "hip_flexor", "sleeper_stretch", "adductor_stretch"])
            ]
        case .recovery:
            return [
                SessionBlock(title: "Mobility flow", items: ["worlds_greatest", "cat_stretch", "hip_flexor", "hamstring_9090",
                                                             "adductor_stretch", "chest_stretch", "upper_back_stretch", "childs_pose"])
            ]
        }
    }

    /// The session cut to fit the time you have.
    /// 30 min: main work + 1 core. 45 min: no extras. 60 min: full. 75+ min: full + cool-down.
    static func blocks(for type: SessionType, minutes: Int) -> [SessionBlock] {
        let full = blocks(for: type)
        guard type.isGym else { return full }

        if minutes <= 30 {
            return full.compactMap { block in
                if mainTitles.contains(block.title) { return block }
                if block.title == "Warm-up" || block.title == "Core" {
                    return SessionBlock(title: block.title, items: Array(block.items.prefix(1)))
                }
                return nil
            }
        }
        if minutes <= 45 {
            return full.compactMap { block in
                if mainTitles.contains(block.title) || block.title == "Warm-up" || block.title == "Core" { return block }
                if block.title == "Shoulder care" || block.title == "Injury prevention" {
                    return SessionBlock(title: block.title, items: Array(block.items.prefix(1)))
                }
                return nil
            }
        }
        if minutes >= 75 {
            return full + [SessionBlock(title: "Cool-down", items: ["hamstring_9090", "chest_stretch", "childs_pose"])]
        }
        return full
    }
}

// MARK: - Week plan

struct DayPlan: Equatable {
    var sessions: [SessionType]   // empty = full rest
    var minutes: Int              // time for the gym part

    var isRest: Bool { sessions.isEmpty }
    var gym: SessionType? { sessions.first(where: \.isGym) }
    var hasTennis: Bool { sessions.contains(.tennis) }

    var summary: String {
        if sessions.isEmpty { return "Rest" }
        return sessions.map(\.shortTitle).joined(separator: " + ")
    }

    var icon: String {
        if let gym { return gym.icon }
        return sessions.first?.icon ?? "moon.zzz"
    }
}

/// Monday to Sunday. Stored as text, e.g. "pull@60,rest,legs@45,...,tennis+push@45".
struct WeekPlan: Equatable {
    static let storageKey = "weekPlan.v2"
    static let defaultRaw: String = PlanGenerator.make(PlanInputs.standard).plan.raw
    static let dayNames = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    static let shortDayNames = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    static let dayLetters = ["M", "T", "W", "T", "F", "S", "S"]

    var days: [DayPlan]

    init(days: [DayPlan]) {
        self.days = days
    }

    init(raw: String) {
        let parts = raw.split(separator: ",", omittingEmptySubsequences: false).map(String.init)
        var parsed: [DayPlan] = []
        for part in parts {
            let pieces = part.split(separator: "@")
            let minutes = pieces.count > 1 ? Int(pieces[1]) ?? 60 : 60
            let names = pieces.first.map { $0.split(separator: "+").map(String.init) } ?? []
            let sessions = names.compactMap { SessionType(rawValue: $0) }
            parsed.append(DayPlan(sessions: sessions, minutes: minutes))
        }
        if parsed.count == 7 {
            days = parsed
        } else {
            days = Array(repeating: DayPlan(sessions: [], minutes: 60), count: 7)
        }
    }

    var raw: String {
        days.map { day in
            day.sessions.isEmpty ? "rest" : day.sessions.map(\.rawValue).joined(separator: "+") + "@\(day.minutes)"
        }.joined(separator: ",")
    }

    /// Monday = 0 ... Sunday = 6
    static func index(for date: Date) -> Int {
        let weekday = Calendar.current.component(.weekday, from: date) // Sunday = 1
        return (weekday + 5) % 7
    }

    func day(for date: Date) -> DayPlan { days[WeekPlan.index(for: date)] }

    var activeDaysPerWeek: Int {
        days.filter { day in day.sessions.contains { $0 != .recovery } }.count
    }

    var gymDays: Int { days.filter { $0.gym != nil }.count }
    var tennisDays: Int { days.filter(\.hasTennis).count }

    var warnings: [String] {
        var result: [String] = []
        for i in 0..<7 {
            guard let gym = days[i].gym, gym.isHeavyLegs else { continue }
            let previous = days[(i + 6) % 7]
            if days[i].hasTennis {
                result.append("\(WeekPlan.dayNames[i]): \(gym.shortTitle) on a tennis day. Do upper body instead.")
            } else if previous.hasTennis {
                result.append("\(WeekPlan.dayNames[i]): \(gym.shortTitle) right after tennis. Your legs need recovery.")
            }
        }
        if !days.contains(where: { $0.sessions.isEmpty || $0.sessions == [.recovery] }) {
            result.append("No rest day. Add at least one.")
        }
        return result
    }
}
