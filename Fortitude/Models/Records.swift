import Foundation
import SwiftData

/// One training day entry: a gym workout, a tennis session or a mobility session.
@Model
final class WorkoutSession {
    var date: Date
    var typeRaw: String
    var durationMinutes: Int
    var note: String
    @Relationship(deleteRule: .cascade, inverse: \SetEntry.session)
    var sets: [SetEntry] = []

    init(date: Date = .now, type: SessionType, durationMinutes: Int, note: String = "") {
        self.date = date
        self.typeRaw = type.rawValue
        self.durationMinutes = durationMinutes
        self.note = note
    }

    var type: SessionType { SessionType(rawValue: typeRaw) ?? .recovery }
}

/// One logged set.
@Model
final class SetEntry {
    var exerciseID: String
    var order: Int
    var reps: Int
    var weight: Double
    var seconds: Int
    var session: WorkoutSession?

    init(exerciseID: String, order: Int, reps: Int, weight: Double, seconds: Int) {
        self.exerciseID = exerciseID
        self.order = order
        self.reps = reps
        self.weight = weight
        self.seconds = seconds
    }

    var shortText: String {
        if seconds > 0 && reps == 0 { return "\(seconds)s" }
        if weight > 0 { return "\(reps)×\(weight.kgText)" }
        return "\(reps)"
    }
}

@Model
final class WeightEntry {
    var date: Date
    var kg: Double

    init(date: Date = .now, kg: Double) {
        self.date = date
        self.kg = kg
    }
}

/// Your own form photos for an exercise.
@Model
final class ExercisePhoto {
    var exerciseID: String
    var date: Date
    @Attribute(.externalStorage) var data: Data

    init(exerciseID: String, data: Data) {
        self.exerciseID = exerciseID
        self.date = .now
        self.data = data
    }
}

extension Double {
    /// 20.0 -> "20", 22.5 -> "22.5"
    var kgText: String {
        self == rounded() ? String(Int(self)) : String(format: "%.1f", self)
    }
}
