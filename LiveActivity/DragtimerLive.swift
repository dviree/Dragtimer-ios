import ActivityKit
import SwiftUI
import WidgetKit

private struct Countdown: View {
    let interval: ClosedRange<Date>
    var size: CGFloat = 24
    var alignment: Alignment = .trailing

    var body: some View {
        Text(timerInterval: interval, countsDown: true, showsHours: false)
            .font(.system(size: size, weight: .semibold, design: .rounded))
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: .infinity, alignment: alignment)
    }
}

struct DragtimerLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { context in
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Dragtimer", systemImage: "timer")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if context.isStale {
                        Text("Pass klart").font(.headline)
                    } else {
                        Countdown(interval: context.state.sessionInterval, size: 26).frame(width: 84)
                    }
                }
                if !context.isStale {
                    HStack {
                        Text(context.state.phase.title).font(.title3.bold())
                        if context.state.round > 0 {
                            Text("· Drag \(context.state.round) av 3").font(.caption)
                        }
                        Spacer()
                        Countdown(interval: context.state.phaseInterval, size: 20).frame(width: 60)
                    }
                    ProgressView(timerInterval: context.state.sessionInterval, countsDown: false)
                        .tint(Color(red: 0.33, green: 0.72, blue: 0.62))
                }
            }
            .padding(16)
            .activityBackgroundTint(Color(red: 0.10, green: 0.18, blue: 0.17))
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Dragtimer", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(interval: context.state.sessionInterval, size: 24).frame(width: 66)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.isStale {
                        Text("Pass klart").font(.headline)
                    } else {
                        VStack(spacing: 6) {
                            HStack {
                                Text(context.state.phase.title).font(.headline)
                                if context.state.round > 0 {
                                    Text("Drag \(context.state.round)/3").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Countdown(interval: context.state.phaseInterval, size: 20).frame(width: 60)
                            }
                            ProgressView(timerInterval: context.state.sessionInterval, countsDown: false).tint(.mint)
                        }
                    }
                }
            } compactLeading: {
                Image(systemName: context.isStale ? "checkmark" : "timer").foregroundStyle(.mint)
            } compactTrailing: {
                Countdown(interval: context.state.sessionInterval, size: 15).frame(width: 42)
            } minimal: {
                Image(systemName: context.isStale ? "checkmark" : "timer").foregroundStyle(.mint)
            }
            .keylineTint(.mint)
        }
    }
}

@main
struct DragtimerWidgetBundle: WidgetBundle {
    var body: some Widget { DragtimerLive() }
}
