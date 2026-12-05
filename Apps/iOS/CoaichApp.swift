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
    @State private var camera = false
    @State private var cameraToken = UUID()
    var body: some View {
        NavigationStack {
            List {
                Section("Current workout") {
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
                    if ["squat", "pushup"].contains(exerciseID) && archive.current.endedAt == nil {
                        Toggle("Experimental camera counting", isOn: $camera)
                            .onChange(of: camera) { _, _ in cameraToken = UUID() }
                        if camera {
                            let token = cameraToken
                            PoseCamera(exerciseID: exerciseID) {
                                guard camera, cameraToken == token else { return }
                                reps = min(1000, reps + 1)
                            }.id(token).frame(height: 260)
                        }
                    }
                    Button("Save set") { saveSet() }.disabled(!ready || archive.current.endedAt != nil || (archive.plan != nil && archive.nextSet == nil))
                    if let until = archive.restUntil {
                        TimelineView(.periodic(from: .now, by: 1)) { tick in
                            Text("Rest: \(max(0, Int(ceil(until.timeIntervalSince(tick.date))))) s")
                        }
                    }
                    Button("Finish workout") {
                        var next = archive
                        if next.finish(), commit(next) { stopCamera() }
                    }.disabled(!ready || archive.current.sets.isEmpty || archive.current.endedAt != nil)
                    Button("New workout") {
                        var next = archive
                        if next.startNew(), commit(next) { stopCamera(); reps = 0; resistance = "" }
                    }.disabled(!ready || archive.current.endedAt == nil)
                }.disabled(!ready)
                Section("Recorded sets") {
                    ForEach(archive.current.sets) { set in
                        Text("\(Catalog.exercises.first(where: { $0.id == set.exerciseID })?.name ?? set.exerciseID) · \(set.reps) reps")
                    }
                }
                Section("Private workout history") {
                    ForEach(archive.history.reversed()) { session in
                        NavigationLink {
                            List(session.sets) { set in
                                VStack(alignment: .leading) {
                                    Text(set.exerciseID)
                                    Text("\(set.reps) reps · \(set.resistanceKg.map { String($0) + " kg" } ?? "no resistance logged")").foregroundStyle(.secondary)
                                }
                            }.navigationTitle("Workout details")
                        } label: {
                            VStack(alignment: .leading) {
                                Text(session.startedAt, style: .date)
                                Text("\(session.sets.count) sets").foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                Section("Coach exchange") {
                    Button("Export workout archive") { showExport = true }.disabled(!ready)
                    Button("Preview coach plan") { showImport = true }.disabled(!ready)
                    if let plan = importedPlan {
                        Text(plan.name).bold()
                        ForEach(Array(plan.sets.enumerated()), id: \.offset) { _, set in Text("\(set.exerciseID): \(set.reps) reps") }
                        Button("Apply plan to empty workout") {
                            var next = archive
                            guard next.apply(plan) else { error = "Finish your current workout first."; return }
                            if commit(next) { stopCamera(); reps = 0; importedPlan = nil; selectNext() }
                        }.disabled(!archive.current.sets.isEmpty || archive.current.endedAt != nil)
                    }
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }.navigationTitle("Coaich")
        }
        .task { restore() }
        .fileExporter(isPresented: $showExport, document: JSONDocument(data: (try? JSONEncoder().encode(archive)) ?? Data()), contentType: .json, defaultFilename: "coaich-archive") { result in
            if case .failure(let failure) = result { error = failure.localizedDescription }
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: [.json]) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                let plan = try JSONDecoder().decode(CoachPlan.self, from: Data(contentsOf: url))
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
        if commit(next) { stopCamera(); reps = 0; selectNext() }
    }
}
struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
