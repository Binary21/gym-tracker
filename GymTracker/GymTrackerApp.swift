import SwiftUI
import UserNotifications

@main
struct GymTrackerApp: App {
    @StateObject private var store = Store()
    @StateObject private var timer = RestTimer()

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

final class Store: ObservableObject {
    @Published var data = Storage.load() ?? AppData() { didSet { Storage.save(data) } }

    func reload() { if let d = Storage.load(), d != data { data = d } }

    func newWeek() {
        var d = data
        d.hist.append(d.snapshot())
        for i in d.days.indices { for j in d.days[i].ex.indices { d.days[i].ex[j].s = Array(repeating: false, count: 5) } }
        d.start = mondayISO()
        data = d
    }
}

/// 3-minute rest timer. A local notification covers the locked/background case;
/// haptics fire when it ends with the app open.
@MainActor
final class RestTimer: ObservableObject {
    static let length: TimeInterval = 180
    @Published private(set) var key: String?
    @Published private(set) var done = false
    private(set) var end = Date()
    private var task: Task<Void, Never>?

    func toggle(_ k: String) { if key == k { stop() } else { start(k) } }

    func start(_ k: String) {
        stop()
        key = k; end = .now + Self.length
        Notify.rest()
        task = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.length))
            guard !Task.isCancelled else { return }
            self?.done = true
            let haptic = UINotificationFeedbackGenerator()
            for _ in 0..<3 { haptic.notificationOccurred(.warning); try? await Task.sleep(for: .milliseconds(450)) }
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { self?.key = nil; self?.done = false }
        }
    }

    func stop() { task?.cancel(); key = nil; done = false; Notify.cancel() }
}
