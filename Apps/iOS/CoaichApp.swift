import SwiftUI
import WorkoutCore
import UniformTypeIdentifiers

@main struct CoaichApp: App {
    var body: some Scene { WindowGroup { WorkoutView() } }
}
struct WorkoutView: View {
    @AppStorage("session-v1") private var saved = Data()
    @State private var session = WorkoutSession()
    @State private var exerciseID = "squat"
    @State private var reps = 0
    @State private var resistance = ""
    @State private var error = ""
    @State private var ready = false
    @State private var showExport = false
    @State private var showImport = false
    @State private var importedPlan: CoachPlan?
    @State private var restUntil: Date?
    @State private var camera = false
    var body: some View {
        NavigationStack {
            List {
                Section("Current workout") {
                    Picker("Exercise", selection: $exerciseID) {
                        ForEach(Catalog.exercises.filter { $0.kind == .repetitions }) { Text($0.name).tag($0.id) }
                    }.disabled(camera || session.endedAt != nil)
                    Text("\(reps) repetitions").font(.largeTitle.monospacedDigit())
                    Stepper("Correct repetitions", value: $reps, in: 0...1000)
                    TextField("Resistance (kg, optional)", text: $resistance).keyboardType(.decimalPad)
                    if ["squat", "pushup"].contains(exerciseID) {
                        Toggle("Experimental camera counting", isOn: $camera)
                        if camera {
                            PoseCamera(exerciseID: exerciseID) { reps = min(1000, reps + 1) }
                                .frame(height: 260)
                        }
                    }
                    Button("Save set") { saveSet() }.disabled(!ready || session.endedAt != nil)
                    if let restUntil { TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text("Rest: \(max(0, Int(ceil(restUntil.timeIntervalSince(context.date))))) s")
                    } }
                    Button("Finish workout") { camera = false; session.endedAt = Date(); persist() }
                        .disabled(!ready || session.sets.isEmpty || session.endedAt != nil)
                    Button("New workout") { session = WorkoutSession(); reps = 0; persist() }
                        .disabled(!ready || session.endedAt == nil)
                }
                Section("Recorded sets") {
                    ForEach(session.sets) { set in
                        Text("\(Catalog.exercises.first(where: { $0.id == set.exerciseID })?.name ?? set.exerciseID) · \(set.reps) reps")
                    }
                }
                Section("Coach exchange") {
                    Button("Export current workout") { showExport = true }.disabled(!ready)
                    Button("Preview coach plan") { showImport = true }
                    if let plan = importedPlan {
                        Text(plan.name).bold()
                        ForEach(Array(plan.sets.enumerated()), id: \.offset) { _, set in
                            Text("\(set.exerciseID): \(set.reps) reps")
                        }
                        Text("Preview only — automatic execution is not implemented.")
                    }
                }
                if !error.isEmpty { Text(error).foregroundStyle(.red) }
            }.navigationTitle("Coaich")
        }
        .task {
            guard !ready else { return }
            if !saved.isEmpty {
                do { session = try JSONDecoder().decode(WorkoutSession.self, from: saved) }
                catch { self.error = "Saved workout could not be restored. Export or recover it before starting."; return }
            }
            ready = true
        }
        .fileExporter(isPresented: $showExport, document: JSONDocument(data: (try? JSONEncoder().encode(session)) ?? Data()), contentType: .json, defaultFilename: "coaich-workout") { result in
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
    private func persist() {
        do { saved = try JSONEncoder().encode(session) } catch { self.error = error.localizedDescription }
    }
    private func saveSet() {
        let kg = resistance.isEmpty ? nil : Double(resistance)
        guard resistance.isEmpty || kg != nil else { error = "Enter a valid resistance."; return }
        guard session.append(.init(exerciseID: exerciseID, reps: reps, resistanceKg: kg)) else { error = "Invalid set."; return }
        camera = false; reps = 0; restUntil = Date().addingTimeInterval(60); persist()
    }
}
struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
