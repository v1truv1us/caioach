import SwiftUI
import WorkoutCore

struct TrainingProfileEditor: View {
    let existing: TrainingProfile?
    let save: (TrainingProfile?) -> Void
    @State private var draft: TrainingProfile
    @State private var confirmRemove = false
    @Environment(\.dismiss) private var dismiss

    init(profile: TrainingProfile?, save: @escaping (TrainingProfile?) -> Void) {
        existing = profile
        self.save = save
        _draft = State(initialValue: profile ?? TrainingProfile())
    }

    var body: some View {
        Form {
            Section("Your training preferences") {
                Picker("Goal", selection: $draft.goal) {
                    ForEach(TrainingGoal.allCases) { value in
                        Text(value.title).tag(value)
                    }
                }
                Picker("Equipment", selection: $draft.equipment) {
                    ForEach(TrainingEquipment.allCases) { value in
                        Text(value.title).tag(value)
                    }
                }
                Picker("Experience", selection: $draft.experience) {
                    ForEach(TrainingExperience.allCases) { value in
                        Text(value.title).tag(value)
                    }
                }
                Picker("Workouts per week", selection: $draft.daysPerWeek) {
                    ForEach(2...4, id: \.self) { value in Text("\(value)").tag(value) }
                }
                Picker("Time per session", selection: $draft.minutesPerSession) {
                    ForEach([15, 25, 35], id: \.self) { value in Text("\(value) min").tag(value) }
                }
            }
            Section {
                Text("Stored on this device. Saving unlocks Adaptive in the workout preview; it doesn’t start a workout or change an imported plan.")
                    .font(.subheadline).foregroundStyle(.secondary)
                Button("Save training profile") {
                    save(draft)
                    dismiss()
                }
                .font(.headline)
                .accessibilityIdentifier("saveTrainingProfile")
                if existing != nil {
                    Button("Remove profile", role: .destructive) { confirmRemove = true }
                }
            }
        }
        .navigationTitle("Training profile")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog("Remove this training profile?", isPresented: $confirmRemove, titleVisibility: .visible) {
            Button("Remove profile", role: .destructive) {
                save(nil)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Saved workouts are not affected.")
        }
    }
}
