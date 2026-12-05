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
    private var detector = CycleDetector(high: 155, low: 100, minDuration: 0.3)
    private var stopped = false
    private var preview: AVCaptureVideoPreviewLayer?
    private let status = UILabel()
    init(exerciseID: String, onRep: @escaping () -> Void) {
        self.exerciseID = exerciseID; self.onRep = onRep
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
            layer.videoGravity = .resizeAspectFill
            layer.frame = self.view.bounds
            self.view.layer.insertSublayer(layer, at: 0)
            self.preview = layer
            self.status.text = "Side view · whole body visible"
        }
        session.startRunning()
    }
    private func fail() { DispatchQueue.main.async { self.status.text = "Camera unavailable — use manual counting." } }
    func stop() { queue.async { self.stopped = true; if self.session.isRunning { self.session.stopRunning() }; self.detector.reset() } }
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !stopped, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let request = VNDetectHumanBodyPoseRequest()
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        do {
            try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .right).perform([request])
            guard let pose = request.results?.first else { _ = detector.ingest(nil, at: time); return }
            let joints: [VNHumanBodyPoseObservation.JointName] = exerciseID == "squat" ? [.leftHip, .leftKnee, .leftAnkle] : [.leftShoulder, .leftElbow, .leftWrist]
            let points = try joints.map { try pose.recognizedPoint($0) }
            guard points.allSatisfy({ $0.confidence >= 0.5 }) else { _ = detector.ingest(nil, at: time); return }
            let a = points[0].location, b = points[1].location, c = points[2].location
            let aspect = Double(CVPixelBufferGetHeight(buffer)) / Double(CVPixelBufferGetWidth(buffer))
            let ux = Double(a.x-b.x)*aspect, uy = Double(a.y-b.y)
            let vx = Double(c.x-b.x)*aspect, vy = Double(c.y-b.y)
            let denominator = hypot(ux,uy)*hypot(vx,vy)
            guard denominator > 0 else { _ = detector.ingest(nil, at: time); return }
            let angle = acos(max(-1,min(1,(ux*vx+uy*vy)/denominator)))*180 / .pi
            if detector.ingest(angle, at: time) { DispatchQueue.main.async { [weak self] in self?.onRep() } }
        } catch { _ = detector.ingest(nil, at: time) }
    }
}
