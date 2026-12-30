import Foundation

@main
struct TimelineTests {
    static func main() {
        precondition(WorkoutTimeline.duration == 39)
        precondition(WorkoutTimeline.frame(at: -1).phase == .idle)
        for ms in 0..<39000 {
            let t = Double(ms) / 1000
            let s = ms / 1000
            let f = WorkoutTimeline.frame(at: t)
            let phase: WorkoutPhase = s < 3 ? .ready : (s < 13 || (s >= 16 && s < 26) || s >= 29) ? .pull : .rest
            let end = s < 3 ? 3 : s < 13 ? 13 : s < 16 ? 16 : s < 26 ? 26 : s < 29 ? 29 : 39
            precondition(f.phase == phase)
            precondition(f.round == (s < 3 ? 0 : s < 16 ? 1 : s < 29 ? 2 : 3))
            precondition(f.seconds == end - s)
            precondition(f.fraction >= 0 && f.fraction < 1)
        }
        precondition(WorkoutTimeline.frame(at: 39).phase == .done)
        precondition(WorkoutTimeline.frame(at: 120).seconds == 0)
        print("Timeline: 39000 milliseconds and completion passed")
    }
}
