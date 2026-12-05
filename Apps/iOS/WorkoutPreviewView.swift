import SwiftUI
import WorkoutCore

struct WorkoutPreviewView: View {
    let plan: CoachPlan?
    let sessions: [WorkoutSession]
    let current: WorkoutSession
    let pounds: Bool
    let allowsWorkoutChoice: Bool
    @Binding var useStarterWorkout: Bool
    @Binding var exerciseID: String
    let start: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var firstExercise: Exercise {
        Catalog.exercises.first { $0.id == exerciseID } ?? Catalog.exercises[0]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    TrainingPanel {
                        TrainingEyebrow(title: "BEFORE YOU START")
                        Text(plan?.name ?? "Quick workout")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("workoutPreview")
                        if allowsWorkoutChoice {
                            Picker("Workout", selection: $useStarterWorkout) {
                                Text("Full-body starter").tag(true)
                                Text("Quick workout").tag(false)
                            }
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("workoutKind")
                        }
                        if let plan {
                            let movements = Set(plan.sets.map(\.exerciseID)).count
                            Text("\(movements) movements · \(plan.sets.count) planned sets")
                                .foregroundStyle(TrainingStyle.muted)
                            Text("Review the exercises below in order. Suggested weights come from the plan or your recent matching sets.")
                                .font(.subheadline)
                                .foregroundStyle(TrainingStyle.muted)
                            Text(sequence(for: plan))
                                .font(.subheadline.weight(.semibold))
                                .accessibilityIdentifier("previewExerciseSequence")
                        } else {
                            Text("No full plan is loaded. Pick the first movement now, then add sets as you go.")
                                .font(.subheadline)
                                .foregroundStyle(TrainingStyle.muted)
                            Picker("First movement", selection: $exerciseID) {
                                ForEach(Catalog.exercises) { exercise in
                                    Text(exercise.name).tag(exercise.id)
                                }
                            }
                            .pickerStyle(.menu)
                            Text("For a full exercise sequence, import a plan from Coach plans and backup.")
                                .font(.caption)
                                .foregroundStyle(TrainingStyle.muted)
                        }
                    }

                    if let plan {
                        ForEach(Array(plan.sets.enumerated()), id: \.offset) { index, set in
                            if let exercise = Catalog.exercises.first(where: { $0.id == set.exerciseID }) {
                                guidanceRow(exercise, prescription: set, label: "SET \(index + 1)")
                            }
                        }
                    } else {
                        guidanceRow(firstExercise, prescription: nil, label: "FIRST MOVEMENT")
                    }
                }
                .frame(maxWidth: 580)
                .padding(16)
                .frame(maxWidth: .infinity)
            }
            .background(TrainingStyle.canvas.ignoresSafeArea())
            .navigationTitle("Workout preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: start) {
                    Label("Start workout", systemImage: "play.fill")
                }
                .buttonStyle(TrainingPrimaryStyle())
                .accessibilityIdentifier("beginWorkout")
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(TrainingStyle.canvas)
            }
        }
        .preferredColorScheme(.dark)
        .tint(TrainingStyle.mint)
    }

    private func sequence(for plan: CoachPlan) -> String {
        var ids: [String] = []
        for set in plan.sets where ids.last != set.exerciseID {
            ids.append(set.exerciseID)
        }
        return ids.compactMap { id in Catalog.exercises.first(where: { $0.id == id })?.name }
            .joined(separator: " → ")
    }

    private func guidanceRow(_ exercise: Exercise, prescription: SetPrescription?, label: String) -> some View {
        let guidance = WorkoutGuidance.recommendation(
            for: prescription, exercise: exercise, sessions: sessions, current: current
        )
        return TrainingPanel {
            TrainingEyebrow(title: label)
            Text(exercise.name).font(.headline).accessibilityAddTraits(.isHeader)
            if let reps = guidance.targetReps {
                Text("Target: \(reps) reps").font(.subheadline.weight(.semibold))
            } else {
                Text(exercise.kind == .repetitions ? "No rep target yet" : "Set a time or distance as you go")
                    .font(.subheadline)
            }
            if let kg = guidance.resistanceKg {
                Text("Suggested load: \(WorkoutGuidanceDisplay.load(kg, pounds: pounds))")
                    .font(.subheadline.weight(.semibold))
            } else if exercise.kind == .repetitions {
                Text("No load suggestion").font(.subheadline)
            }
            if let lastReps = guidance.lastReps {
                let lastLoad = guidance.lastResistanceKg.map {
                    " · " + WorkoutGuidanceDisplay.load($0, pounds: pounds)
                } ?? ""
                Text("Last matching set: \(lastReps) reps\(lastLoad)")
                    .font(.caption).foregroundStyle(TrainingStyle.muted)
            }
            if let rest = guidance.restSeconds {
                Text("Rest: \(rest) seconds").font(.subheadline)
            }
            Text(guidance.explanation).font(.caption).foregroundStyle(TrainingStyle.muted)
        }
    }
}

enum WorkoutGuidanceDisplay {
    static func load(_ kg: Double, pounds: Bool) -> String {
        let value = displayValue(kg, pounds: pounds)
        return value.formatted(.number.precision(.fractionLength(0...3))) + (pounds ? " lb" : " kg")
    }

    static func input(_ kg: Double, pounds: Bool) -> String {
        String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), displayValue(kg, pounds: pounds))
    }

    private static func displayValue(_ kg: Double, pounds: Bool) -> Double {
        pounds ? kg / 0.45359237 : kg
    }
}
