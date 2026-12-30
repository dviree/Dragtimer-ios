import Foundation

enum WorkoutPhase: String, Codable, Hashable {
    case idle, ready, pull, rest, done

    var title: String {
        switch self {
        case .idle: return "Redo att börja"
        case .ready: return "Gör dig redo"
        case .pull: return "Dra"
        case .rest: return "Vila"
        case .done: return "Bra jobbat!"
        }
    }

    var instruction: String {
        switch self {
        case .idle: return "3 drag à 10 sekunder\n3 sekunders vila mellan dragen"
        case .ready: return "Sitt eller stå med rak rygg.\nHåll i handtaget och placera munskärmen bakom läpparna."
        case .pull: return "Håll draget tills timern växlar."
        case .rest: return "Slappna av tills nästa drag."
        case .done: return "Du har gjort alla tre dragen."
        }
    }
}

struct WorkoutFrame: Equatable {
    let phase: WorkoutPhase
    let round: Int
    let seconds: Int
    let fraction: Double
    let phaseStart: TimeInterval
    let phaseEnd: TimeInterval

    var step: String {
        switch phase {
        case .idle, .ready: return "3 DRAG · 36 SEK"
        case .done: return "3 AV 3 KLARA"
        default: return "DRAG \(round) AV 3"
        }
    }
}

enum WorkoutTimeline {
    static let readyDuration: TimeInterval = 3
    static let pullDuration: TimeInterval = 10
    static let restDuration: TimeInterval = 3
    static let rounds = 3
    static let duration = readyDuration + pullDuration * Double(rounds) + restDuration * Double(rounds - 1)

    static func frame(at elapsed: TimeInterval) -> WorkoutFrame {
        if elapsed < 0 {
            return WorkoutFrame(phase: .idle, round: 0, seconds: 3, fraction: 0, phaseStart: 0, phaseEnd: 3)
        }
        if elapsed >= duration {
            return WorkoutFrame(phase: .done, round: rounds, seconds: 0, fraction: 1, phaseStart: duration, phaseEnd: duration)
        }
        if elapsed < readyDuration {
            return make(.ready, 0, 0, readyDuration, elapsed)
        }
        let cycle = pullDuration + restDuration
        let round = Int((elapsed - readyDuration) / cycle) + 1
        let begin = readyDuration + Double(round - 1) * cycle
        if elapsed < begin + pullDuration {
            return make(.pull, round, begin, begin + pullDuration, elapsed)
        }
        return make(.rest, round, begin + pullDuration, begin + cycle, elapsed)
    }

    private static func make(_ phase: WorkoutPhase, _ round: Int, _ start: TimeInterval, _ end: TimeInterval, _ now: TimeInterval) -> WorkoutFrame {
        WorkoutFrame(phase: phase, round: round, seconds: Int(ceil(end - now)),
                     fraction: min(1, max(0, (now - start) / (end - start))), phaseStart: start, phaseEnd: end)
    }
}
