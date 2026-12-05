import Foundation

public enum PoseJointFamily: String, Codable, Sendable { case knee, hip, elbow }
public enum PosePosture: Equatable, Sendable { case any, upright, horizontal }
public struct PoseProfile: Sendable {
    public let family: PoseJointFamily
    public let high: Double
    public let low: Double
    public let inverted: Bool
    public let posture: PosePosture
    public static func forExercise(_ id: String) -> PoseProfile? {
        switch id {
        case "squat", "goblet-squat", "back-squat", "front-squat", "lunge", "split-squat":
            return .init(family: .knee, high: 155, low: 105, inverted: false, posture: .upright)
        case "pushup":
            return .init(family: .elbow, high: 155, low: 105, inverted: false, posture: .horizontal)
        case "curl", "hammer-curl", "cable-curl":
            return .init(family: .elbow, high: 150, low: 90, inverted: false, posture: .upright)
        case "deadlift", "romanian-deadlift":
            return .init(family: .hip, high: 155, low: 115, inverted: false, posture: .any)
        default: return nil
        }
    }
    public func signal(angle: Double, torsoFromVertical: Double?) -> Double? {
        guard angle.isFinite, (0...180).contains(angle) else { return nil }
        if posture != .any {
            guard let torso = torsoFromVertical, torso.isFinite else { return nil }
            if posture == .upright && torso > 70 { return nil }
            if posture == .horizontal && torso < 55 { return nil }
        }
        return inverted ? 180 - angle : angle
    }
}
/// A deliberately conservative detector: require a stable start, a minimum
/// descent and ascent, and a complete return. Gaps abandon partial reps.
public struct PoseRepCounter: Sendable {
    private enum Phase: Sendable { case waiting, armed, descending, bottom }
    private var phase: Phase = .waiting
    private var startHigh: Double?
    private var leftHigh: Double?
    private var bottom: Double?
    private var last: Double?
    private let profile: PoseProfile
    public init(profile: PoseProfile) { self.profile = profile }
    public mutating func reset() {
        phase = .waiting; startHigh = nil; leftHigh = nil; bottom = nil; last = nil
    }
    public mutating func ingest(angle: Double?, torso: Double?, at time: Double) -> Bool {
        guard let angle, let signal = profile.signal(angle: angle, torsoFromVertical: torso),
              time.isFinite, last.map({ time > $0 }) ?? true else { reset(); return false }
        if let last, time - last > 0.5 { reset() }
        last = time
        switch phase {
        case .waiting:
            if signal >= profile.high {
                if startHigh == nil { startHigh = time }
                if let startHigh, time - startHigh >= 0.2 { phase = .armed }
            } else { startHigh = nil }
        case .armed:
            if signal < profile.high - 5 { leftHigh = time; phase = .descending }
        case .descending:
            if signal >= profile.high { phase = .armed; leftHigh = nil }
            else if signal <= profile.low {
                guard let leftHigh, time - leftHigh >= 0.15 else { reset(); return false }
                bottom = time; phase = .bottom
            }
        case .bottom:
            if signal >= profile.high {
                let valid = bottom.map { time - $0 >= 0.2 } ?? false
                phase = .armed; leftHigh = nil; bottom = nil
                return valid
            }
        }
        return false
    }
}
