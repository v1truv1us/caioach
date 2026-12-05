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
private struct Draft: Codable, Equatable {
    var sessionID: UUID
    var completedSets: Int
    var exerciseID: String
    var reps: Int
    var resistance: String
    var measurement: String
    var side: SetSide
    var timerStart: Date?
}

@MainActor struct WorkoutView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("session-v1") private var legacy = Data()
    @AppStorage("draft-v1") private var draftData = Data()
    @AppStorage("resistance-pounds") private var pounds = true
    @AppStorage("training-profile-v1") private var profileData = Data()
    @State private var archive = WorkoutArchive()
    @State private var exerciseID = "squat"
    @State private var reps = 0
    @State private var resistance = ""
    @State private var measurement = ""
    @State private var side = SetSide.both
    @State private var timerStart: Date?
    @State private var message = ""
    @State private var ready = false
    @State private var showExport = false
    @State private var showImport = false
    @State private var importedPlan: CoachPlan?
    @StateObject private var watchLink = WatchLink()
    @StateObject private var healthWriter = HealthWorkoutWriter()
    @State private var pendingHistory: [WorkoutSession]?
    @State private var pendingBackup: WorkoutArchive?
    @State private var importHistory = false
    @State private var deleteID: UUID?
    @State private var showDelete = false
    @State private var eraseAll = false
    @State private var showRestore = false
    @State private var cameraEvents: [Date] = []
    @State private var exportCoachResults = false
    @State private var camera = false
    @State private var cameraToken = UUID()
    @State private var coachingTarget: FormCoachingTarget?
    @State private var showWorkoutPreview = false
    @State private var workoutChoice: WorkoutChoice = .starter
    @State private var trainingEffort: TrainingEffort?
    @State private var savedSetCue: String?

    private var exercise: Exercise { Catalog.exercises.first { $0.id == exerciseID } ?? Catalog.exercises[0] }
    private var started: Bool { archive.explicitlyStarted == true || !archive.current.sets.isEmpty }
    private var trainingProfile: TrainingProfile? {
        try? JSONDecoder().decode(TrainingProfile.self, from: profileData)
    }

    private var preparedPlan: CoachPlan? {
        if let imported = archive.plan { return imported }
        switch workoutChoice {
        case .starter: return WorkoutGuidance.starterPlan
        case .quick: return nil
        case .adaptive:
            return trainingProfile.map { AdaptiveTraining.makePlan(profile: $0, sessions: archive.allSessions) }
        }
    }

    private func saveTrainingProfile(_ profile: TrainingProfile?) {
        if let profile, let encoded = try? JSONEncoder().encode(profile) {
            profileData = encoded
        } else {
            profileData = Data()
            if workoutChoice == .adaptive { workoutChoice = .starter }
        }
    }
    private var activeGuidance: WorkoutRecommendation {
        WorkoutGuidance.recommendation(
            for: archive.nextSet, exercise: exercise, sessions: archive.history, current: archive.current
        )
    }
    private var canRecord: Bool {
        ready && started && archive.current.endedAt == nil && (archive.plan == nil || archive.nextSet != nil)
    }
    private var draft: Draft {
        .init(sessionID: archive.current.id, completedSets: archive.current.sets.count, exerciseID: exerciseID, reps: reps, resistance: resistance, measurement: measurement, side: side, timerStart: timerStart)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !started && archive.current.endedAt == nil {
                        dashboard
                    } else {
                        workoutSection
                        recordedSection
                    }
                    if !message.isEmpty {
                        TrainingPanel { Text(message).font(.callout) }
                    }
                }
                .frame(maxWidth: 580)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(TrainingStyle.canvas.ignoresSafeArea())
            .navigationTitle("Coaich")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if started || archive.current.endedAt != nil {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        NavigationLink {
                            workoutReview(for: archive.current, plan: archive.plan)
                        } label: {
                            Label("Review workout", systemImage: "list.bullet.rectangle")
                        }
                        .accessibilityIdentifier("reviewWorkout")
                        NavigationLink {
                            List { historySection; coachingSection }
                                .navigationTitle("Training tools")
                        } label: {
                            Label("Training tools", systemImage: "ellipsis.circle")
                        }
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(TrainingStyle.mint)
        .task { restore() }
        .onChange(of: draft) { _, value in
            guard ready else { return }
            if canRecord { draftData = (try? JSONEncoder().encode(value)) ?? draftData }
            else { draftData = Data() }
        }
        .onChange(of: exerciseID) { _, _ in watchLink.clear(); cameraEvents = [] }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { stopCamera() }
        }
        .confirmationDialog("Delete this archived workout?", isPresented: $showDelete, titleVisibility: .visible) {
            Button("Delete workout", role: .destructive) {
                if let id = deleteID { var next = archive; next.deleteArchived(id: id); _ = commit(next) }
                deleteID = nil
            }
        }
        .confirmationDialog("Erase all local workout records? Apple Health and exported files are not affected.", isPresented: $eraseAll, titleVisibility: .visible) {
            Button("Erase all local workouts", role: .destructive) {
                if commit(WorkoutArchive()) {
                    resetDraft(); legacy = Data(); importedPlan = nil; pendingHistory = nil; pendingBackup = nil
                }
            }
        }
        .confirmationDialog("Restore the entire backup into this empty archive?", isPresented: $showRestore, titleVisibility: .visible) {
            Button("Restore backup") {
                if let backup = pendingBackup, archive.isEmptyForRestore, commit(backup) {
                    resetDraft(); selectNext(); pendingBackup = nil; pendingHistory = nil
                }
            }
        }
        .fileExporter(isPresented: $showExport, document: JSONDocument(data: exportData), contentType: .json, defaultFilename: exportCoachResults ? "coaich-coach-results" : "coaich-archive") { result in
            if case .failure(let failure) = result { message = failure.localizedDescription }
        }
        .fileImporter(isPresented: $showImport, allowedContentTypes: [.json], onCompletion: readImport)
        .sheet(isPresented: $showWorkoutPreview) {
            WorkoutPreviewView(
                plan: preparedPlan, sessions: archive.history, current: archive.current,
                pounds: pounds, allowsWorkoutChoice: archive.plan == nil, choice: $workoutChoice,
                exerciseID: $exerciseID, profile: trainingProfile,
                weeklyCompleted: AdaptiveTraining.weeklyCompleted(sessions: archive.allSessions),
                onSaveProfile: saveTrainingProfile, start: beginPreparedWorkout
            )
        }
        .sheet(item: $coachingTarget) { target in
            let sessionID = target.session.id
            let setID = target.set?.id
            FormCoachingView(target: target, pounds: pounds,
                             feedback: archive.coachingReview(sessionID: sessionID, setID: setID)?.feedback ?? "") { feedback in
                var next = archive
                guard next.setCoachingReview(sessionID: sessionID, setID: setID, feedback: feedback) else { return false }
                return commit(next)
            }
        }
    }

    private func workoutReview(for session: WorkoutSession, plan: CoachPlan?) -> some View {
        WorkoutReviewView(session: session, plan: plan, pounds: pounds) { set in
            openCoaching(for: session, set: set)
        }
        .onAppear { stopCamera() }
    }

    private func openCoaching(for session: WorkoutSession, set: CompletedSet? = nil) {
        stopCamera()
        let hint = session.id == archive.current.id && session.endedAt == nil && set == nil ? exercise.name : nil
        coachingTarget = .init(session: session, set: set, exerciseHint: hint)
    }

    private var exportData: Data {
        let encoder = JSONEncoder()
        if exportCoachResults { return (try? encoder.encode(CoachResults(sessions: archive.allSessions))) ?? Data() }
        return (try? encoder.encode(archive)) ?? Data()
    }

    private var completedThisWeek: [WorkoutSession] {
        let today = Date()
        return archive.allSessions.filter { session in
            guard let end = session.endedAt else { return false }
            return end <= today && Calendar.current.isDate(end, equalTo: today, toGranularity: .weekOfYear)
        }
    }

    private var minutesThisWeek: String {
        let minutes = completedThisWeek.reduce(0.0) { total, session in
            guard let end = session.endedAt else { return total }
            return total + max(0, end.timeIntervalSince(session.startedAt)) / 60
        }
        return minutes.formatted(.number.precision(.fractionLength(0))) + " min"
    }

    private var dashboard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Ready to train?")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("trainingDashboard")

            TrainingPanel {
                TrainingEyebrow(title: "TODAY’S WORKOUT")
                Text(preparedPlan?.name ?? "Quick workout")
                    .font(.title2.bold())
                if let plan = preparedPlan {
                    let exercises = Set(plan.sets.map(\.exerciseID)).count
                    Text("\(exercises) exercises · \(plan.sets.count) sets")
                        .foregroundStyle(TrainingStyle.muted)
                } else {
                    Text("Choose a movement and log at your own pace.")
                        .foregroundStyle(TrainingStyle.muted)
                }
                ViewThatFits(in: .horizontal) {
                    HStack {
                        TrainingStatus(title: "Camera", icon: "camera")
                        TrainingStatus(title: "Watch", icon: "applewatch")
                    }
                    VStack(alignment: .leading) {
                        TrainingStatus(title: "Camera", icon: "camera")
                        TrainingStatus(title: "Watch", icon: "applewatch")
                    }
                }
                Button {
                    showWorkoutPreview = true
                } label: {
                    Label("Preview workout", systemImage: "list.bullet.rectangle")
                }
                .buttonStyle(TrainingPrimaryStyle())
                .disabled(!ready)
                .accessibilityIdentifier("previewWorkout")
            }

            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    TrainingMetric(value: completedThisWeek.count.formatted(), label: "Workouts this week")
                    TrainingMetric(value: minutesThisWeek, label: "Training time")
                }
                VStack(spacing: 12) {
                    TrainingMetric(value: completedThisWeek.count.formatted(), label: "Workouts this week")
                    TrainingMetric(value: minutesThisWeek, label: "Training time")
                }
            }

            TrainingPanel {
                Text("Training tools").font(.headline).accessibilityAddTraits(.isHeader)
                NavigationLink {
                    List { historySection }
                        .navigationTitle("Workout history")
                } label: {
                    Label("Workout history", systemImage: "clock.arrow.circlepath")
                }
                NavigationLink {
                    List { coachingSection }
                        .navigationTitle("Coach and backup")
                } label: {
                    Label("Coach plans and backup", systemImage: "tray.full")
                }
            }
        }
    }

    private func beginPreparedWorkout() {
        guard archive.plan != nil || workoutChoice != .adaptive || trainingProfile != nil else { return }
        var next = archive
        if next.plan == nil, let plan = preparedPlan, !next.apply(plan) { return }
        guard next.begin(), commit(next) else { return }
        selectNext()
        resetDraft()
        savedSetCue = nil
        showWorkoutPreview = false
    }

    private var workoutSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            if archive.current.endedAt != nil {
                TrainingPanel {
                    TrainingEyebrow(title: "WORKOUT COMPLETE")
                    Text("Workout saved").font(.title2.bold())
                    afterWorkoutRecap
                    NavigationLink {
                        workoutReview(for: archive.current, plan: archive.plan)
                    } label: {
                        Label("Review workout", systemImage: "list.bullet.rectangle")
                    }
                    formCoachingButton
                    if archive.explicitlyStarted == true { healthControls }
                    Button("New workout") {
                        var next = archive
                        if next.startNew(), commit(next) { resetDraft(); savedSetCue = nil }
                    }
                    .buttonStyle(TrainingPrimaryStyle())
                    .disabled(healthWriter.busy)
                }
            } else {
                activeSet
            }
        }
        .disabled(!ready)
    }

    @ViewBuilder private var afterWorkoutRecap: some View {
        if let profile = trainingProfile {
            let completed = AdaptiveTraining.weeklyCompleted(sessions: archive.allSessions)
            Text("\(completed) of \(profile.daysPerWeek) workouts this week")
                .font(.headline)
                .accessibilityIdentifier("weeklyWorkoutRecap")
            if completed >= profile.daysPerWeek {
                Text("Weekly goal met. Keep the next session at a pace you can recover from.")
                    .font(.subheadline).foregroundStyle(TrainingStyle.muted)
            } else {
                Text("Plan your next session for a day that gives you time to recover.")
                    .font(.subheadline).foregroundStyle(TrainingStyle.muted)
            }
        }
        if let last = archive.current.sets.last(where: {
            $0.durationSeconds == nil && $0.distanceMeters == nil && $0.plannedRepTarget != nil
        }), let target = last.plannedRepTarget,
           let movement = Catalog.exercises.first(where: { $0.id == last.exerciseID }),
           let next = AdaptiveTraining.nextStep(exercise: movement, targetReps: target, sessions: archive.allSessions) {
            VStack(alignment: .leading, spacing: 5) {
                Text("Next time: \(movement.name)").font(.headline)
                Text("Suggested target: \(next.targetReps) reps")
                    .accessibilityIdentifier("nextWorkoutTarget")
                Text(next.explanation).font(.subheadline).foregroundStyle(TrainingStyle.muted)
            }
        }
    }

    private var activeSet: some View {
        VStack(alignment: .leading, spacing: 14) {
            TrainingPanel {
                TrainingEyebrow(title: archive.plan?.name.uppercased() ?? "ACTIVE WORKOUT")
                Text(exercise.name)
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("activeExercise")
                if let plan = archive.plan, archive.nextSet != nil {
                    Text("Workout set \(archive.current.sets.count + 1) of \(plan.sets.count)")
                        .foregroundStyle(TrainingStyle.muted)
                } else if archive.plan != nil {
                    Text("All prescribed sets recorded").foregroundStyle(TrainingStyle.muted)
                } else {
                    Text("Set \(archive.current.sets.count + 1)")
                        .foregroundStyle(TrainingStyle.muted)
                }
                if canRecord {
                    TrainingStatus(
                        title: camera ? "Camera counting on" : "Manual logging",
                        icon: camera ? "camera.fill" : "hand.tap",
                        active: camera
                    )
                }
                if canRecord && exercise.kind == .repetitions {
                    TrainingRepCount(reps: reps, target: activeGuidance.targetReps)
                    cameraControls
                }
                if canRecord {
                    Label(activeGuidance.cue, systemImage: "lightbulb")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("activeCoachCue")
                }
                if archive.plan == nil {
                    Picker("Exercise", selection: $exerciseID) {
                        ForEach(Catalog.exercises) { Text($0.name).tag($0.id) }
                    }
                    .pickerStyle(.menu)
                    .disabled(camera || timerStart != nil)
                }
            }
            if let savedSetCue {
                TrainingPanel {
                    Label(savedSetCue, systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("savedSetCoachCue")
                }
            }
            if let until = archive.restUntil {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    let left = max(0, Int(ceil(until.timeIntervalSince(tick.date))))
                    if left > 0 {
                        TrainingPanel {
                            Label("Rest · \(left) s", systemImage: "timer")
                                .font(.headline.monospacedDigit())
                        }
                    }
                }
            }
            if canRecord {
                TrainingPanel {
                    measurementControls
                    coachingLoad
                    if exercise.kind == .repetitions {
                        Picker("How did this set feel?", selection: $trainingEffort) {
                            Text("Skip").tag(Optional<TrainingEffort>.none)
                            ForEach(TrainingEffort.allCases) { effort in
                                Text(effort.title).tag(Optional(effort))
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityIdentifier("trainingEffort")
                    }
                    Button {
                        saveSet()
                    } label: {
                        Label("Complete set", systemImage: "checkmark")
                    }
                    .buttonStyle(TrainingPrimaryStyle())
                    .accessibilityIdentifier("saveSet")
                }
                if exercise.kind == .repetitions {
                    TrainingPanel {
                        Text("Apple Watch").font(.headline)
                        watchControls
                    }
                }
            }
            if canRecord {
                inWorkoutCoach
            }
            formCoachingButton
            Button("Finish workout") {
                var next = archive
                if next.finish(), commit(next) { resetDraft() }
            }
            .buttonStyle(.bordered)
            .disabled(archive.current.sets.isEmpty)
            .accessibilityIdentifier("finishWorkout")
        }
    }

    @ViewBuilder private var coachingLoad: some View {
        if canRecord && exercise.kind == .repetitions {
            let guidance = activeGuidance
            if let kg = guidance.resistanceKg {
                Text("Suggested load: \(WorkoutGuidanceDisplay.load(kg, pounds: pounds))")
                    .font(.subheadline.weight(.semibold))
                if resistance.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button("Use suggestion") {
                        resistance = WorkoutGuidanceDisplay.input(kg, pounds: pounds)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("useLoadSuggestion")
                }
            } else {
                Text("No load suggestion").font(.subheadline)
            }
        }
    }

    private var inWorkoutCoach: some View {
        let guidance = activeGuidance
        return TrainingPanel {
            TrainingEyebrow(title: "ON-DEVICE COACH")
            if canRecord {
                Text(guidance.explanation).font(.caption).foregroundStyle(TrainingStyle.muted)
                if let previousReps = guidance.lastReps {
                    let previousLoad = guidance.lastResistanceKg.map {
                        " · " + WorkoutGuidanceDisplay.load($0, pounds: pounds)
                    } ?? ""
                    Text("Recent matching set: \(previousReps) reps\(previousLoad)")
                        .font(.caption)
                        .foregroundStyle(TrainingStyle.muted)
                }
            }
            Text("Uses local logs, not a live form assessment.")
                .font(.caption)
                .foregroundStyle(TrainingStyle.muted)
        }
        .accessibilityIdentifier("onDeviceCoach")
    }

    private var formCoachingButton: some View {
        Button {
            openCoaching(for: archive.current)
        } label: {
            Label("Form coaching", systemImage: "bubble.left.and.text.bubble.right")
        }
        .buttonStyle(.bordered)
        .accessibilityIdentifier("showFormCoaching")
    }

    @ViewBuilder private var measurementControls: some View {
        switch exercise.kind {
        case .repetitions:
            HStack(spacing: 12) {
                Button { reps = max(0, reps - 1) } label: {
                    Label("Remove rep", systemImage: "minus").frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("removeRep")
                Button { reps = min(1000, reps + 1) } label: {
                    Label("Add rep", systemImage: "plus").frame(maxWidth: .infinity, minHeight: 44)
                }
                .accessibilityIdentifier("addRep")
            }
            .buttonStyle(.bordered)
            Picker("Counting side", selection: $side) {
                ForEach(SetSide.allCases, id: \.self) { Text($0.rawValue.capitalized).tag($0) }
            }
            Toggle("Use pounds", isOn: $pounds).onChange(of: pounds) { _, newValue in
                if let value = Double(resistance), value.isFinite {
                    resistance = String(format: "%.3f", newValue ? value / 0.45359237 : value * 0.45359237)
                }
            }
            TextField(pounds ? "Resistance (lb, optional)" : "Resistance (kg, optional)", text: $resistance).keyboardType(.decimalPad)
        case .timed:
            TextField("Seconds", text: $measurement).keyboardType(.decimalPad)
            if let start = timerStart {
                TimelineView(.periodic(from: .now, by: 1)) { tick in
                    Text("\(max(0, Int(tick.date.timeIntervalSince(start)))) seconds").monospacedDigit()
                }
                Button("Stop timer") { stopTimer() }
            } else { Button("Start timer") { timerStart = Date(); measurement = "" } }
        case .distance:
            TextField("Distance (meters)", text: $measurement).keyboardType(.decimalPad)
        }
    }

    @ViewBuilder private var cameraControls: some View {
        if PoseProfile.forExercise(exerciseID) != nil {
            Toggle("Experimental camera counting", isOn: $camera)
                .onChange(of: camera) { _, _ in cameraToken = UUID() }
            if camera {
                let token = cameraToken
                PoseCamera(exerciseID: exerciseID) {
                    guard camera, cameraToken == token else { return }
                    if reps < 1000 { reps += 1; if cameraEvents.count < 1000 { cameraEvents.append(Date()) } }
                }.id(token).frame(height: 260)
            }
        }
    }

    @ViewBuilder private var watchControls: some View {
        Button("Send set to Apple Watch") { watchLink.send(exerciseID: exerciseID) }
        Text(watchLink.status).font(.caption)
        if let result = watchLink.result, watchLink.request?.exerciseID == exerciseID {
            Text("Phone: \(reps) · Watch: \(result.reps). Compare, never add.").font(.caption)
            if let times = result.eventTimes, !times.isEmpty, !cameraEvents.isEmpty {
                let agreement = SensorAgreement.compare(primary: cameraEvents, secondary: times)
                Text("Experimental timing agreement: \(agreement.matched) of \(agreement.primary) camera events").font(.caption)
            }
            Button("Use watch count: \(result.reps)") {
                if let count = watchLink.accept() { stopCamera(); reps = count }
            }
            Button("Keep phone count") { watchLink.clear() }
        }
    }

    @ViewBuilder private var healthControls: some View {
        if archive.wasSavedToHealth(archive.current.id) {
            Label("Saved to Apple Health", systemImage: "checkmark.circle")
        } else {
            Text("Do not export if you already recorded this workout using another app.").font(.caption)
            Button("Save workout to Apple Health") {
                let session = archive.current
                Task {
                    if await healthWriter.save(session) {
                        var next = archive
                        next.markSavedToHealth(session.id)
                        if !commit(next) { message = "Apple Health saved the workout, but the local receipt failed. Check Health before retrying." }
                    }
                }
            }.disabled(healthWriter.busy)
            Text(healthWriter.status).font(.caption)
        }
    }

    private var recordedSection: some View {
        TrainingPanel {
            Text("Recorded sets").font(.headline).accessibilityAddTraits(.isHeader)
            Text("\(archive.current.sets.count) recorded sets")
                .foregroundStyle(TrainingStyle.muted)
                .accessibilityIdentifier("recordedSetCount")
            ForEach(archive.current.sets) { set in SetRow(set: set, pounds: pounds) }
        }
    }

    private var historySection: some View {
        Section("Private workout history") {
            ForEach(archive.history.reversed()) { session in
                NavigationLink {
                    workoutReview(for: session, plan: nil)
                } label: {
                    VStack(alignment: .leading) {
                        Text(session.startedAt, style: .date)
                        Text("\(session.sets.count) sets").foregroundStyle(.secondary)
                    }
                }.swipeActions {
                    Button("Delete", role: .destructive) { deleteID = session.id; showDelete = true }
                }
            }
            Button("Import workout history or backup") { importHistory = true; showImport = true }.disabled(!ready || healthWriter.busy)
            if let pending = pendingHistory {
                Text("Preview: \(pending.count) completed sessions")
                Button("Merge completed sessions") {
                    var next = archive
                    let count = next.mergeCompleted(pending)
                    if commit(next) { pendingHistory = nil; pendingBackup = nil; message = "Imported \(count) new sessions; existing IDs unchanged." }
                }
                if pendingBackup != nil && archive.isEmptyForRestore {
                    Button("Restore full backup instead") { showRestore = true }
                }
                Button("Cancel import") { pendingHistory = nil; pendingBackup = nil }
            }
            Button("Erase local workout archive", role: .destructive) { eraseAll = true }.disabled(!ready || healthWriter.busy)
        }
    }

    private var coachingSection: some View {
        Section("Coach exchange") {
            Button("Export private backup") { exportCoachResults = false; showExport = true }.disabled(!ready)
            Button("Export training results for coach") { exportCoachResults = true; showExport = true }.disabled(!ready)
            Text("Coach export omits original legacy records and saved form feedback. Private backups include both. Share only with someone you trust.").font(.caption)
            Button("Preview coach plan") { importHistory = false; showImport = true }.disabled(!ready)
            if let plan = importedPlan {
                Text(plan.name).bold()
                ForEach(Array(plan.sets.enumerated()), id: \.offset) { _, set in
                    Text("\(set.exerciseID): \(set.reps) reps")
                }
                Button("Apply plan to empty workout") {
                    var next = archive
                    guard next.apply(plan) else { message = "Finish your current workout first."; return }
                    if commit(next) { resetDraft(); importedPlan = nil; selectNext() }
                }.disabled(!archive.current.sets.isEmpty || archive.current.endedAt != nil || started)
            }
        }
    }

    private func readImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard size <= 25_000_000 else { message = "Import exceeds 25 MB."; return }
            let bytes = try Data(contentsOf: url)
            guard bytes.count <= 25_000_000 else { message = "Import exceeds 25 MB."; return }
            if importHistory {
                if let backup = try? JSONDecoder().decode(WorkoutArchive.self, from: bytes) {
                    guard backup.isValid() else { message = "Invalid archive."; return }
                    pendingBackup = backup; pendingHistory = backup.allSessions.filter { $0.endedAt != nil }
                } else {
                    pendingBackup = nil; pendingHistory = try LegacyImport.decode(bytes)
                    message = "Legacy import maps checked sets and cardio minutes and preserves the original session JSON in your private backup."
                    return
                }
            } else {
                let plan = try JSONDecoder().decode(CoachPlan.self, from: bytes)
                guard plan.validate() else { message = "Unsupported or invalid plan."; return }
                importedPlan = plan
            }
            message = ""
        } catch { message = error.localizedDescription }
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
            selectNext()
            if let saved = try? JSONDecoder().decode(Draft.self, from: draftData),
               saved.sessionID == archive.current.id, saved.completedSets == archive.current.sets.count,
               archive.current.endedAt == nil, (0...1000).contains(saved.reps),
               Catalog.exercises.contains(where: { $0.id == saved.exerciseID }),
               archive.nextSet.map({ $0.exerciseID == saved.exerciseID }) ?? true {
                exerciseID = saved.exerciseID; reps = saved.reps; resistance = saved.resistance
                measurement = saved.measurement; side = saved.side; timerStart = saved.timerStart
            }
            ready = true
        } catch { message = "Could not restore private workouts: " + error.localizedDescription }
    }
    @discardableResult private func commit(_ candidate: WorkoutArchive) -> Bool {
        do { try PrivateWorkoutStore.save(candidate, context: context); archive = candidate; message = ""; return true }
        catch { message = "Workout not saved: " + error.localizedDescription; return false }
    }
    private func selectNext() { if let next = archive.nextSet { exerciseID = next.exerciseID } }
    private func stopCamera() { camera = false; cameraToken = UUID() }
    private func stopTimer() {
        if let start = timerStart { measurement = String(max(1, Int(Date().timeIntervalSince(start)))) }
        timerStart = nil
    }
    private func resetDraft(keepResistance: Bool = false) {
        stopCamera(); watchLink.clear(); cameraEvents = []; reps = 0; measurement = ""; side = .both; timerStart = nil
        trainingEffort = nil
        if !keepResistance { resistance = "" }
        draftData = Data()
    }
    private func saveSet() {
        guard canRecord else { return }
        let kind = exercise.kind
        let input = resistance.isEmpty ? nil : Double(resistance)
        guard kind != .repetitions || resistance.isEmpty || input != nil else { message = "Enter a valid resistance."; return }
        let kg = kind == .repetitions ? input.map { pounds ? $0 * 0.45359237 : $0 } : nil
        var set = CompletedSet(exerciseID: exerciseID, reps: kind == .repetitions ? reps : 0, resistanceKg: kg)
        switch kind {
        case .repetitions:
            set.side = side
            if reps > 0 {
                set.trainingEffort = trainingEffort
                set.plannedRepTarget = archive.nextSet?.reps
            }
        case .timed:
            if timerStart != nil { stopTimer() }
            guard let seconds = Double(measurement), seconds > 0 else { message = "Enter a positive duration."; return }
            set.durationSeconds = seconds
        case .distance:
            guard let meters = Double(measurement), meters > 0 else { message = "Enter a positive distance."; return }
            set.distanceMeters = meters
        }
        let targetBeforeSave = activeGuidance.targetReps
        var next = archive
        guard next.record(set) else { message = "Invalid set or plan mismatch."; return }
        if commit(next) {
            let previous = exerciseID
            savedSetCue = WorkoutGuidance.afterSet(set, targetReps: targetBeforeSave, hasNextSet: next.plan == nil || next.nextSet != nil)
            selectNext(); resetDraft(keepResistance: previous == exerciseID)
        }
    }
}

private struct SetRow: View {
    let set: CompletedSet
    let pounds: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(Catalog.exercises.first { $0.id == set.exerciseID }?.name ?? set.exerciseID)
            HStack {
                Text(set.displayDose)
                if let side = set.side, side != .both { Text(side.rawValue) }
                if let kg = set.resistanceKg {
                    Text(pounds ? String(format: "%.1f lb", kg / 0.45359237) : String(format: "%.1f kg", kg))
                }
            }.font(.caption).foregroundStyle(.secondary)
        }
    }
}
struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
