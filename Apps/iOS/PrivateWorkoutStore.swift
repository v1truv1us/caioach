import Foundation
import SwiftData
import WorkoutCore

@Model final class WorkoutArchiveRecord {
    @Attribute(.unique) var key: String
    var payload: Data
    init(key: String = "local-v1", payload: Data) { self.key = key; self.payload = payload }
}
@MainActor enum PrivateWorkoutStore {
    static func makeContainer() throws -> ModelContainer {
        let schema = Schema([WorkoutArchiveRecord.self])
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [config])
    }
    static func load(_ context: ModelContext) throws -> WorkoutArchive? {
        guard let record = try context.fetch(FetchDescriptor<WorkoutArchiveRecord>()).first else { return nil }
        let archive = try JSONDecoder().decode(WorkoutArchive.self, from: record.payload)
        guard archive.isValid() else { throw CocoaError(.fileReadCorruptFile) }
        return archive
    }
    static func save(_ archive: WorkoutArchive, context: ModelContext) throws {
        guard archive.isValid() else { throw CocoaError(.fileWriteUnknown) }
        let bytes = try JSONEncoder().encode(archive)
        do {
            if let record = try context.fetch(FetchDescriptor<WorkoutArchiveRecord>()).first {
                record.payload = bytes
            } else { context.insert(WorkoutArchiveRecord(payload: bytes)) }
            try context.save()
        } catch { context.rollback(); throw error }
    }
}
