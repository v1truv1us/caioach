import Foundation

public enum TrainingGoal: String, Codable, CaseIterable, Identifiable, Sendable {
    case strength, muscle, consistency
    public var id: Self { self }
    public var title: String {
        switch self {
        case .strength: return "Get stronger"
        case .muscle: return "Build muscle"
        case .consistency: return "Train consistently"
        }
    }
}

public enum TrainingEquipment: String, Codable, CaseIterable, Identifiable, Sendable {
    case bodyweight, dumbbells, gym
    public var id: Self { self }
    public var title: String {
        switch self {
        case .bodyweight: return "Bodyweight only"
        case .dumbbells: return "Dumbbells"
        case .gym: return "Gym equipment"
        }
    }
}

public enum TrainingExperience: String, Codable, CaseIterable, Identifiable, Sendable {
    case new, some, regular
    public var id: Self { self }
    public var title: String {
        switch self {
        case .new: return "New or returning"
        case .some: return "Some experience"
        case .regular: return "Training regularly"
        }
    }
}

public enum TrainingEffort: String, Codable, CaseIterable, Identifiable, Sendable {
    case easy, challenging, tooHard
    public var id: Self { self }
    public var title: String {
        switch self {
        case .easy: return "Had plenty left"
        case .challenging: return "Challenging"
        case .tooHard: return "Too hard"
        }
    }
}

public struct TrainingProfile: Codable, Equatable, Sendable {
    public var goal: TrainingGoal
    public var equipment: TrainingEquipment
    public var experience: TrainingExperience
    public var daysPerWeek: Int
    public var minutesPerSession: Int

    public init(goal: TrainingGoal = .consistency, equipment: TrainingEquipment = .bodyweight,
                experience: TrainingExperience = .new, daysPerWeek: Int = 2, minutesPerSession: Int = 25) {
        self.goal = goal
        self.equipment = equipment
        self.experience = experience
        self.daysPerWeek = daysPerWeek
        self.minutesPerSession = minutesPerSession
    }

    public var isValid: Bool {
        (2...4).contains(daysPerWeek) && [15, 25, 35].contains(minutesPerSession)
    }
}

public struct AdaptiveNextStep: Equatable, Sendable {
    public let targetReps: Int
    public let explanation: String
    public let resistanceKg: Double?
    public let allowsHistoryWeight: Bool
}

public enum AdaptiveTraining {
    public static func weeklyCompleted(sessions: [WorkoutSession], now: Date = Date(),
                                       calendar: Calendar = .current) -> Int {
        Set(sessions.filter { session in
            guard let end = session.endedAt, end <= now, !session.sets.isEmpty else { return false }
            return calendar.isDate(end, equalTo: now, toGranularity: .weekOfYear)
        }.map { $0.id }).count
    }

    public static func makePlan(profile: TrainingProfile, sessions: [WorkoutSession], now: Date = Date()) -> CoachPlan {
        let safe = profile.isValid ? profile : TrainingProfile()
        let recentCount = weeklyCompleted(sessions: sessions, now: now)
        let secondTemplate = safe.daysPerWeek >= 3 && !recentCount.isMultiple(of: 2)
        let exercises: [String]
        switch (safe.equipment, secondTemplate) {
        case (.bodyweight, false): exercises = ["squat", "pushup", "glute-bridge"]
        case (.bodyweight, true): exercises = ["lunge", "pushup", "glute-bridge"]
        case (.dumbbells, false): exercises = ["goblet-squat", "row", "incline-press"]
        case (.dumbbells, true): exercises = ["romanian-deadlift", "shoulder-press", "row"]
        case (.gym, false): exercises = ["leg-press", "chest-press", "cable-row"]
        case (.gym, true): exercises = ["leg-curl", "lat-pulldown", "chest-press"]
        }

        let workSets = safe.minutesPerSession == 35 && safe.experience != .new ? 3 : 2
        let selected = Array(exercises.prefix(safe.minutesPerSession == 15 ? 2 : 3))
        let baseline: Int
        let rest: Int
        switch safe.goal {
        case .strength: baseline = safe.experience == .new ? 6 : 5; rest = 120
        case .muscle: baseline = safe.experience == .new ? 8 : 10; rest = 90
        case .consistency: baseline = 8; rest = 75
        }

        let sets = selected.flatMap { id -> [SetPrescription] in
            guard let exercise = Catalog.exercises.first(where: { $0.id == id }) else { return [] }
            let next = nextStep(exercise: exercise, targetReps: baseline, sessions: sessions, now: now)
            // Do not copy a previously trained higher rep range into a newly changed goal.
            let suggested = next?.targetReps ?? baseline
            let reps = min(baseline + 3, max(max(3, baseline - 2), suggested))
            let load = reps == suggested ? next?.resistanceKg : nil
            return Array(repeating: SetPrescription(exerciseID: id, reps: reps, restSeconds: rest,
                                                    suggestedResistanceKg: load,
                                                    guidanceNote: reps == suggested ? next?.explanation : nil,
                                                    allowHistoricalLoad: next?.targetReps == nil || next?.allowsHistoryWeight == true),
                         count: workSets)
        }
        return CoachPlan(name: safe.goal.title + (secondTemplate ? " · B" : " · A"), sets: sets)
    }

