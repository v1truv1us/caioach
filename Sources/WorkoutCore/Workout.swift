import Foundation

public enum ExerciseKind: String, Codable, CaseIterable, Sendable { case repetitions, timed, distance }
public struct Exercise: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let kind: ExerciseKind
    public let modes: [TrackingMode]
    public init(id: String, name: String, kind: ExerciseKind = .repetitions, modes: [TrackingMode] = [.manual]) {
        self.id = id; self.name = name; self.kind = kind; self.modes = modes
    }
}
public enum Catalog {
    public static let exercises: [Exercise] = [
        .init(id: "squat", name: "Bodyweight squat", modes: [.manual, .camera]),
        .init(id: "pushup", name: "Push-up", modes: [.manual, .camera]),
        .init(id: "curl", name: "Dumbbell curl", modes: [.manual, .camera, .watch]),
        .init(id: "row", name: "Dumbbell row"),
        .init(id: "bench", name: "Bench press"),
        .init(id: "deadlift", name: "Deadlift", modes: [.manual, .camera]),
        .init(id: "lunge", name: "Reverse lunge", modes: [.manual, .camera]),
        .init(id: "leg-press", name: "Leg press"),
        .init(id: "lat-pulldown", name: "Lat pulldown"),
        .init(id: "goblet-squat", name: "Goblet squat", modes: [.manual, .camera]),
        .init(id: "back-squat", name: "Barbell back squat", modes: [.manual, .camera]),
        .init(id: "front-squat", name: "Front squat", modes: [.manual, .camera]),
        .init(id: "romanian-deadlift", name: "Romanian deadlift", modes: [.manual, .camera]),
        .init(id: "hip-thrust", name: "Hip thrust"),
        .init(id: "glute-bridge", name: "Glute bridge"),
        .init(id: "step-up", name: "Step-up"),
        .init(id: "split-squat", name: "Split squat", modes: [.manual, .camera]),
        .init(id: "leg-extension", name: "Leg extension"),
        .init(id: "leg-curl", name: "Leg curl"),
        .init(id: "calf-raise", name: "Calf raise"),
        .init(id: "incline-press", name: "Incline dumbbell press"),
        .init(id: "chest-press", name: "Machine chest press"),
        .init(id: "shoulder-press", name: "Dumbbell shoulder press"),
        .init(id: "lateral-raise", name: "Lateral raise"),
        .init(id: "face-pull", name: "Face pull"),
        .init(id: "cable-row", name: "Seated cable row"),
        .init(id: "pullup", name: "Pull-up"),
        .init(id: "assisted-pullup", name: "Assisted pull-up"),
        .init(id: "hammer-curl", name: "Hammer curl", modes: [.manual, .camera]),
        .init(id: "cable-curl", name: "Cable curl", modes: [.manual, .camera]),
        .init(id: "triceps-pushdown", name: "Triceps pushdown"),
        .init(id: "triceps-extension", name: "Overhead triceps extension"),
        .init(id: "crunch", name: "Crunch"),
        .init(id: "reverse-crunch", name: "Reverse crunch"),
        .init(id: "kb-swing", name: "Kettlebell swing"),
        .init(id: "plank", name: "Plank", kind: .timed, modes: [.timed]),
        .init(id: "walk", name: "Walking", kind: .distance, modes: [.distance])
    ]
}
public struct SetPrescription: Codable, Equatable, Sendable {
    public var exerciseID: String
    public var reps: Int
    public var restSeconds: Int
    /// Optional plan-provided load, in kilograms. Original plan JSON may omit it.
    public var suggestedResistanceKg: Double?
    public var guidanceNote: String?
    public var allowHistoricalLoad: Bool?
    public init(exerciseID: String, reps: Int, restSeconds: Int = 60, suggestedResistanceKg: Double? = nil,
                guidanceNote: String? = nil, allowHistoricalLoad: Bool? = nil) {
        self.exerciseID = exerciseID; self.reps = reps; self.restSeconds = restSeconds
        self.suggestedResistanceKg = suggestedResistanceKg
        self.guidanceNote = guidanceNote
        self.allowHistoricalLoad = allowHistoricalLoad
    }
}
public struct LegacyDose: Codable, Equatable, Sendable {
    public var kind: String
    public var value: Int
    public var perSide: Bool
    public init(kind: String, value: Int, perSide: Bool) {
        self.kind = kind; self.value = value; self.perSide = perSide
    }
}
public enum SetSide: String, Codable, CaseIterable, Sendable { case both, left, right, alternating }
public struct CompletedSet: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var exerciseID: String
    public var reps: Int
    public var resistanceKg: Double?
    public var completedAt: Date
    public var legacyDose: LegacyDose? = nil
    public var durationSeconds: Double? = nil
    public var distanceMeters: Double? = nil
    public var side: SetSide? = nil
    public var trainingEffort: TrainingEffort? = nil
    public var plannedRepTarget: Int? = nil
    public var isValid: Bool {
        !exerciseID.isEmpty && (0...1000).contains(reps) &&
        (resistanceKg.map { $0.isFinite && $0 >= 0 } ?? true) &&
        (durationSeconds.map { $0.isFinite && $0 > 0 && $0 <= 86400 } ?? true) &&
        (distanceMeters.map { $0.isFinite && $0 > 0 && $0 <= 1_000_000 } ?? true) &&
        !(durationSeconds != nil && distanceMeters != nil) &&
        (plannedRepTarget.map { (1...1000).contains($0) } ?? true) &&
        ((trainingEffort != nil || plannedRepTarget != nil) ? (reps > 0 && durationSeconds == nil && distanceMeters == nil && legacyDose == nil) : true) &&
        ((durationSeconds != nil || distanceMeters != nil) ? reps == 0 && legacyDose == nil : true) &&
        (legacyDose.map { ["reps", "time", "distance"].contains($0.kind) && $0.value >= 0 } ?? true)
    }
    public var displayDose: String {
        if let seconds = durationSeconds { return String(format: "%.0f s", seconds) }
        if let meters = distanceMeters { return String(format: "%.0f m", meters) }
        guard let dose = legacyDose else { return "\(reps) reps" }
        let unit = dose.kind == "time" ? "s" : dose.kind == "distance" ? "distance (legacy units)" : "reps"
        return "\(dose.value) \(unit)" + (dose.perSide ? " per side" : "")
    }
    public init(exerciseID: String, reps: Int, resistanceKg: Double? = nil, completedAt: Date = Date()) {
        self.exerciseID = exerciseID; self.reps = reps; self.resistanceKg = resistanceKg; self.completedAt = completedAt
    }
}
public struct WorkoutSession: Codable, Identifiable, Equatable, Sendable {
    public var id = UUID()
    public var startedAt = Date()
    public var endedAt: Date?
    public var sets: [CompletedSet] = []
    public var legacyCardioMinutes: Double? = nil
    public var legacySourceJSON: Data? = nil
    public init() {}
    @discardableResult public mutating func append(_ set: CompletedSet) -> Bool {
        guard endedAt == nil, set.isValid,
              set.resistanceKg.map({ $0.isFinite && $0 >= 0 }) ?? true,
              !sets.contains(where: { $0.id == set.id }) else { return false }
        sets.append(set); return true
    }
}
public struct CoachPlan: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let name: String
    public let sets: [SetPrescription]
    public init(name: String, sets: [SetPrescription]) { schemaVersion = 1; self.name = name; self.sets = sets }
    public func validate() -> Bool {
        schemaVersion == 1 && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !sets.isEmpty && sets.count <= 200 && sets.allSatisfy { set in
            Catalog.exercises.contains { $0.id == set.exerciseID && $0.kind == .repetitions } &&
            (1...1000).contains(set.reps) && (0...3600).contains(set.restSeconds) &&
            (set.suggestedResistanceKg.map { $0.isFinite && (0...1000).contains($0) } ?? true) &&
            (set.guidanceNote.map { $0.utf8.count <= 500 } ?? true)
        }
    }
}
