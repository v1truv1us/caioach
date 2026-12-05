import SwiftUI
import AVFoundation
import Vision
import WorkoutCore

struct PoseCamera: UIViewControllerRepresentable {
    let exerciseID: String
    let onRep: () -> Void
    func makeUIViewController(context: Context) -> CameraController { CameraController(exerciseID: exerciseID, onRep: onRep) }
    func updateUIViewController(_ controller: CameraController, context: Context) {}
    static func dismantleUIViewController(_ controller: CameraController, coordinator: ()) { controller.stop() }
}
final class CameraController: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate {
    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "coaich.camera")
    private let exerciseID: String
    private let onRep: () -> Void
    private var detector: PoseRepCounter?
    private let profile: PoseProfile?
    private var trackedSide: Int?
    private var lastGoodTime: Double?
    private let poseRequest = VNDetectHumanBodyPoseRequest()
    private var stopped = false
    private var preview: AVCaptureVideoPreviewLayer?
    private let status = UILabel()
    init(exerciseID: String, onRep: @escaping () -> Void) {
        self.exerciseID = exerciseID; self.onRep = onRep
        let profile = PoseProfile.forExercise(exerciseID)
        self.profile = profile; self.detector = profile.map { PoseRepCounter(profile: $0) }
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("Use programmatic initialization") }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        status.textColor = .white; status.text = "Preparing camera"; status.numberOfLines = 0
        view.addSubview(status)
        AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
            guard let self else { return }
            if allowed { self.queue.async { self.configure() } }
            else { DispatchQueue.main.async { self.status.text = "Camera denied — use manual counting." } }
        }
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); preview?.frame = view.bounds; status.frame = CGRect(x: 10, y: 10, width: view.bounds.width - 20, height: 60) }
    private func configure() {
        guard !stopped, let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else { fail(); return }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddOutput(output) else { fail(); return }
        session.addOutput(output)
        DispatchQueue.main.async {
            let layer = AVCaptureVideoPreviewLayer(session: self.session)
            layer.videoGravity = .resizeAspectFit
            layer.connection?.videoOrientation = .portrait
            layer.frame = self.view.bounds
            self.view.layer.insertSublayer(layer, at: 0)
            self.preview = layer
            self.status.text = "Side view · whole body visible"
        }
        session.startRunning()
    }
    private func fail() { DispatchQueue.main.async { self.status.text = "Camera unavailable — use manual counting." } }
    func stop() { queue.async { self.stopped = true; if self.session.isRunning { self.session.stopRunning() }; self.detector?.reset() } }
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !stopped, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        guard let profile else { return }
        let request = poseRequest
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        do {
            try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .right).perform([request])
            guard let poses = request.results, poses.count == 1, let pose = poses.first else {
                _ = detector?.ingest(angle: nil, torso: nil, at: time); return
            }
            typealias Joint = VNHumanBodyPoseObservation.JointName
            let sides: [[Joint]] = [
                [.leftShoulder, .leftElbow, .leftWrist, .leftHip, .leftKnee, .leftAnkle],
                [.rightShoulder, .rightElbow, .rightWrist, .rightHip, .rightKnee, .rightAnkle]
            ]
            let indices: [Int]
            switch profile.family {
            case .elbow: indices = [0,1,2]
            case .hip: indices = [0,3,4]
            case .knee: indices = [3,4,5]
            }
            // Portrait Vision orientation rotates the source buffer; scale x to
            // the oriented image's aspect ratio before calculating joint angles.
            let aspect = Double(CVPixelBufferGetHeight(buffer)) / Double(CVPixelBufferGetWidth(buffer))
            func point(_ joint: Joint) -> VNRecognizedPoint? {
                guard let p = try? pose.recognizedPoint(joint), p.confidence >= 0.5 else { return nil }
                return p
            }
            func reading(_ side: Int) -> (angle: Double, torso: Double?, confidence: Float)? {
                let joints = sides[side]
                let points = indices.compactMap { point(joints[$0]) }
                guard points.count == 3 else { return nil }
                let a = points[0].location, b = points[1].location, c = points[2].location
                let ux = Double(a.x-b.x)*aspect, uy = Double(a.y-b.y)
                let vx = Double(c.x-b.x)*aspect, vy = Double(c.y-b.y)
                let denominator = hypot(ux,uy)*hypot(vx,vy)
                guard denominator > 0 else { return nil }
                let angle = acos(max(-1,min(1,(ux*vx+uy*vy)/denominator)))*180 / .pi
                var torso: Double?
                if let sh = point(joints[0]), let hip = point(joints[3]) {
                    let dx = abs(Double(sh.location.x-hip.location.x)*aspect)
                    let dy = abs(Double(sh.location.y-hip.location.y))
                    if hypot(dx,dy) > 0.03 { torso = atan2(dx,dy)*180 / .pi }
                }
                guard profile.signal(angle: angle, torsoFromVertical: torso) != nil else { return nil }
                return (angle, torso, points.map(\.confidence).min() ?? 0)
            }
            if let side = trackedSide, let sample = reading(side) {
                lastGoodTime = time
                if detector?.ingest(angle: sample.angle, torso: sample.torso, at: time) == true {
                    DispatchQueue.main.async { [weak self] in self?.onRep() }
                }
                return
            }
            _ = detector?.ingest(angle: nil, torso: nil, at: time)
            if let lastGoodTime, time - lastGoodTime < 0.5 { return }
            let candidates = (0...1).compactMap { side in reading(side).map { (side, $0) } }
            if let chosen = candidates.max(by: { $0.1.confidence < $1.1.confidence }) {
                trackedSide = chosen.0; lastGoodTime = time
                detector?.reset()
                _ = detector?.ingest(angle: chosen.1.angle, torso: chosen.1.torso, at: time)
            }
        } catch { _ = detector?.ingest(angle: nil, torso: nil, at: time) }
    }
}
