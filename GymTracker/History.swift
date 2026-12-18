import SwiftUI
import Charts

struct HistoryView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        let all = store.data.hist + [store.data.snapshot()]
        let recent = Array(all.suffix(12).enumerated())
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if store.data.hist.isEmpty {
                    Text("History builds each time you tap New week. This week is the latest point.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                card {
                    Text("Sets completed").bold()
                    Chart(recent, id: \.offset) { item in
                        let w = item.element
                        let pct = w.tot > 0 ? Int((Double(w.done) / Double(w.tot) * 100).rounded()) : 0
                        BarMark(x: .value("Week", String(item.offset)), y: .value("Done", pct))
                            .foregroundStyle(Color.accentG)
                            .annotation(position: .top) { Text("\(pct)%").font(.caption2).foregroundStyle(.secondary) }
                    }
                    .chartYScale(domain: 0...115).chartYAxis(.hidden)
                    .chartXAxis {
                        AxisMarks { v in
                            AxisValueLabel { Text(short(recent[Int(v.as(String.self) ?? "") ?? 0].element.start)) }
                        }
                    }
                    .frame(height: 120)
                }
                ForEach(exerciseNames, id: \.self) { name in
                    let p = all.compactMap { $0.w[name].flatMap(num) }
                    if let last = p.last {
                        card {
                            HStack {
                                Text(name).bold()
                                Spacer()
                                Text(delta(p)).font(.footnote.weight(.semibold)).foregroundStyle(Color.accentG)
                            }
                            Text("\(fmt(last)) lbs now · \(p.count) wk\(p.count > 1 ? "s" : "")").font(.caption).foregroundStyle(.secondary)
                            if p.count > 1 {
                                Chart(Array(p.enumerated()), id: \.offset) { item in
                                    LineMark(x: .value("Week", item.offset), y: .value("lbs", item.element))
                                        .foregroundStyle(Color.accentG).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                                    if item.offset == p.count - 1 {
                                        PointMark(x: .value("Week", item.offset), y: .value("lbs", item.element)).foregroundStyle(Color.accentG)
                                    }
                                }
                                .chartXAxis(.hidden).chartYAxis(.hidden)
                                .chartYScale(domain: .automatic(includesZero: false))
                                .frame(height: 50)
                            }
                        }
                    }
                }
                Text(Storage.group == nil
                     ? "Widget sync: OFF. No App Group, so the widget can't see your data."
                     : "Widget sync: ON (\(Storage.groupID ?? ""))")
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.bottom, 30)
        }
    }

    var exerciseNames: [String] {
        var seen = Set<String>()
        return store.data.days.flatMap(\.ex).map(\.n).filter { seen.insert($0).inserted }
    }

    func delta(_ p: [Double]) -> String {
        guard let first = p.first, let last = p.last, p.count > 1 else { return "" }
        let d = ((last - first) * 10).rounded() / 10
        return d == 0 ? "no change" : (d > 0 ? "+" : "") + fmt(d) + " lbs"
    }

    func card<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 4, content: content)
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Leading number of a field like "25" or "10,8,8".
func num(_ s: String) -> Double? { s.firstMatch(of: #/\d+(\.\d+)?/#).flatMap { Double($0.output.0) } }

/// "2026-12-14" -> "12/14"
func short(_ iso: String) -> String {
    let p = iso.split(separator: "-").compactMap { Int($0) }
    return p.count == 3 ? "\(p[1])/\(p[2])" : iso
}
