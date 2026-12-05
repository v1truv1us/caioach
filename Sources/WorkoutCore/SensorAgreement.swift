import Foundation

/// Conservative one-to-one event correlation for diagnostics. Phone and watch
/// wall clocks must be calibrated before relying on this for automatic fusion.
/// The primary count is never increased by secondary detections.
public struct SensorAgreement: Equatable, Sendable {
    public let primary: Int
    public let secondary: Int
    public let matched: Int
    public var unmatchedPrimary: Int { primary - matched }
    public var unmatchedSecondary: Int { secondary - matched }
    public static func compare(primary: [Date], secondary: [Date], tolerance: TimeInterval = 0.5) -> SensorAgreement {
        let a = Array(Set(primary.filter { $0.timeIntervalSinceReferenceDate.isFinite })).sorted()
        let b = Array(Set(secondary.filter { $0.timeIntervalSinceReferenceDate.isFinite })).sorted()
        guard tolerance.isFinite, tolerance >= 0 else { return .init(primary: a.count, secondary: b.count, matched: 0) }
        var i = 0, j = 0, matched = 0
        while i < a.count && j < b.count {
            let delta = a[i].timeIntervalSince(b[j])
            if abs(delta) <= tolerance { matched += 1; i += 1; j += 1 }
            else if delta < 0 { i += 1 }
            else { j += 1 }
        }
        return .init(primary: a.count, secondary: b.count, matched: matched)
    }
}
public struct CoachResults: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let sessions: [WorkoutSession]
    public init(sessions: [WorkoutSession], exportedAt: Date = Date()) {
        schemaVersion = 1; self.exportedAt = exportedAt
        self.sessions = sessions.filter { !$0.sets.isEmpty || $0.legacyCardioMinutes != nil }.map { original in
            var session = original
            session.legacySourceJSON = nil
            return session
        }
    }
}
