import SwiftUI
import WorkoutCore

struct WorkoutReviewView: View {
    let session: WorkoutSession
    let plan: CoachPlan?
    let pounds: Bool
    let onCoach: (CompletedSet?) -> Void

    private struct Row: Identifiable {
        let id: Int
        let exerciseID: String
        let prescription: SetPrescription?
        let recorded: CompletedSet?
    }

    private struct MovementGroup: Identifiable {
        let id: Int
        let exerciseID: String
        var rows: [Row]
    }

    private var groups: [MovementGroup] {
        let rows: [Row]
        if let plan {
            rows = plan.sets.enumerated().map { index, prescription in
                Row(
                    id: index,
                    exerciseID: prescription.exerciseID,
                    prescription: prescription,
                    recorded: session.sets.indices.contains(index) ? session.sets[index] : nil
                )
            }
        } else {
            rows = session.sets.enumerated().map { index, set in
                Row(id: index, exerciseID: set.exerciseID, prescription: nil, recorded: set)
            }
        }

        // Only group consecutive occurrences. Circuits can revisit a movement later.
        var result: [MovementGroup] = []
        for row in rows {
            if let last = result.indices.last, result[last].exerciseID == row.exerciseID {
                result[last].rows.append(row)
            } else {
                result.append(MovementGroup(id: row.id, exerciseID: row.exerciseID, rows: [row]))
            }
        }
        return result
    }

    var body: some View {
        let movementGroups = groups
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                TrainingPanel {
                    TrainingEyebrow(title: session.endedAt == nil ? "WORKOUT OVERVIEW" : "WORKOUT COMPLETE")
                    Text(plan?.name ?? "Manual workout")
                        .font(.title2.bold())
                        .accessibilityAddTraits(.isHeader)
                    if let plan {
                        Text("\(session.sets.count) of \(plan.sets.count) planned sets recorded")
                            .foregroundStyle(TrainingStyle.muted)
                    } else {
                        Text("\(session.sets.count.formatted()) recorded sets")
                            .foregroundStyle(TrainingStyle.muted)
                        if session.endedAt == nil {
                            Text("No prescribed order. Saved sets appear here as you go.")
                                .font(.subheadline)
                                .foregroundStyle(TrainingStyle.muted)
                        }
                    }
                    if let minutes = session.legacyCardioMinutes {
                        Text("\(minutes, specifier: "%.1f") min legacy cardio")
                            .foregroundStyle(TrainingStyle.muted)
                    }
                    Button {
                        onCoach(nil)
                    } label: {
                        Label("Coach this workout", systemImage: "bubble.left.and.text.bubble.right")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("coachWorkoutFromReview")
                }

                if movementGroups.isEmpty {
                    TrainingPanel {
                        Text("No saved sets yet").font(.headline)
                        Text("Once you log a set, you can review it here and request coaching on that set.")
                            .font(.subheadline)
                            .foregroundStyle(TrainingStyle.muted)
                    }
                }

                ForEach(movementGroups) { group in
                    TrainingPanel {
                        Text(exerciseName(group.exerciseID))
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(group.rows) { row in
                            if row.id != group.id { Divider() }
                            setRow(row)
                        }
                    }
                }
            }
            .frame(maxWidth: 580)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .background(TrainingStyle.canvas.ignoresSafeArea())
        .navigationTitle("Workout review")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func setRow(_ row: Row) -> some View {
        let state = status(for: row)
        return VStack(alignment: .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Set \(row.id + 1)").font(.subheadline.bold())
                Label(state.title, systemImage: state.icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(state.highlighted ? TrainingStyle.mint : TrainingStyle.muted)
                if let prescription = row.prescription {
                    Text("Target: \(prescription.reps) reps · \(prescription.restSeconds)s rest")
                        .font(.subheadline)
                        .foregroundStyle(TrainingStyle.muted)
                }
                if let recorded = row.recorded {
                    Text("Logged: \(recordedDetails(recorded))").font(.subheadline)
                }
            }
            .accessibilityElement(children: .combine)
            if let recorded = row.recorded {
                Button {
                    onCoach(recorded)
                } label: {
                    Label("Coach set", systemImage: "bubble.left")
                        .frame(minHeight: 36)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Coach set \(row.id + 1), \(exerciseName(row.exerciseID))")
            }
        }
    }

    private func status(for row: Row) -> (title: String, icon: String, highlighted: Bool) {
        if row.recorded != nil { return ("Recorded", "checkmark.circle", true) }
        if session.endedAt != nil { return ("Not recorded", "circle.dashed", false) }
        if row.id == session.sets.count { return ("Current", "play.circle", true) }
        return ("Upcoming", "circle", false)
    }

    private func recordedDetails(_ set: CompletedSet) -> String {
        var parts = [set.displayDose]
        if let kg = set.resistanceKg {
            let load = pounds ? kg / 0.45359237 : kg
            let amount = load.formatted(.number.precision(.fractionLength(0...1)))
            parts.append(amount + (pounds ? " lb" : " kg"))
        }
        if let side = set.side, side != .both {
            parts.append(side.rawValue.capitalized)
        }
        return parts.joined(separator: " · ")
    }

    private func exerciseName(_ id: String) -> String {
        Catalog.exercises.first { $0.id == id }?.name ?? id
    }
}
