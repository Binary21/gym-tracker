import WidgetKit
import SwiftUI
import ActivityKit
import AppIntents

@main
struct GymWidgets: WidgetBundle {
    var body: some Widget { WorkoutLiveActivity() }
}

/// Appears on the Lock Screen only while a workout is started in the app.
struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutAttributes.self) { ctx in
            LiveCard(s: ctx.state)
                .padding(12)
                .activityBackgroundTint(Color(.secondarySystemGroupedBackground))
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { LiveCard(s: ctx.state) }
            } compactLeading: {
                Text("\(ctx.state.sets.filter { $0 }.count)/5").font(.caption.bold()).foregroundStyle(Color.accentG)
            } compactTrailing: {
                LiveRing(end: ctx.state.restEnd)
            } minimal: {
                LiveRing(end: ctx.state.restEnd)
            }
        }
    }
}

struct LiveCard: View {
    let s: WorkoutAttributes.ContentState
    var body: some View {
        ExerciseTop(name: s.name) {
            Button(intent: ToggleRestIntent(exID: s.exID)) { LiveRing(end: s.restEnd) }.buttonStyle(.plain)
        } set: { j in
            Button(intent: ToggleSetIntent(exID: s.exID, set: j)) { SetBox(on: s.sets[j], n: j + 1) }.buttonStyle(.plain)
        }
    }
}

/// Lock Screen can't run app code every second, so the ring uses the system's
/// self-animating timer progress view.
struct LiveRing: View {
    let end: Date?
    var body: some View {
        ZStack {
            if let end, end > .now {
                ProgressView(timerInterval: end.addingTimeInterval(-180)...end, countsDown: true) {
                    EmptyView()
                } currentValueLabel: {
                    EmptyView()
                }
                .progressViewStyle(.circular)
                .tint(Color.accentG)
            } else {
                Circle().stroke(Color(.separator), lineWidth: 2.5)
            }
            Image(systemName: end == nil ? "play.fill" : "stop.fill")
                .font(.system(size: 10))
                .foregroundStyle(end == nil ? Color.secondary : Color.accentG)
        }
        .frame(width: 26, height: 26)
        .padding(4)
    }
}
