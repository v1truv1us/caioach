import Foundation

public struct WorkoutArchive: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public private(set) var current: WorkoutSession
    public private(set) var history: [WorkoutSession]
    public private(set) var plan: CoachPlan?
    public private(set) var restUntil: Date?
    public private(set) var explicitlyStarted: Bool? = nil
    public private(set) var healthSavedIDs: [UUID]? = nil
    public init(current: WorkoutSession = WorkoutSession()) {
        schemaVersion = 1; self.current = current; history = []; plan = nil; restUntil = nil
    }
    public mutating func begin(now: Date = Date()) -> Bool {
        guard current.endedAt == nil, current.sets.isEmpty, explicitlyStarted != true else { return false }
        current.startedAt = now; explicitlyStarted = true; return true
    }
    public var nextSet: SetPrescription? {
        guard let plan, current.sets.count < plan.sets.count else { return nil }
        return plan.sets[current.sets.count]
    }
    public mutating func apply(_ plan: CoachPlan) -> Bool {
        guard plan.validate(), current.sets.isEmpty, current.endedAt == nil, explicitlyStarted != true else { return false }
        self.plan = plan; return true
    }
    @discardableResult public mutating func record(_ set: CompletedSet, now: Date = Date()) -> Bool {
        if let plan {
            guard current.sets.count < plan.sets.count, nextSet?.exerciseID == set.exerciseID, set.durationSeconds == nil, set.distanceMeters == nil else { return false }
        }
        let rest = nextSet?.restSeconds ?? 60
        guard current.append(set) else { return false }
        restUntil = now.addingTimeInterval(Double(rest)); return true
    }
    @discardableResult public mutating func finish(now: Date = Date()) -> Bool {
        guard current.endedAt == nil, !current.sets.isEmpty, now >= current.startedAt else { return false }
        current.endedAt = now; restUntil = nil
        return true
    }
    @discardableResult public mutating func startNew() -> Bool {
        guard current.endedAt != nil else { return false }
        if !history.contains(where: { $0.id == current.id }) { history.append(current) }
        current = WorkoutSession(); plan = nil; restUntil = nil; explicitlyStarted = nil; return true
    }
    public var isEmptyForRestore: Bool {
        history.isEmpty && current.sets.isEmpty && current.endedAt == nil && explicitlyStarted != true && plan == nil
    }
    public func wasSavedToHealth(_ id: UUID) -> Bool { healthSavedIDs?.contains(id) ?? false }
    public mutating func markSavedToHealth(_ id: UUID) {
        guard allSessions.contains(where: { $0.id == id && $0.endedAt != nil }), !wasSavedToHealth(id) else { return }
        healthSavedIDs = (healthSavedIDs ?? []) + [id]
    }
    public mutating func deleteArchived(id: UUID) { history.removeAll { $0.id == id } }
    public func isValid() -> Bool {
        guard schemaVersion == 1, Set(allSessions.map(\.id)).count == allSessions.count,
              history.allSatisfy({ $0.endedAt != nil }),
              plan.map({ $0.validate() && current.sets.count <= $0.sets.count &&
                  zip(current.sets, $0.sets).allSatisfy { $0.0.exerciseID == $0.1.exerciseID } }) ?? true
        else { return false }
        return allSessions.allSatisfy { session in
            (session.endedAt.map { $0 >= session.startedAt } ?? true) &&
            (session.legacyCardioMinutes.map { $0.isFinite && $0 >= 0 } ?? true) &&
            Set(session.sets.map(\.id)).count == session.sets.count &&
            session.sets.allSatisfy(\.isValid)
        }
    }
    /// Merge completed sessions without replacing existing IDs or the active workout.
    @discardableResult public mutating func mergeCompleted(_ sessions: [WorkoutSession]) -> Int {
        var ids = Set(allSessions.map(\.id))
        var count = 0
        for session in sessions {
            guard session.endedAt != nil, (!session.sets.isEmpty || session.legacyCardioMinutes != nil || session.legacySourceJSON != nil),
                  WorkoutArchive(current: session).isValid(), ids.insert(session.id).inserted else { continue }
            history.append(session); count += 1
        }
        history.sort { $0.startedAt < $1.startedAt }
        return count
    }
    public var allSessions: [WorkoutSession] { history + [current] }
}
