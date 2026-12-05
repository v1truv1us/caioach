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
    public init(requestID: UUID, reps: Int) { self.requestID = requestID; self.reps = reps }
    public func matches(_ request: WatchSetRequest) -> Bool {
        requestID == request.id && (0...1000).contains(reps)
    }
}
