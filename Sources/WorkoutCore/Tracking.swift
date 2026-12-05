import Foundation

public enum TrackingMode: String, Codable, Sendable { case manual, camera, watch, hybrid, timed, distance }
public enum RepSource: String, Codable, Sendable { case camera, watch, manual }
public struct RepCandidate: Codable, Equatable, Sendable {
    public let id: UUID
    public let source: RepSource
    public let elapsed: Double
    public let confidence: Double
    public init(id: UUID = UUID(), source: RepSource, elapsed: Double, confidence: Double) {
        self.id = id; self.source = source; self.elapsed = elapsed; self.confidence = confidence
    }
}
/// One active set. Only the designated primary sensor counts; the other may
/// supply diagnostics. Hybrid fusion is deliberately not implemented yet.
public struct SetCounter: Sendable {
    public private(set) var count = 0
    public private(set) var active = false
    private var seen = Set<UUID>()
    private var lastElapsed: Double?
    public let primary: RepSource
    public init(primary: RepSource) { self.primary = primary }
    public mutating func start() {
        count = 0; seen.removeAll(); lastElapsed = nil; active = true
    }
    @discardableResult public mutating func observe(_ candidate: RepCandidate) -> Bool {
        guard active, candidate.source == primary, candidate.elapsed.isFinite,
              candidate.elapsed >= 0, candidate.confidence.isFinite,
              (0.8...1.0).contains(candidate.confidence),
              !seen.contains(candidate.id),
              lastElapsed.map({ candidate.elapsed - $0 >= 0.3 }) ?? true else { return false }
        seen.insert(candidate.id); lastElapsed = candidate.elapsed; count += 1
        return true
    }
    public mutating func correct(to value: Int) {
        guard active, value >= 0 else { return }; count = value
    }
    @discardableResult public mutating func finish() -> Int { active = false; return count }
}
