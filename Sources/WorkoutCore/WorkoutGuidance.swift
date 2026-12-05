import Foundation

/// On-device guidance based on the plan and saved sets, never on inferred form or effort.
public struct WorkoutRecommendation: Equatable, Sendable {
    public let targetReps: Int?
    /// Optional repeat load. Nil is deliberate when the log does not support a recommendation.
    public let resistanceKg: Double?
    public let lastReps: Int?
    public let lastResistanceKg: Double?
    public let explanation: String
    public let cue: String
    public let restSeconds: Int?
}

public enum WorkoutGuidance {
    /// Optional starting point for users who do not have an imported plan.
    public static let starterPlan = CoachPlan(name: "Full-body starter", sets: [
        .init(exerciseID: "squat", reps: 8, restSeconds: 60),
        .init(exerciseID: "squat", reps: 8, restSeconds: 60),
        .init(exerciseID: "pushup", reps: 6, restSeconds: 60),
        .init(exerciseID: "pushup", reps: 6, restSeconds: 60),
        .init(exerciseID: "row", reps: 8, restSeconds: 60),
        .init(exerciseID: "row", reps: 8, restSeconds: 60)
    ])

    public static func recommendation(
        for prescription: SetPrescription?, exercise: Exercise,
        sessions: [WorkoutSession], current: WorkoutSession, now: Date = Date()
    ) -> WorkoutRecommendation {
        func make(_ explanation: String, target: Int? = nil, previous: CompletedSet? = nil,
                  repeatLoad: Double? = nil, rest: Int? = nil) -> WorkoutRecommendation {
            .init(targetReps: target, resistanceKg: repeatLoad, lastReps: previous?.reps,
                  lastResistanceKg: previous?.resistanceKg, explanation: explanation,
                  cue: setupCue(for: exercise.id), restSeconds: rest)
        }

        switch exercise.kind {
        case .timed:
            return make("Choose a comfortable time target. There’s no weight recommendation for this movement.")
        case .distance:
            return make("Choose a distance you can cover at a comfortable pace.")
        case .repetitions:
            break
        }

        let matchingPrescription = prescription.flatMap {
            $0.exerciseID == exercise.id && (1...1000).contains($0.reps)
                && (0...3600).contains($0.restSeconds) ? $0 : nil
        }
        let target = matchingPrescription?.reps
        let rest = matchingPrescription?.restSeconds
        // Use the latest comparable set, including sets already logged today. Older and
        // unilateral entries remain in history, but are not treated as load prescriptions.
        let cutoff = now.addingTimeInterval(-90 * 24 * 60 * 60)
        let priorSets = sessions
            .filter { $0.id != current.id && ($0.endedAt.map { $0 <= now } ?? false) }
            .flatMap(\.sets)
        let previous = (priorSets + current.sets).lastMax { set -> Date? in
            guard set.exerciseID == exercise.id, set.isValid, set.reps > 0,
                  set.durationSeconds == nil, set.distanceMeters == nil,
                  set.legacyDose == nil, set.side == nil || set.side == .both,
                  set.completedAt >= cutoff, set.completedAt <= now else { return nil }
            return set.completedAt
        }

        if let planned = matchingPrescription?.suggestedResistanceKg,
           planned.isFinite, (0...1000).contains(planned), exercise.id != "assisted-pullup" {
            if planned == 0 {
                return make(matchingPrescription?.guidanceNote ?? "The plan calls for no added weight.", target: target, previous: previous, rest: rest)
            }
            return make(matchingPrescription?.guidanceNote ?? "This weight comes from your plan. Start lighter if your warm-up doesn’t feel controlled.",
                        target: target, previous: previous, repeatLoad: planned, rest: rest)
        }
        if bodyweight.contains(exercise.id) {
            return make(matchingPrescription?.guidanceNote ?? "Start with bodyweight. Use the last set as a reference, not as a requirement.",
                        target: target, previous: previous, rest: rest)
        }
        if exercise.id == "assisted-pullup" {
            return make("Choose assistance that lets you control each rep. More assistance makes the movement easier.",
                        target: target, previous: previous, rest: rest)
        }
        if matchingPrescription?.allowHistoricalLoad == false || previous?.trainingEffort == .tooHard {
            return make(matchingPrescription?.guidanceNote ?? "The last set felt too hard. Choose a lighter load you can control.",
                        target: target, previous: previous, rest: rest)
        }
        guard let previous, let load = previous.resistanceKg, load > 0 else {
            return make("No recent weight logged for this movement. Start light and adjust after a warm-up.",
                        target: target, previous: previous, rest: rest)
        }
        guard let target else {
            return make("Your last set is shown for reference. Pick a rep goal and use a load you can control.",
                        previous: previous)
        }
        guard previous.reps >= target else {
            return make("Your last set was below today’s rep target. If that set felt hard, try a lighter load.",
                        target: target, previous: previous, rest: rest)
        }
        return make(matchingPrescription?.guidanceNote ?? "You hit today’s rep target at this weight before. Repeat it only if the setup matches and the warm-up feels controlled.",
                    target: target, previous: previous, repeatLoad: load, rest: rest)
    }

    public static func afterSet(_ set: CompletedSet, targetReps: Int?, hasNextSet: Bool) -> String {
        guard hasNextSet else { return "Set logged. Review today’s work before you finish." }
        guard let targetReps, targetReps > 0, set.reps > 0,
              set.durationSeconds == nil, set.distanceMeters == nil, set.legacyDose == nil else {
            return "Set logged. Take the rest you need before the next set."
        }
        if set.reps < targetReps {
            return "Logged \(set.reps) of \(targetReps) target reps. Rest first. If that set felt too hard, use less resistance on the next set of this movement."
        }
        return "Rep target met. Take your rest and keep the next set controlled; there’s no need to add weight automatically."
    }

    private static let bodyweight: Set<String> = [
        "squat", "pushup", "lunge", "pullup", "glute-bridge", "step-up", "split-squat", "crunch", "reverse-crunch"
    ]

    private static func setupCue(for id: String) -> String {
        switch id {
        case "squat", "goblet-squat", "back-squat", "front-squat", "leg-press":
            return "Set your feet firmly and lower at a pace you can control."
        case "lunge", "split-squat", "step-up":
            return "Get steady before each rep. A stable setup matters more than speed."
        case "row", "cable-row", "lat-pulldown", "pullup", "assisted-pullup", "face-pull":
            return "Start from a stable position and control the return instead of letting the weight pull you back."
        case "pushup", "bench", "incline-press", "chest-press", "shoulder-press":
            return "Set up before the first rep and lower under control."
        case "deadlift", "romanian-deadlift", "kb-swing":
            return "Practice the hinge with a light load first and reset if you lose your setup."
        case "curl", "hammer-curl", "cable-curl", "triceps-pushdown", "triceps-extension", "lateral-raise":
            return "Stay steady and move without swinging the weight."
        case "plank":
            return "Breathe steadily and end the set when you can’t hold a stable position."
        case "walk":
            return "Start at a pace where you can comfortably talk."
        default:
            return "Set up first and use a range you can control."
        }
    }
}

private extension Array {
    /// Latest item wins on equal timestamps, including a set just added to this session.
    func lastMax<Value: Comparable>(by key: (Element) -> Value?) -> Element? {
        var result: (Element, Value)?
        for item in self {
            guard let value = key(item) else { continue }
            if result.map({ $0.1 <= value }) ?? true { result = (item, value) }
        }
        return result?.0
    }
}
