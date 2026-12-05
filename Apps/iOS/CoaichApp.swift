import SwiftUI
import SwiftData
import WorkoutCore
import UniformTypeIdentifiers

@main struct CoaichApp: App {
    @State private var container: ModelContainer?
    @State private var failure = ""
    var body: some Scene {
        WindowGroup {
            Group {
                if let container { WorkoutView().modelContainer(container) }
                else if !failure.isEmpty { ContentUnavailableView("Storage unavailable", systemImage: "externaldrive.badge.exclamationmark", description: Text(failure)) }
                else { ProgressView("Opening private workout store") }
            }.task {
                guard container == nil, failure.isEmpty else { return }
                do { container = try PrivateWorkoutStore.makeContainer() }
                catch { failure = error.localizedDescription }
            }
        }
    }
}
struct WorkoutView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("session-v1") private var legacy = Data()
    @State private var archive = WorkoutArchive()
    @State private var exerciseID = "squat"
    @State private var reps = 0
    @State private var resistance = ""
    @State private var error = ""
    @State private var ready = false
    @State private var showExport = false
    @State private var showImport = false
    @State private var importedPlan: CoachPlan?
    @StateObject private var watchLink = WatchLink()
    @StateObject private var healthWriter = HealthWorkoutWriter()
    @State private var pendingHistory: [WorkoutSession]?
    @State private var importHistory = false
    @State private var deleteID: UUID?
    @State private var showDelete = false
    @State private var eraseAll = false
    @State private var camera = false
    @State private var cameraToken = UUID()
    var body: some View {
        NavigationStack {
            List {
                Section("Current workout") {
                    if archive.current.sets.isEmpty && archive.explicitlyStarted != true && archive.current.endedAt == nil {
                        Button("Begin workout") {
                            var next = archive
                            if next.begin(), commit(next) { reps = 0 }
                        }
                    }
                    if let plan = archive.plan {
                        Text(plan.name).bold()
                        if let next = archive.nextSet { Text("Target: \(next.reps) reps · \(next.restSeconds)s rest") }
                        else { Text("All prescribed sets recorded") }
                    }
                    Picker("Exercise", selection: $exerciseID) {
                        ForEach(Catalog.exercises.filter { $0.kind == .repetitions }) { Text($0.name).tag($0.id) }
                    }.disabled(!ready || camera || archive.current.endedAt != nil || archive.plan != nil)
                    Text("\(reps) repetitions").font(.largeTitle.monospacedDigit())
                    Stepper("Correct repetitions", value: $reps, in: 0...1000)
                    TextField("Resistance (kg, optional)", text: $resistance).keyboardType(.decimalPad)
                    if ["squat", "pushup"].contains(exerciseID) && archive.current.endedAt == nil && (archive.explicitlyStarted == true || !archive.current.sets.isEmpty) {
                        Toggle("Experimental camera counting", isOn: $camera)
                            .onChange(of: camera) { _, on in cameraToken = UUID(); if on { watchLink.clear() } }
                        if camera {
                            let token = cameraToken
                            PoseCamera(exerciseID: exerciseID) {
                                guard camera, cameraToken == token else { return }
                                reps = min(1000, reps + 1)
                            }.id(token).frame(height: 260)
                        }
                    }
                    if archive.current.endedAt == nil && (archive.explicitlyStarted == true || !archive.current.sets.isEmpty) && (archive.plan == nil || archive.nextSet != nil) {
                        Button("Send set to Apple Watch") { stopCamera(); watchLink.send(exerciseID: exerciseID) }
                        Text(watchLink.status).font(.caption)
                        if let result = watchLink.result, watchLink.request?.exerciseID == exerciseID {
                            Button("Use watch count: \(result.reps)") {
                                if let count = watchLink.accept() { stopCamera(); reps = count }
                            }
                        }
                    }
                    Button("Save set") { saveSet() }.disabled(!ready || archive.current.endedAt != nil || (archive.explicitlyStarted != true && archive.current.sets.isEmpty) || (archive.plan != nil && archive.nextSet == nil))
                    if let until = archive.restUntil {
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            Text("Rest: \(max(0, Int(ceil(until.timeIntervalSince(tick.date))))) s")
                        }
                    }
                    Button("Finish workout") {
                        var next = archive
                        if next.finish(), commit(next) { stopCamera(); watchLink.clear() }
                    }.disabled(!ready || archive.current.sets.isEmpty || archive.current.endedAt != nil)
                    Button("New workout") {
                        var next = archive
                        if next.startNew(), commit(next) { stopCamera(); watchLink.clear(); reps = 0; resistance = "" }
                    }.disabled(!ready || archive.current.endedAt == nil)
                    if archive.current.endedAt != nil && archive.explicitlyStarted == true {
                        Text("Only save if you did not already record this workout in another app.")
                            .font(.caption)
                        Button("Save strength workout to Apple Health") {
                            let session = archive.current
                            Task { await healthWriter.save(session) }
                        }.disabled(healthWriter.busy)
                        Text(healthWriter.status).font(.caption)
                    }
                }.disabled(!ready)
                Section("Recorded sets") {
                    ForEach(archive.current.sets) { set in
                        Text("\(Catalog.exercises.first(where: { $0.id == set.exerciseID })?.name ?? set.exerciseID) · \(set.displayDose)")
                    }
                }
                Section("Private workout history") {
                    ForEach(archive.history.reversed()) { session in
                        NavigationLink {
                            List(session.sets) { set in
                                VStack(alignment: .leading) {
                                    Text(set.exerciseID)
                                    Text("\(set.displayDose) · \(set.resistanceKg.map { String($0) + " kg" } ?? "no resistance logged")").foregroundStyle(.secondary)
                                }
                            }.navigationTitle("Workout details")
                        } label: {
                            VStack(alignment: .leading) {
                                Text(session.startedAt, style: .date)
                                Text("\(session.sets.count) sets").foregroundStyle(.secondary)
                                if let minutes = session.legacyCardioMinutes { Text("\(minutes, specifier: "%.1f") min legacy cardio") }
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { deleteID = session.id; showDelete = true }
                        }
                    }
                    Button("Import workout history") { importHistory = true; showImport = true }.disabled(!ready)
                    if let pending = pendingHistory {
                        Text("Preview: \(pending.count) completed sessions")
                        Button("Merge completed sessions") {
                            var next = archive
                            let count = next.mergeCompleted(pending)
                            if commit(next) { pendingHistory = nil; error = "Imported \(count) new sessions; existing IDs unchanged." }
                        }
                        Button("Cancel import") { pendingHistory = nil }
                    }
                    Button("Erase local workout archive", role: .destructive) { eraseAll = true }.disabled(!ready)
                }
                Section("Coach exchange") {
                    Button("Export workout archive") { showExport = true }.disabled(!ready)
                    Button("Preview coach plan") { importHistory = false; showImport = true }.disabled(!ready)
                    if let plan = importedPlan {
                        Text(plan.name).bold()
                        ForEach(Array(plan.sets.enumerated()), id: \.offset) { _, set in Text("\(set.exerciseID): \(set.reps) reps") }
                        Button("Apply plan to empty workout") {
                            var next = archive
                            guard next.apply(plan) else { error = "Finish your current workout first."; return }
                            if commit(next) { stopCamera(); watchLink.clear(); reps = 0; importedPlan = nil; selectNext() }
                        }.disabled(!archive.current.sets.isEmpty || archive.current.endedAt != nil)
                    }
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }.navigationTitle("Coaich")
        }
        .task { restore() }
        .onChange(of: exerciseID) { _, _ in watchLink.clear() }
        .confirmationDialog("Delete this archived workout?", isPresented: $showDelete, titleVisibility: .visible) {
            Button("Delete workout", role: .destructive) {
                if let id = deleteID { var next = archive; next.deleteArchived(id: id); _ = commit(next) }
                deleteID = nil
            }
        }
        .confirmationDialog("Erase all local workout records? This does not delete Apple Health records or exported files.", isPresented: $eraseAll, titleVisibility: .visible) {
            Button("Erase all local workouts", role: .destructive) {
                if commit(WorkoutArchive()) { stopCamera(); watchLink.clear(); reps = 0; resistance = ""; legacy = Data(); importedPlan = nil; pendingHistory = nil }
            }
        }
        .fileExporter(isPresented: $showExport, document: JSONDocument(data: (try? JSONEncoder().encode(archive)) ?? Data()), contentType: .json, defaultFilename: "coaich-archive") { result in
            if case .failure(let failure) = result { error = failure.localizedDescription }
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
                guard size <= 25_000_000 else { error = "Import exceeds 25 MB."; return }
                let bytes = try Data(contentsOf: url)
                guard bytes.count <= 25_000_000 else { error = "Import exceeds 25 MB."; return }
                if importHistory {
                    if let backup = try? JSONDecoder().decode(WorkoutArchive.self, from: bytes) {
                        guard backup.isValid() else { error = "Invalid archive."; return }
                        pendingHistory = backup.allSessions.filter { $0.endedAt != nil }
                    } else { pendingHistory = try LegacyImport.decode(bytes) }
                    error = ""; return
                }
                let plan = try JSONDecoder().decode(CoachPlan.self, from: bytes)
                guard plan.validate() else { error = "Unsupported or invalid plan."; return }
                importedPlan = plan; error = ""
            } catch { self.error = error.localizedDescription }
        }
    }
    private func restore() {
        guard !ready else { return }
        do {
            if let stored = try PrivateWorkoutStore.load(context) { archive = stored }
            else if !legacy.isEmpty {
                let old = try JSONDecoder().decode(WorkoutSession.self, from: legacy)
                let migrated = WorkoutArchive(current: old)
                try PrivateWorkoutStore.save(migrated, context: context)
                archive = migrated; legacy = Data()
            } else { try PrivateWorkoutStore.save(archive, context: context) }
            selectNext(); ready = true
        } catch { self.error = "Could not restore private workouts: " + error.localizedDescription }
    }
    private func commit(_ candidate: WorkoutArchive) -> Bool {
        do { try PrivateWorkoutStore.save(candidate, context: context); archive = candidate; error = ""; return true }
        catch { self.error = "Workout not saved: " + error.localizedDescription; return false }
    }
    private func selectNext() { if let next = archive.nextSet { exerciseID = next.exerciseID } }
    private func stopCamera() { camera = false; cameraToken = UUID() }
    private func saveSet() {
        let kg = resistance.isEmpty ? nil : Double(resistance)
        guard resistance.isEmpty || kg != nil else { error = "Enter a valid resistance."; return }
        var next = archive
        guard next.record(.init(exerciseID: exerciseID, reps: reps, resistanceKg: kg)) else { error = "Invalid set or plan mismatch."; return }
        if commit(next) { stopCamera(); watchLink.clear(); reps = 0; selectNext() }
    }
}
struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
