import Foundation

/// Gravity-only calibration. This is an experimental position signal, not
/// an exercise classifier; it cannot distinguish every movement.
public struct GravityVector: Codable, Equatable, Sendable {
    public let x: Double
    public let y: Double
    public let z: Double
    public init(x: Double, y: Double, z: Double) { self.x = x; self.y = y; self.z = z }
    fileprivate var isFinite: Bool { x.isFinite && y.isFinite && z.isFinite }
}
public struct WristCalibration: Codable, Equatable, Sendable {
    public let start: GravityVector
    public let end: GravityVector
    public init?(start: GravityVector, end: GravityVector) {
        guard start.isFinite, end.isFinite else { return nil }
        let dx = end.x-start.x, dy = end.y-start.y, dz = end.z-start.z
        guard dx*dx+dy*dy+dz*dz >= 0.16 else { return nil }
        self.start = start; self.end = end
    }
    public func signal(for sample: GravityVector) -> Double? {
        guard sample.isFinite else { return nil }
        let dx = end.x-start.x, dy = end.y-start.y, dz = end.z-start.z
        let divisor = dx*dx+dy*dy+dz*dz
        guard divisor.isFinite, divisor >= 0.16 else { return nil }
        let projection = ((sample.x-start.x)*dx+(sample.y-start.y)*dy+(sample.z-start.z)*dz)/divisor
        return 1-projection
    }
}
