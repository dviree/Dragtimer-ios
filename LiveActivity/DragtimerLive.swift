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

// The system-rendered timer must use the current phase's absolute date range.
private func phaseTint(_ phase: WorkoutPhase) -> Color {
    switch phase {
    case .ready, .rest: return Color(red: 1.0, green: 0.34, blue: 0.39)
    case .pull, .done: return Color(red: 0.30, green: 0.88, blue: 0.42)
    case .idle: return .mint
    }
}

private func phaseCaption(_ phase: WorkoutPhase) -> String {
    switch phase {
    case .ready: return "Redo"
    case .pull: return "Dra"
    case .rest: return "Vila"
    case .done: return "Klar"
    case .idle: return "Redo"
    }
}

struct DragtimerLive: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { context in
            let tint = phaseTint(context.state.phase)
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label("Dragtimer", systemImage: "timer")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    if context.state.round > 0 && !context.isStale {
                        Text("Drag \(context.state.round) av 3").font(.caption)
                    }
                }
                if context.isStale {
                    Label("Pass klart", systemImage: "checkmark.circle.fill")
                        .font(.title3.bold())
                        .foregroundStyle(phaseTint(.done))
                } else {
                    HStack {
                        Text(phaseCaption(context.state.phase))
                            .font(.title2.bold())
                        Spacer()
                        Countdown(interval: context.state.phaseInterval, size: 34).frame(width: 108)
                    }
                    .foregroundStyle(tint)
                    ProgressView(timerInterval: context.state.phaseInterval, countsDown: false)
                        .tint(tint)
                }
            }
            .padding(16)
            .activityBackgroundTint(Color(red: 0.10, green: 0.18, blue: 0.17))
            .activitySystemActionForegroundColor(.white)
            .foregroundStyle(.white)
        } dynamicIsland: { context in
            let tint = phaseTint(context.isStale ? .done : context.state.phase)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Dragtimer", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if context.isStale {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(tint)
                    } else {
                        Countdown(interval: context.state.phaseInterval, size: 25)
                            .frame(width: 76)
                            .foregroundStyle(tint)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.isStale {
                        Text("Pass klart").font(.headline).foregroundStyle(tint)
                    } else {
                        VStack(spacing: 6) {
                            HStack {
                                Text(phaseCaption(context.state.phase))
                                    .font(.title3.bold())
                                    .foregroundStyle(tint)
                                Spacer()
                                if context.state.round > 0 {
                                    Text("Drag \(context.state.round)/3")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            ProgressView(timerInterval: context.state.phaseInterval, countsDown: false)
                                .tint(tint)
                        }
                    }
                }
            } compactLeading: {
                Text(context.isStale ? "Klar" : phaseCaption(context.state.phase))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            } compactTrailing: {
                if context.isStale {
                    Image(systemName: "checkmark").foregroundStyle(tint)
                } else {
                    Countdown(interval: context.state.phaseInterval, size: 15)
                        .frame(width: 42)
                        .foregroundStyle(tint)
                }
            } minimal: {
                if context.isStale {
                    Image(systemName: "checkmark").foregroundStyle(tint)
                } else {
                    Countdown(interval: context.state.phaseInterval, size: 11)
                        .frame(width: 32)
                        .foregroundStyle(tint)
                }
            }
            .keylineTint(tint)
        }
    }
}

private struct DragtimerQuickEntry: TimelineEntry {
    let date: Date
}
private struct DragtimerQuickProvider: TimelineProvider {
    func placeholder(in context: Context) -> DragtimerQuickEntry { .init(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (DragtimerQuickEntry) -> Void) {
        completion(.init(date: .now))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<DragtimerQuickEntry>) -> Void) {
        completion(Timeline(entries: [.init(date: .now)], policy: .never))
    }
}
private struct DragtimerQuickWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DragtimerQuickWidget", provider: DragtimerQuickProvider()) { _ in
            if #available(iOS 17.0, *) {
                quickView.containerBackground(Color(red: 0.10, green: 0.18, blue: 0.17), for: .widget)
            } else {
                quickView.padding().background(Color(red: 0.10, green: 0.18, blue: 0.17))
            }
        }
        .configurationDisplayName("Dragtimer")
        .description("Öppna dagens dragövning.")
        .supportedFamilies([.systemSmall])
    }
    private var quickView: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "timer").foregroundStyle(.mint)
            Text("Dragtimer").font(.headline).foregroundStyle(.white)
            Text("Starta övning").font(.caption).foregroundStyle(.white.opacity(0.8))
            Text("09 · 13 · 19").font(.caption2).foregroundStyle(.mint)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

@main
struct DragtimerWidgetBundle: WidgetBundle {
    var body: some Widget {
        DragtimerLive()
        DragtimerQuickWidget()
    }
}
