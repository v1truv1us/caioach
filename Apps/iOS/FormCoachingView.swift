import AVFoundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import WorkoutCore

struct FormCoachingTarget: Identifiable {
    let id = UUID()
    let session: WorkoutSession
    let set: CompletedSet?
    let exerciseHint: String?
}

@MainActor struct FormCoachingView: View {
    let target: FormCoachingTarget
    let pounds: Bool
    let onSave: (String) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var question = ""
    @State private var feedback: String
    @State private var savedFeedback: String
    @State private var notice = ""
    @State private var mediaNotice = ""
    @State private var showClipPicker = false
    @State private var isPreparing = false
    @State private var media: FormReviewMedia?
    @State private var selectedFrames: Set<URL> = []

    init(target: FormCoachingTarget, pounds: Bool, feedback: String, onSave: @escaping (String) -> Bool) {
        self.target = target
        self.pounds = pounds
        self.onSave = onSave
        _feedback = State(initialValue: feedback)
        _savedFeedback = State(initialValue: feedback)
    }

    private var prompt: String {
        CoachingPrompt.make(sets: target.set.map { [$0] } ?? target.session.sets, exerciseHint: target.exerciseHint,
                            question: question, pounds: pounds)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    TrainingPanel {
                        TrainingEyebrow(title: target.set == nil ? "WORKOUT REVIEW" : "SAVED SET REVIEW")
                        Text("Review a movement").font(.title2.bold()).accessibilityAddTraits(.isHeader)
                        Text("Use only footage you want to share. Nothing leaves Coaich unless you choose a destination.")
                            .foregroundStyle(TrainingStyle.muted)
                        TextField("What should the coach look for?", text: $question, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(2...4)
                            .accessibilityIdentifier("coachingQuestion")
                        DisclosureGroup("Preview exactly what will be sent") {
                            Text(prompt)
                                .font(.callout)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                        }
                        Button {
                            UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: prompt]],
                                options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(600)])
                            mediaNotice = "Prompt copied on this device. Paste it into the coach you choose."
                        } label: {
                            Label("Copy coaching prompt", systemImage: "doc.on.doc")
                        }
                        .buttonStyle(TrainingPrimaryStyle())
                        .accessibilityIdentifier("copyCoachingPrompt")
                    }
                    mediaPanel
                    feedbackPanel
                }
                .frame(maxWidth: 580)
                .padding(18)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(TrainingStyle.canvas.ignoresSafeArea())
            .navigationTitle("Form coaching")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
        .tint(TrainingStyle.mint)
        .interactiveDismissDisabled(isPreparing)
        .fileImporter(isPresented: $showClipPicker, allowedContentTypes: [.movie, .mpeg4Movie]) { result in
            switch result {
            case .success(let source): prepare(source)
            case .failure(let error): mediaNotice = error.localizedDescription
            }
        }
    }

    private var mediaPanel: some View {
        TrainingPanel {
            Text("Optional form clip").font(.headline).accessibilityAddTraits(.isHeader)
            Text("Choose a short clip from Files. Coaich samples stills on this device. For better motion feedback, share the clip itself if your coach accepts video.")
                .font(.subheadline).foregroundStyle(TrainingStyle.muted)
            Button {
                showClipPicker = true
            } label: {
                Label(media == nil ? "Choose video from Files" : "Replace video", systemImage: "film")
            }
            .buttonStyle(.bordered)
            .disabled(isPreparing)
            if isPreparing { ProgressView("Preparing on device") }
            if let media {
                if !media.frames.isEmpty {
                    Text("Select stills to share").font(.subheadline.weight(.semibold))
                    ScrollView(.horizontal) {
                        HStack(alignment: .top, spacing: 10) {
                            ForEach(media.frames) { frame in
                                frameButton(frame)
                            }
                        }
                    }
                    let urls = media.frames.filter { selectedFrames.contains($0.url) }.map(\.url)
                    if !urls.isEmpty {
                        ShareLink(items: urls) {
                            Label("Share selected stills", systemImage: "square.and.arrow.up")
                        }
                    }
                }
                ShareLink(item: media.clip) {
                    Label("Share original video", systemImage: "square.and.arrow.up")
                }
                Text("The original video can include audio and metadata. Use stills if you don’t want to share those. If your coach isn’t in Share, save to Files and attach there.")
                    .font(.caption).foregroundStyle(TrainingStyle.muted)
                Button("Remove prepared media", role: .destructive) {
                    try? FileManager.default.removeItem(at: media.directory)
                    self.media = nil
                    selectedFrames = []
                    mediaNotice = "Prepared media removed."
                }
            }
            if !mediaNotice.isEmpty { Text(mediaNotice).font(.caption).accessibilityIdentifier("coachingMediaNotice") }
            Text("Send the copied prompt with your chosen media in ChatGPT or another coach. Coaich does not submit requests or fetch replies automatically.")
                .font(.caption).foregroundStyle(TrainingStyle.muted)
        }
    }

    private func frameButton(_ frame: FormReviewFrame) -> some View {
        Button {
            if !selectedFrames.insert(frame.url).inserted { selectedFrames.remove(frame.url) }
        } label: {
            VStack(spacing: 5) {
                Image(uiImage: frame.thumbnail)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 94, height: 72)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Label(String(format: "%.1f s", frame.seconds),
                      systemImage: selectedFrames.contains(frame.url) ? "checkmark.circle.fill" : "circle")
                    .font(.caption2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(format: "Frame at %.1f seconds", frame.seconds))
        .accessibilityValue(selectedFrames.contains(frame.url) ? "Selected" : "Not selected")
    }

    private var feedbackPanel: some View {
        TrainingPanel {
            Text("Coach feedback").font(.headline).accessibilityAddTraits(.isHeader)
            Text("Paste the reply you want to keep. It stays with this workout or set in your private archive and is included in private backups.")
                .font(.subheadline).foregroundStyle(TrainingStyle.muted)
            TextEditor(text: $feedback)
                .frame(minHeight: 110)
                .accessibilityLabel("Coach feedback")
                .accessibilityIdentifier("coachFeedbackEditor")
            Button("Save feedback") { save(feedback) }
                .buttonStyle(.borderedProminent)
                .disabled(feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || feedback == savedFeedback)
                .accessibilityIdentifier("saveCoachFeedback")
            if !savedFeedback.isEmpty {
                Button("Remove saved feedback", role: .destructive) { save("") }
            }
            if !notice.isEmpty { Text(notice).font(.caption).accessibilityIdentifier("coachingNotice") }
        }
    }

    private func save(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.utf8.count <= 32_000 else { notice = "Use a shorter note (up to 32 KB)."; return }
        guard onSave(clean) else { notice = "Could not save feedback. Your prior review was not replaced."; return }
        feedback = clean
        savedFeedback = clean
        notice = clean.isEmpty ? "Feedback removed." : "Feedback saved privately."
    }

    private func prepare(_ source: URL) {
        guard !isPreparing else { return }
        isPreparing = true
        mediaNotice = ""
        Task {
            defer { isPreparing = false }
            do {
                let result = try await FormReviewMedia.prepare(from: source)
                if let media { try? FileManager.default.removeItem(at: media.directory) }
                media = result
                selectedFrames = Set(result.frames.map(\.url))
                mediaNotice = result.frames.isEmpty ? "Clip selected. No stills could be generated." : "Clip and stills are ready to preview."
            } catch {
                mediaNotice = error.localizedDescription
            }
        }
    }
}

