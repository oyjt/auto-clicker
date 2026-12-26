import Foundation
import CoreGraphics

public enum ClickKind: String, Codable, CaseIterable {
    case left = "左键单击", right = "右键单击", double = "左键双击"
}

public struct ClickPoint: Identifiable, Codable, Equatable {
    public static let delayRange = 1.0...3_600_000
    public static let holdRange = 1.0...60_000
    public static let radiusRange = 0.0...500
    public static let randomDelayRange = 0.0...60_000
    public static let repetitionRange = 1...100_000

    public var inheritsDefaults = true
    public var disabled = false
    public var id = UUID()
    public var displayID: String?
    public var displayFrame: CGRect?
    public var x: Double
    public var y: Double
    public var delay = 50.0
    public var hold = 10.0
    public var repetitions = 1
    public var radius = 0.0
    public var randomDelay = 0.0
    public var kind: ClickKind = .left

    public init(x: Double, y: Double) { self.x = x; self.y = y }

    public var isValid: Bool {
        [x, y, delay, hold, radius, randomDelay].allSatisfy(\.isFinite)
        && abs(x) <= 1_000_000 && abs(y) <= 1_000_000
        && Self.delayRange.contains(delay) && Self.holdRange.contains(hold)
        && Self.repetitionRange.contains(repetitions)
        && Self.radiusRange.contains(radius) && Self.randomDelayRange.contains(randomDelay)
    }

    public func waitingTime(randomUnit: Double) -> Double {
        max(1, delay + min(1, max(-1, randomUnit)) * randomDelay) / 1000
    }

    public func location(angle: Double, unitRadius: Double) -> CGPoint {
        let distance = sqrt(min(1, max(0, unitRadius))) * radius
        return CGPoint(x: x + cos(angle) * distance, y: y + sin(angle) * distance)
    }
}

public struct ClickPlan: Codable, Equatable {
    public static let maximumPoints = 50
    public static let fixedCyclesRange = 1...1_000_000

    public var points: [ClickPoint] = []
    public var cycles = 0
    public static let durationRange = 1...86_400
    public enum StopCondition { case continuous, cycles, duration }
    public var duration: Int?
    public var stopCondition: StopCondition {
        duration != nil ? .duration : (cycles == 0 ? .continuous : .cycles)
    }
    public var defaultDelay = 50.0
    public var defaultHold = 10.0
    public var defaultRadius = 0.0

    public func resolved(_ point: ClickPoint) -> ClickPoint {
        guard point.inheritsDefaults else { return point }
        var copy = point
        copy.delay = defaultDelay
        copy.hold = defaultHold
        copy.radius = defaultRadius
        return copy
    }
    public init() {}

    public var isValid: Bool {
        !points.isEmpty && points.count <= Self.maximumPoints && points.allSatisfy(\.isValid)
        && (duration.map { cycles == 0 && Self.durationRange.contains($0) } ?? true)
        && (cycles == 0 || Self.fixedCyclesRange.contains(cycles))
        && defaultDelay.isFinite && ClickPoint.delayRange.contains(defaultDelay)
        && defaultHold.isFinite && ClickPoint.holdRange.contains(defaultHold)
        && defaultRadius.isFinite && ClickPoint.radiusRange.contains(defaultRadius)
        && Set(points.map(\.id)).count == points.count
    }
}
