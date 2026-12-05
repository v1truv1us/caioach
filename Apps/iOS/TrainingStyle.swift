import SwiftUI

enum TrainingStyle {
    static let canvas = Color(red: 0.05, green: 0.08, blue: 0.09)
    static let panel = Color(red: 0.09, green: 0.13, blue: 0.14)
    static let border = Color(red: 0.18, green: 0.24, blue: 0.25)
    static let mint = Color(red: 0.44, green: 0.86, blue: 0.71)
    static let muted = Color(red: 0.65, green: 0.73, blue: 0.73)
}

struct TrainingPanel<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(TrainingStyle.panel, in: RoundedRectangle(cornerRadius: 22))
        .overlay {
            RoundedRectangle(cornerRadius: 22)
                .strokeBorder(TrainingStyle.border)
                .allowsHitTesting(false)
        }
    }
}

struct TrainingEyebrow: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .tracking(1.4)
            .foregroundStyle(TrainingStyle.mint)
    }
}

struct TrainingStatus: View {
    let title: String
    let icon: String
    var active = false

    var body: some View {
        Label(title, systemImage: icon)
            .font(.caption.weight(.semibold))
            .foregroundStyle(active ? TrainingStyle.mint : TrainingStyle.muted)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(TrainingStyle.canvas, in: Capsule())
    }
}

struct TrainingMetric: View {
    let value: String
    let label: String

    var body: some View {
        TrainingPanel {
            Text(value)
                .font(.title2.bold().monospacedDigit())
            Text(label)
                .font(.subheadline)
                .foregroundStyle(TrainingStyle.muted)
        }
        .accessibilityElement(children: .combine)
    }
}

struct TrainingPrimaryStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .multilineTextAlignment(.center)
            .foregroundStyle(TrainingStyle.canvas)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background(TrainingStyle.mint, in: RoundedRectangle(cornerRadius: 15))
            .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.75 : 1)
    }
}

struct TrainingRepCount: View {
    let reps: Int
    let target: Int?
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 58.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(reps.formatted())
                    .font(.system(size: numberSize, weight: .bold, design: .rounded).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.45)
                if let target {
                    Text("/ \(target)")
                        .font(.title3.monospacedDigit())
                        .foregroundStyle(TrainingStyle.muted)
                } else {
                    Text("reps")
                        .font(.headline)
                        .foregroundStyle(TrainingStyle.muted)
                }
            }
            if let target, target > 0 {
                ProgressView(value: Double(min(reps, target)), total: Double(target))
                    .tint(TrainingStyle.mint)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Repetitions")
        .accessibilityValue(target.map { "\(reps) of \($0)" } ?? "\(reps)")
    }
}