private struct FormReviewFrame: Identifiable {
    let url: URL
    let seconds: Double
    let thumbnail: UIImage
    var id: URL { url }
}

private struct FormReviewMedia {
    let directory: URL
    let clip: URL
    let frames: [FormReviewFrame]

    @MainActor static func prepare(from source: URL) async throws -> FormReviewMedia {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile == true, let size = values.fileSize, size > 0, size <= 80_000_000 else {
            throw FormMediaError(message: "Choose a video file under 80 MB.")
        }
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent("CoaichFormReview", isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        prune(root, using: manager)
        let directory = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: directory, withIntermediateDirectories: false,
                                    attributes: [.protectionKey: FileProtectionType.complete])
        do {
            let validExtensions = ["mov", "mp4", "m4v"]
            let ext = source.pathExtension.lowercased()
            guard validExtensions.contains(ext) else { throw FormMediaError(message: "Choose a MOV, MP4, or M4V clip.") }
            let clip = directory.appendingPathComponent("coaich-form-clip").appendingPathExtension(ext)
            try await Task.detached(priority: .userInitiated) {
                try FileManager.default.copyItem(at: source, to: clip)
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: clip.path)
            }.value
            let asset = AVURLAsset(url: clip)
            let duration = try await asset.load(.duration).seconds
            guard duration.isFinite, duration > 0, duration <= 90,
                  !(try await asset.loadTracks(withMediaType: .video)).isEmpty else {
                throw FormMediaError(message: "Choose a video clip no longer than 90 seconds.")
            }
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 960, height: 960)
            generator.requestedTimeToleranceBefore = CMTime(seconds: 0.18, preferredTimescale: 600)
            generator.requestedTimeToleranceAfter = CMTime(seconds: 0.18, preferredTimescale: 600)
            var frames: [FormReviewFrame] = []
            for (index, fraction) in [0.10, 0.30, 0.50, 0.70, 0.90].enumerated() {
                let time = CMTime(seconds: duration * fraction, preferredTimescale: 600)
                guard let capture = try? await generator.image(at: time),
                      capture.actualTime.seconds.isFinite else { continue }
                let image = UIImage(cgImage: capture.image)
                guard let jpeg = image.jpegData(compressionQuality: 0.8) else { continue }
                let tenths = Int((capture.actualTime.seconds * 10).rounded())
                let url = directory.appendingPathComponent("frame-\(index + 1)-\(tenths)dsec.jpg")
                try jpeg.write(to: url, options: [.atomic, .completeFileProtection])
                frames.append(.init(url: url, seconds: capture.actualTime.seconds, thumbnail: image))
            }
            return .init(directory: directory, clip: clip, frames: frames)
        } catch {
            try? manager.removeItem(at: directory)
            throw error
        }
    }

    private static func prune(_ root: URL, using manager: FileManager) {
        let expiration = Date().addingTimeInterval(-4 * 3600)
        let folders = (try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey])) ?? []
        for folder in folders {
            if let values = try? folder.resourceValues(forKeys: [.creationDateKey]),
               let created = values.creationDate, created < expiration {
                try? manager.removeItem(at: folder)
            }
        }
    }
}

private struct FormMediaError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}
