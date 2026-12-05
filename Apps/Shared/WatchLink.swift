import Foundation
import Combine
import WatchConnectivity
import WorkoutCore

final class WatchLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published private(set) var request: WatchSetRequest?
    @Published private(set) var result: WatchSetResult?
    @Published private(set) var status = "Connecting"
    @Published private(set) var activated = false
    override init() {
        super.init()
        guard WCSession.isSupported() else { status = "Watch connection unavailable"; return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }
    #if os(iOS)
    func send(exerciseID: String) {
        guard activated else { status = "Watch session not active"; return }
        let new = WatchSetRequest(exerciseID: exerciseID)
        do {
            try WCSession.default.updateApplicationContext(["request": JSONEncoder().encode(new)])
            request = new; result = nil; status = "Set sent to watch"
        } catch { status = error.localizedDescription }
    }
    func clear() {
        request = nil; result = nil
        if activated { try? WCSession.default.updateApplicationContext(["clear": true]) }
    }
    func accept() -> Int? {
        guard let result, let request, result.matches(request) else { return nil }
        let reps = result.reps; clear(); return reps
    }
    func sessionDidBecomeInactive(_ session: WCSession) { DispatchQueue.main.async { self.activated = false; self.clear() } }
    func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #else
    func submit(reps: Int, eventTimes: [Date], for request: WatchSetRequest) {
        guard activated, self.request == request, (0...1000).contains(reps) else { status = "No matching phone set"; return }
        do {
            let value = WatchSetResult(requestID: request.id, reps: reps, eventTimes: eventTimes)
            WCSession.default.transferUserInfo(["result": try JSONEncoder().encode(value)])
            status = "Result queued for phone"
        } catch { status = error.localizedDescription }
    }
    #endif
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let context = session.receivedApplicationContext
        DispatchQueue.main.async {
            self.activated = activationState == .activated
            self.status = error?.localizedDescription ?? (self.activated ? "Connected" : "Not connected")
            #if os(watchOS)
            self.receive(context)
            #endif
        }
    }
    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        DispatchQueue.main.async { self.receive(applicationContext) }
    }
    private func receive(_ context: [String: Any]) {
        #if os(watchOS)
        if context["clear"] as? Bool == true { request = nil; return }
        if let data = context["request"] as? Data, let decoded = try? JSONDecoder().decode(WatchSetRequest.self, from: data) { request = decoded }
        #endif
    }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
        #if os(iOS)
        guard let data = userInfo["result"] as? Data,
              let value = try? JSONDecoder().decode(WatchSetResult.self, from: data) else { return }
        DispatchQueue.main.async {
            guard let request = self.request, value.matches(request) else { return }
            self.result = value; self.status = "Watch result ready for review"
        }
        #endif
    }
}
