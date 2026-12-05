import Foundation

public struct WorkoutArchive: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public private(set) var current: WorkoutSession
    public private(set) var history: [WorkoutSession]
    public private(set) var plan: CoachPlan?
    public private(set) var restUntil: Date?
    public init(current: WorkoutSession = WorkoutSession()) {
        schemaVersion = 1; self.current = current; history = []; plan = nil; restUntil = nil
    }
    public var nextSet: SetPrescription? {
        guard let plan, current.sets.count < plan.sets.count else { return nil }
        return plan.sets[current.sets.count]
    }
    public mutating func apply(_ plan: CoachPlan) -> Bool {
        guard plan.validate(), current.sets.isEmpty, current.endedAt == nil else { return false }
        self.plan = plan; return true
    }
    @discardableResult public mutating func record(_ set: CompletedSet, now: Date = Date()) -> Bool {
        if let plan {
            guard current.sets.count < plan.sets.count, nextSet?.exerciseID == set.exerciseID else { return false }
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
        current = WorkoutSession(); plan = nil; restUntil = nil; return true
    }
    public mutating func deleteArchived(id: UUID) { history.removeAll { $0.id == id } }
    public var allSessions: [WorkoutSession] { history + [current] }
}
