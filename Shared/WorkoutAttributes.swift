import ActivityKit
import Foundation

struct WorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var started: Date
        var ends: Date
        var phase: WorkoutPhase
        var round: Int
        var phaseStarted: Date
        var phaseEnds: Date

        var sessionInterval: ClosedRange<Date> { started...max(started, ends) }
        var phaseInterval: ClosedRange<Date> { phaseStarted...max(phaseStarted, phaseEnds) }
    }
    var name: String
}
