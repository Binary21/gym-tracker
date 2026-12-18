import Foundation
import UserNotifications

struct Exercise: Codable, Equatable, Identifiable {
    var id = UUID()
    var n: String, w: String, r: String, note = ""
    var s = [Bool](repeating: false, count: 5)
}

struct Day: Codable, Equatable { var name: String, c: String, ex: [Exercise] }

/// One finished week: weight per exercise name + sets done.
struct Snap: Codable, Equatable { var start: String, w: [String: String], done: Int, tot: Int }

struct AppData: Codable, Equatable {
    var start = weekStartISO(), tab = 0, hist: [Snap] = [], days = defaultDays

    func snapshot() -> Snap {
        let all = days.flatMap(\.ex)
        return Snap(start: start,
                    w: Dictionary(all.map { ($0.n, $0.w) }, uniquingKeysWith: { _, b in b }),
                    done: all.flatMap(\.s).filter { $0 }.count, tot: all.count * 5)
    }

    /// A new week starts every Sunday: save last week to history and clear the boxes.
    mutating func rollWeek() {
        let now = weekStartISO()
        guard now > start else { return }
        hist.append(snapshot())
        for i in days.indices { for j in days[i].ex.indices { days[i].ex[j].s = Array(repeating: false, count: 5) } }
        start = now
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

/// The most recent Sunday (today if it's Sunday).
func weekStartISO() -> String {
    let cal = Calendar(identifier: .gregorian), now = Date()
    let back = cal.component(.weekday, from: now) - 1
    return isoFmt.string(from: cal.date(byAdding: .day, value: -back, to: now)!)
}

/// JSON file in the app's Documents folder.
enum Storage {
    static let url = URL.documentsDirectory.appending(path: "gym.json")
    static func load() -> AppData? { try? JSONDecoder().decode(AppData.self, from: Data(contentsOf: url)) }
    static func save(_ d: AppData) { try? JSONEncoder().encode(d).write(to: url, options: .atomic) }
}

enum Notify {
    static func rest() {
        let c = UNMutableNotificationContent()
        c.title = "Rest over"; c.body = "Time for your next set."; c.sound = .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: "rest", content: c,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: RestTimer.length, repeats: false)))
    }
    static func cancel() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["rest"]) }
}
