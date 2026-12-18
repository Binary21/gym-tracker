import WidgetKit
import SwiftUI
import AppIntents

@main
struct GymWidgets: WidgetBundle {
    var body: some Widget { SetsWidget() }
}

struct SetsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "sets", provider: Provider()) { WidgetView(entry: $0) }
            .configurationDisplayName("Today's sets")
            .description("Check off sets without opening the app.")
            .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
    }
}

struct Entry: TimelineEntry {
    var date = Date()
    var data: AppData?
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(data: AppData()) }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(Entry(data: Storage.load() ?? AppData()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry(data: Storage.load())], policy: .never))
    }
}

/// Runs in the widget process: flips one set in the shared JSON.
struct ToggleSet: AppIntent {
    static var title: LocalizedStringResource = "Toggle set"
    @Parameter(title: "Day") var day: Int
    @Parameter(title: "Exercise") var ex: String
    @Parameter(title: "Set") var set: Int

    init() {}
    init(day: Int, ex: String, set: Int) { self.day = day; self.ex = ex; self.set = set }

    func perform() async throws -> some IntentResult {
        guard var d = Storage.load(), d.days.indices.contains(day),
              let i = d.days[day].ex.firstIndex(where: { $0.id.uuidString == ex }),
              d.days[day].ex[i].s.indices.contains(set) else { return .result() }
        d.days[day].ex[i].s[set].toggle()
        if d.days[day].ex[i].s[set] { Notify.rest() }
        Storage.save(d)
        return .result()
    }
}

struct WidgetView: View {
    @Environment(\.widgetFamily) var family
    let entry: Entry

    var body: some View {
        content.containerBackground(for: .widget) { Color(.systemBackground) }
    }

    @ViewBuilder var content: some View {
        if let d = entry.data {
            let di = d.tab < 3 ? d.tab : 0
            let day = d.days[di], lock = family == .accessoryRectangular
            let todo = day.ex.filter { $0.s.contains(false) }
            let shown = family == .systemLarge ? day.ex : Array((todo.isEmpty ? day.ex : todo).prefix(lock ? 1 : 3))
            VStack(alignment: .leading, spacing: lock ? 1 : 6) {
                if !lock { Text(day.name).font(.headline).foregroundStyle(Color(hex: day.c)) }
                ForEach(shown) { e in
                    if lock {
                        Text(e.n).font(.headline).lineLimit(1)
                        dots(e, di)
                    } else {
                        HStack { Text(e.n).font(.subheadline).lineLimit(1); Spacer(); dots(e, di) }
                    }
                }
                if !lock { Spacer(minLength: 0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Text(Storage.group == nil ? "Widget can't reach the app's data (no App Group)." : "Open Gym Tracker once to sync.")
                .font(.caption)
        }
    }

    func dots(_ e: Exercise, _ di: Int) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { j in
                Button(intent: ToggleSet(day: di, ex: e.id.uuidString, set: j)) {
                    Image(systemName: e.s[j] ? "checkmark.circle.fill" : "circle")
                        .font(family == .accessoryRectangular ? .body : .title3)
                }
                .buttonStyle(.plain)
                .foregroundStyle(e.s[j] ? Color.accentG : Color.secondary)
            }
        }
    }
}
