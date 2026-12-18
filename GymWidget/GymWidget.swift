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
                RestRing(end: ctx.state.restEnd)
            } minimal: {
                RestRing(end: ctx.state.restEnd)
            }
        }
    }
}

struct LiveCard: View {
    let s: WorkoutAttributes.ContentState
    var body: some View {
        ExerciseTop(name: s.name) {
            Button(intent: ToggleRestIntent(exID: s.exID)) { RestRing(end: s.restEnd) }.buttonStyle(.plain)
        } set: { j in
            Button(intent: ToggleSetIntent(exID: s.exID, set: j)) { SetBox(on: s.sets[j], n: j + 1) }.buttonStyle(.plain)
        }
    }
}

