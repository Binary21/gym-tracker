import SwiftUI
import WidgetKit
import UserNotifications

// Shared by the app and the widget.

struct Exercise: Codable, Equatable, Identifiable {
    var id = UUID()
    var n: String, w: String, r: String, note = ""
    var s = [Bool](repeating: false, count: 5)
}

struct Day: Codable, Equatable { var name: String, c: String, ex: [Exercise] }

/// One finished week: weight per exercise name + sets done.
struct Snap: Codable, Equatable { var start: String, w: [String: String], done: Int, tot: Int }

struct AppData: Codable, Equatable {
    var start = mondayISO(), tab = 0, hist: [Snap] = [], days = defaultDays

    func snapshot() -> Snap {
        let all = days.flatMap(\.ex)
        return Snap(start: start,
                    w: Dictionary(all.map { ($0.n, $0.w) }, uniquingKeysWith: { _, b in b }),
                    done: all.flatMap(\.s).filter { $0 }.count, tot: all.count * 5)
    }
}

private func mk(_ n: String, _ w: String, _ r: String, _ note: String = "") -> Exercise {
    Exercise(n: n, w: w, r: r, note: note)
}

let defaultDays = [
    Day(name: "Arm Day", c: "#4a6fa5", ex: [mk("Bicep Curls", "40", "10"), mk("Tricep Extensions", "65", "15"), mk("Inclined Dumbbell Curl", "25", "10"), mk("Overhead Tricep Extensions", "50", "10"), mk("Hammer Curl", "25", "10,8,8,8"), mk("Cable Lateral Raise", "12", "5")]),
    Day(name: "Leg Day", c: "#7a9a3f", ex: [mk("Leg Extensions", "190", "10", "Knee pain on last set, work through"), mk("Seated Leg Curl", "195", "10"), mk("Calf Raises", "150", "10,15,15,20,20"), mk("Seated Leg Press", "360", "10"), mk("45 degree back extensions", "10", "10"), mk("Lat Pulldowns", "120", "10")]),
    Day(name: "Chest & Shoulders", c: "#a8453f", ex: [mk("ISO Lateral Shoulder Press", "80", "10"), mk("ISO Lateral Chest Press", "80", "10", "First set at 25lbs"), mk("Pectoral Fly", "145", "10"), mk("Rear Deltoid Fly", "105", "10"), mk("ISO Lateral Row", "100", "15", "One arm at a time"), mk("Bench Press", "245", "5", "Incline from 135lbs")]),
]

let isoFmt: DateFormatter = {
    let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; return f
}()

func mondayISO() -> String {
    let cal = Calendar(identifier: .gregorian), now = Date()
    let back = (cal.component(.weekday, from: now) + 5) % 7
    return isoFmt.string(from: cal.date(byAdding: .day, value: -back, to: now)!)
}

// MARK: - Storage: JSON in Documents, mirrored to the App Group container for the widget.

enum Storage {
    static let isWidget = Bundle.main.bundlePath.hasSuffix(".appex")

    /// Sideloaders rename App Groups (e.g. add your team ID), so read the real one at runtime.
    static let groupID: String? = {
        if let g = (Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String])?.first { return g }
        if let u = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
           let s = try? String(contentsOf: u, encoding: .isoLatin1),
           let a = s.range(of: "<?xml"), let b = s.range(of: "</plist>"),
           let p = try? PropertyListSerialization.propertyList(from: Data(s[a.lowerBound..<b.upperBound].utf8), format: nil) as? [String: Any],
           let g = ((p["Entitlements"] as? [String: Any])?["com.apple.security.application-groups"] as? [String])?.first {
            return g
        }
        return "group.com.gymtracker.app"
    }()

    /// nil = no usable App Group, so the widget can't see the app's data.
    static let group: URL? = {
        guard let id = groupID,
              let u = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id),
              FileManager.default.isWritableFile(atPath: u.path) else { return nil }
        return u.appending(path: "gym.json")
    }()

    static let docs = URL.documentsDirectory.appending(path: "gym.json")
    static var urls: [URL] { (isWidget ? [] : [docs]) + (group.map { [$0] } ?? []) }

    /// Loads whichever copy was written most recently (the widget may have changed it).
    static func load() -> AppData? {
        let newest = urls.filter { FileManager.default.fileExists(atPath: $0.path) }.max { modified($0) < modified($1) }
        return newest.flatMap { try? JSONDecoder().decode(AppData.self, from: Data(contentsOf: $0)) }
    }

    static func save(_ d: AppData) {
        guard let json = try? JSONEncoder().encode(d) else { return }
        urls.forEach { try? json.write(to: $0, options: .atomic) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func modified(_ u: URL) -> Date {
        (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }
}

enum Notify {
    static func rest() {
        let c = UNMutableNotificationContent()
        c.title = "Rest over"; c.body = "Time for your next set."; c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "rest", content: c,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 180, repeats: false)))
    }
    static func cancel() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest"]) }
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
