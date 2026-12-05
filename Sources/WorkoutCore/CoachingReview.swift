import Foundation

public struct CoachingReview: Codable, Equatable, Sendable {
    public let sessionID: UUID
    public let setID: UUID?
    public let feedback: String
    public let savedAt: Date

    public init(sessionID: UUID, setID: UUID?, feedback: String, savedAt: Date = Date()) {
        self.sessionID = sessionID
        self.setID = setID
        self.feedback = feedback
        self.savedAt = savedAt
    }

    public var isValid: Bool {
        !feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && feedback.utf8.count <= 32_000
    }
}

public enum CoachingPrompt {
    public static func make(sets: [CompletedSet], exerciseHint: String?, question: String, pounds: Bool) -> String {
        let context = sets.map { set in
            let name = Catalog.exercises.first { $0.id == set.exerciseID }?.name ?? "Imported movement"
            var pieces = [name, set.displayDose]
            if let kg = set.resistanceKg {
                pieces.append(pounds ? String(format: "%.1f lb", kg / 0.45359237) : String(format: "%.1f kg", kg))
            }
            if let side = set.side, side != .both { pieces.append(side.rawValue + " side") }
            return "• " + pieces.joined(separator: " · ")
        }.joined(separator: "\n")
        let cleanQuestion = String(question.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1000))
        let hint = exerciseHint.map { "Movement selected in Coaich: \($0)\n" } ?? ""
        let logged = context.isEmpty ? "No completed sets selected." : context
        return """
        Review this exercise technique as general coaching feedback, not a diagnosis. Use only the workout context and the video or still frames I attach. Say what is visible, what the angle or sampling prevents you from assessing, and do not infer tempo, pain, or joint motion between stills. If there is no media, review the written context and ask for an appropriate recording angle rather than claiming to have assessed form. Give at most two cues, a setup check for the next set, and timestamps only when supported by the media.

        \(hint)Logged context:
        \(logged)

        My question: \(cleanQuestion.isEmpty ? "What should I focus on next set?" : cleanQuestion)
        """
    }
}
