import SwiftUI
import ActivityKit
import AppIntents

// Compiled into both the app and the widget extension.

struct WorkoutAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var exID: String, name: String, sets: [Bool], restEnd: Date?
    }
    var day: Int
}

// Live Activity buttons. A LiveActivityIntent runs in the app's process (iOS wakes the app
// in the background), so it can change the app's data directly, with no App Group needed.

struct ToggleSetIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Toggle set"
    static var isDiscoverable = false
    @Parameter(title: "Exercise") var exID: String
    @Parameter(title: "Set") var set: Int

    init() {}
    init(exID: String, set: Int) { self.exID = exID; self.set = set }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET
        Workout.toggle(exID, set)
        #endif
        return .result()
    }
}

struct ToggleRestIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Start or stop rest"
    static var isDiscoverable = false
    @Parameter(title: "Exercise") var exID: String

    init() {}
    init(exID: String) { self.exID = exID }

    @MainActor func perform() async throws -> some IntentResult {
        #if !WIDGET
        let t = RestTimer.shared
        if t.key == nil { t.start(exID) } else { t.stop() }
        #endif
        return .result()
    }
}

/// Top half of an exercise card: muscle drawing, name, rest ring, 5 set boxes.
/// Used by the app and the Lock Screen Live Activity so they look the same.
struct ExerciseTop<Ring: View, SetButton: View>: View {
    let name: String
    @ViewBuilder var ring: () -> Ring
    @ViewBuilder var set: (Int) -> SetButton

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                MuscleFig(name: name)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).fontWeight(.semibold).lineLimit(1)
                    Text(muscle(name).label).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                ring()
            }
            HStack(spacing: 8) { ForEach(0..<5, id: \.self) { set($0) } }
        }
    }
}

let restLength: TimeInterval = 180

/// The rest timer ring, shared by the app and the Lock Screen so both look the same.
/// Lock Screen code can't run every second, so there the moving arc is iOS's
/// self-animating timer view. The app draws its arc itself, so it can turn red when done.
struct RestRing: View {
    let end: Date?          // nil = not running
    var done = false

    var body: some View {
        let col = end == nil ? Color.secondary : done ? Color.red : Color.accentG
        ZStack {
            Circle().stroke(Color(.separator), lineWidth: 2.5)
            if let end, !done, end > .now { arc(end) }
            Image(systemName: end == nil ? "play.fill" : "stop.fill").font(.system(size: 10)).foregroundStyle(col)
        }
        .frame(width: 26, height: 26)
        .padding(4)
    }

    @ViewBuilder func arc(_ end: Date) -> some View {
        #if WIDGET
        ProgressView(timerInterval: end.addingTimeInterval(-restLength)...end, countsDown: true) {
            EmptyView()
        } currentValueLabel: {
            EmptyView()
        }
        .progressViewStyle(.circular)
        .tint(Color.accentG)
        #else
        TimelineView(.animation(minimumInterval: 0.25)) { ctx in
            Circle().trim(from: 1 - max(end.timeIntervalSince(ctx.date), 0) / restLength, to: 1)
                .stroke(Color.accentG, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        #endif
    }
}

struct SetBox: View {
    let on: Bool, n: Int
    var body: some View {
        Text(on ? "✓" : "\(n)").font(.title3.bold())
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(on ? Color.white : Color.secondary)
            .background(on ? Color.accentG : Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
    }
}

extension Color {
    init(hex: String) {
        let v = Int(hex.dropFirst(), radix: 16) ?? 0
        self.init(red: Double(v >> 16 & 255) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
    static let accentG = Color(UIColor {
        $0.userInterfaceStyle == .dark ? UIColor(red: 0.30, green: 0.76, blue: 0.49, alpha: 1)
                                       : UIColor(red: 0.18, green: 0.49, blue: 0.31, alpha: 1)
    })
}
