import Foundation

/// Experimental scalar hysteresis detector. Signal must begin high, traverse
/// low, then return high. Missing data invalidates partial cycles.
public struct CycleDetector: Sendable {
    private enum Phase: Sendable { case waiting, ready, bottom }
    private var phase: Phase = .waiting
    private var started: Double?
    private var last: Double?
    public let high: Double
    public let low: Double
    public let minDuration: Double
    public init(high: Double, low: Double, minDuration: Double = 0.6) {
        self.high = high; self.low = low; self.minDuration = minDuration
    }
    public mutating func reset() { phase = .waiting; started = nil; last = nil }
    public mutating func ingest(_ signal: Double?, at time: Double) -> Bool {
        guard let signal, signal.isFinite, time.isFinite, high > low,
              minDuration > 0, last.map({ time > $0 }) ?? true else { reset(); return false }
        if let last, time - last > 0.75 { reset() }
        last = time
        switch phase {
        case .waiting:
            if signal >= high { phase = .ready }
        case .ready:
            if signal <= low { phase = .bottom; started = time }
        case .bottom:
            if signal >= high {
                let valid = started.map { time - $0 >= minDuration } ?? false
                phase = .ready; started = nil
                return valid
            }
        }
        return false
    }
}
