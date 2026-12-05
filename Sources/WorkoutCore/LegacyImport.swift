import Foundation

public enum LegacyImport {
    private struct Session: Decodable {
        let id: UUID
        let schema: Int
        let startedAt: String
        let endedAt: String
        let items: [Item]
        let cardio: Cardio?
    }
    private struct Cardio: Decodable { let minutes: Double }
    private struct Item: Decodable {
        let movementId: String
        let prescribed: Prescribed
        let sets: [LoggedSet]
    }
    private struct Prescribed: Decodable { let dose: Dose }
    private struct Dose: Decodable { let kind: String; let perSide: Bool? }
    private struct LoggedSet: Decodable { let reps: Int; let loadKg: Double?; let checkedAt: String? }
    public enum ImportError: Error { case invalidSession, invalidSet, unsupportedSchema }
    private static func date(_ text: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let result = f.date(from: text) { return result }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: text)
    }
    /// Accepts a single SessionV2 or an array. Does not read a live SQLite database.
    public static func decode(_ data: Data) throws -> [WorkoutSession] {
        let decoder = JSONDecoder()
        let records: [Session]
        if let array = try? decoder.decode([Session].self, from: data) { records = array }
        else { records = [try decoder.decode(Session.self, from: data)] }
        let raw = try JSONSerialization.jsonObject(with: data)
        let originals = (raw as? [[String: Any]]) ?? (raw as? [String: Any]).map { [$0] } ?? []
        guard originals.count == records.count else { throw ImportError.invalidSession }
        return try records.enumerated().map { index, old in
            guard old.schema == 2 else { throw ImportError.unsupportedSchema }
            guard let start = date(old.startedAt), let end = date(old.endedAt), end >= start,
                  old.cardio.map({ $0.minutes.isFinite && $0.minutes >= 0 }) ?? true else { throw ImportError.invalidSession }
            var session = WorkoutSession()
            session.id = old.id; session.startedAt = start
            session.legacyCardioMinutes = old.cardio?.minutes
            for item in old.items {
                let dose = item.prescribed.dose
                guard ["reps", "time", "distance"].contains(dose.kind) else { throw ImportError.invalidSet }
                for row in item.sets {
                    guard let stamp = row.checkedAt else { continue }
                    guard let checked = date(stamp), row.reps >= 0 else { throw ImportError.invalidSet }
                    var set = CompletedSet(exerciseID: item.movementId, reps: dose.kind == "reps" ? row.reps : 0, resistanceKg: row.loadKg, completedAt: checked)
                    set.legacyDose = LegacyDose(kind: dose.kind, value: row.reps, perSide: dose.perSide ?? false)
                    guard session.append(set) else { throw ImportError.invalidSet }
                }
            }
            session.legacySourceJSON = try JSONSerialization.data(withJSONObject: originals[index], options: [.sortedKeys])
            session.endedAt = end
            return session
        }
    }
}
