import SwiftUI
import ActivityKit
import UserNotifications

@main
struct GymTrackerApp: App {
    @StateObject private var store = Store.shared
    @StateObject private var timer = RestTimer.shared

    init() {
        UNUserNotificationCenter.current().delegate = NotifDelegate.shared
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    var body: some Scene {
        WindowGroup {
            ContentView().environmentObject(store).environmentObject(timer).tint(.accentG)
        }
    }
}

/// Show the "Rest over" banner + sound even while the app is open.
final class NotifDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotifDelegate()
    func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

@MainActor
final class Store: ObservableObject {
    static let shared = Store()
    @Published var data: AppData { didSet { Storage.save(data); Workout.refresh() } }
    @Published var activeDay = Workout.activity?.attributes.day

    private init() {
        var d = Storage.load() ?? AppData()
        d.rollWeek()
        data = d
    }

    /// On returning to the app: roll over if it's a new week, and notice if the Live Activity was dismissed.
    func reload() {
        var d = data
        d.rollWeek()
        if d != data { data = d }
        activeDay = Workout.activity?.attributes.day
    }
}

/// 3-minute rest timer. A local notification covers the locked/background case;
/// haptics fire when it ends with the app open.
@MainActor
final class RestTimer: ObservableObject {
    static let shared = RestTimer()
    static let length: TimeInterval = 180
    @Published private(set) var key: String?
    @Published private(set) var done = false
    private(set) var end = Date()
    private var task: Task<Void, Never>?

    func toggle(_ k: String) { if key == k { stop() } else { start(k) } }

    func start(_ k: String) {
        task?.cancel(); Notify.cancel()
        key = k; done = false; end = .now + Self.length
        Notify.rest()
        Workout.refresh()
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.length))
            guard !Task.isCancelled else { return }
            self?.done = true
            let haptic = UINotificationFeedbackGenerator()
            for _ in 0..<3 { haptic.notificationOccurred(.warning); try? await Task.sleep(for: .milliseconds(450)) }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self?.stop() }
        }
    }

    func stop() {
        task?.cancel(); Notify.cancel()
        key = nil; done = false
        Workout.refresh()
    }
}

/// The Lock Screen Live Activity shown while a workout is running.
/// It shows one exercise at a time and moves on once all 5 sets are checked.
@MainActor
enum Workout {
    private static var focus: String?

    static var activity: Activity<WorkoutAttributes>? {
        Activity<WorkoutAttributes>.activities.first { $0.activityState == .active }
    }

    static func start(_ day: Int) {
        end()
        focus = nil
        guard let s = state(day) else { return }
        _ = try? Activity.request(attributes: WorkoutAttributes(day: day), content: .init(state: s, staleDate: nil))
        Store.shared.activeDay = activity?.attributes.day
    }

    static func end() {
        for a in Activity<WorkoutAttributes>.activities { Task { await a.end(nil, dismissalPolicy: .immediate) } }
        Store.shared.activeDay = nil
    }

    static func toggle(_ id: String, _ j: Int) {
        let store = Store.shared
        for di in store.data.days.indices {
            guard let i = store.data.days[di].ex.firstIndex(where: { $0.id.uuidString == id }) else { continue }
            focus = id
            store.data.days[di].ex[i].s[j].toggle()
            if store.data.days[di].ex[i].s[j] { RestTimer.shared.start(id) }
            return
        }
    }

    static func refresh() {
        guard let a = activity, let s = state(a.attributes.day) else { return }
        let ex = Store.shared.data.days[a.attributes.day].ex
        if ex.allSatisfy({ !$0.s.contains(false) }) {       // whole workout done
            Task { await a.end(.init(state: s, staleDate: nil), dismissalPolicy: .after(.now + 60)) }
            Store.shared.activeDay = nil
        } else if s != a.content.state {
            Task { await a.update(.init(state: s, staleDate: nil)) }
        }
    }

    private static func state(_ day: Int) -> WorkoutAttributes.ContentState? {
        let ex = Store.shared.data.days[day].ex
        guard !ex.isEmpty else { return nil }
        var i = ex.firstIndex { $0.id.uuidString == (focus ?? activity?.content.state.exID) } ?? 0
        if !ex[i].s.contains(false),
           let next = ex.indices.map({ (i + $0) % ex.count }).first(where: { ex[$0].s.contains(false) }) { i = next }
        focus = ex[i].id.uuidString
        let t = RestTimer.shared
        return .init(exID: ex[i].id.uuidString, name: ex[i].n, sets: ex[i].s, restEnd: t.key == nil ? nil : t.end)
    }
}
