import Foundation

public struct WatchSetRequest: Codable, Equatable, Sendable {
    public let id: UUID
    public let exerciseID: String
    public init(id: UUID = UUID(), exerciseID: String) {
        self.id = id; self.exerciseID = exerciseID
    }
}
public struct WatchSetResult: Codable, Equatable, Sendable {
    public let requestID: UUID
    public let reps: Int
    public let eventTimes: [Date]?
    public init(requestID: UUID, reps: Int, eventTimes: [Date]? = nil) {
        self.requestID = requestID; self.reps = reps; self.eventTimes = eventTimes
    }
    public func matches(_ request: WatchSetRequest) -> Bool {
        requestID == request.id && (0...1000).contains(reps) &&
        (eventTimes.map { $0.count <= 1000 && $0.allSatisfy { $0.timeIntervalSinceReferenceDate.isFinite } } ?? true)
    }
}