    public static func nextStep(exercise: Exercise, targetReps: Int?,
                                sessions: [WorkoutSession], now: Date = Date()) -> AdaptiveNextStep? {
        guard exercise.kind == .repetitions, exercise.id != "assisted-pullup",
              let fallback = targetReps, (1...30).contains(fallback) else { return nil }

        let cutoff = now.addingTimeInterval(-28 * 24 * 60 * 60)
        let eligibleSessions = sessions.compactMap { session -> (Date, [CompletedSet])? in
            guard let end = session.endedAt, end >= cutoff, end <= now else { return nil }
            let sets = session.sets.filter { set in
                set.exerciseID == exercise.id && set.isValid && set.reps > 0 &&
                set.completedAt <= end && set.durationSeconds == nil && set.distanceMeters == nil &&
                set.legacyDose == nil && (set.side == nil || set.side == .both) &&
                set.plannedRepTarget.map { (1...30).contains($0) } == true
            }
            return sets.isEmpty ? nil : (end, sets)
        }
        guard let latest = eligibleSessions.max(by: { $0.0 < $1.0 }),
              let newest = latest.1.max(by: { $0.completedAt < $1.completedAt }),
              let usedTarget = newest.plannedRepTarget else { return nil }

        let matching = latest.1.filter { $0.plannedRepTarget == usedTarget &&
            sameLoad($0.resistanceKg, newest.resistanceKg, exerciseID: exercise.id)
        }

        if newest.trainingEffort == .tooHard || newest.reps < usedTarget ||
            matching.contains(where: { $0.trainingEffort == .tooHard || $0.reps < usedTarget }) {
            let reduced = max(1, usedTarget - 1)
            return .init(targetReps: reduced,
                         explanation: "The last matching workout fell short of the rep target or you marked it too hard. Start the next one a little easier.",
                         resistanceKg: nil, allowsHistoryWeight: false)
        }

        guard matching.count >= 2 && matching.count == latest.1.count && matching.allSatisfy({ $0.trainingEffort == .easy }),
              (3..<15).contains(usedTarget) else {
            return .init(targetReps: usedTarget,
                         explanation: "Repeat the target for now. Increase only after two comparable sets feel easy.",
                         resistanceKg: nil, allowsHistoryWeight: true)
        }
        let load = newest.resistanceKg.flatMap { $0 > 0 && $0 <= 1000 ? $0 : nil }
        return .init(targetReps: usedTarget + 1,
                     explanation: "Two or more matching sets felt easy and met the target. Try one extra rep at the same weight, not more weight.",
                     resistanceKg: load, allowsHistoryWeight: true)
    }

    private static func sameLoad(_ first: Double?, _ second: Double?, exerciseID: String) -> Bool {
        if let first, let second, first > 0, second > 0 { return abs(first - second) < 0.005 }
        let bodyweight: Set<String> = ["squat", "pushup", "lunge", "glute-bridge"]
        return bodyweight.contains(exerciseID) && (first ?? 0) == 0 && (second ?? 0) == 0
    }
}
