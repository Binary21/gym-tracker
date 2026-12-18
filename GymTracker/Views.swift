import SwiftUI

struct ContentView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Weekly Gym Tracker").font(.title2.bold())
                    Text("Week: " + (isoFmt.date(from: store.data.start)?.formatted(date: .abbreviated, time: .omitted) ?? store.data.start))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Group {
                    if store.activeDay != nil {
                        Button("End workout") { Workout.end() }.tint(.red)
                    } else if store.data.tab < 3 {
                        Button("Start workout") { Workout.start(store.data.tab) }
                    }
                }
                .buttonStyle(.borderedProminent).font(.footnote.weight(.semibold))
            }
            HStack(spacing: 6) {
                ForEach(0..<4, id: \.self) { i in
                    let on = store.data.tab == i
                    let c = i < 3 ? Color(hex: store.data.days[i].c) : Color(hex: "#6b5bd6")
                    Button { withAnimation { store.data.tab = i } } label: {
                        Text(i < 3 ? store.data.days[i].name : "📈 History")
                            .font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .foregroundStyle(on ? Color.white : Color.primary)
                            .background(on ? c : Color(.secondarySystemGroupedBackground))
                            .overlay(alignment: .bottom) { c.frame(height: 4) }
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }.buttonStyle(.plain)
                }
            }
            TabView(selection: $store.data.tab) {
                ForEach(0..<3, id: \.self) { DayPage(di: $0).tag($0) }
                HistoryView().tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .padding([.horizontal, .top], 14)
        .background(Color(.systemGroupedBackground))
        .onChange(of: phase) { _, p in if p == .active { store.reload() } }
    }
}

struct DayPage: View {
    @EnvironmentObject var store: Store
    let di: Int
    @State private var editing = false

    var body: some View {
        let ex = $store.data.days[di].ex
        if editing {
            List {
                ForEach(ex) { $e in TextField("Exercise name", text: $e.n) }
                    .onMove { ex.wrappedValue.move(fromOffsets: $0, toOffset: $1) }
                    .onDelete { ex.wrappedValue.remove(atOffsets: $0) }
                Section {
                    Button("+ Add exercise") { ex.wrappedValue.append(Exercise(n: "New exercise", w: "", r: "10")) }
                    Button("Done") { editing = false }.bold()
                }
            }
            .environment(\.editMode, .constant(.active))
            .scrollContentBackground(.hidden)
        } else {
            ScrollView {
                VStack(spacing: 10) {
                    let sets = ex.wrappedValue.flatMap(\.s)
                    ProgressView(value: Double(sets.filter { $0 }.count), total: Double(max(sets.count, 1)))
                    ForEach(ex) { $e in ExerciseCard(e: $e) }
                    Button { editing = true } label: {
                        Label("Edit exercises", systemImage: "pencil").font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity).padding(12)
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary, style: StrokeStyle(lineWidth: 1, dash: [4])))
                    }.buttonStyle(.plain)
                }
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }
}

struct ExerciseCard: View {
    @Binding var e: Exercise

    var body: some View {
        VStack(spacing: 10) {
            ExerciseTop(name: e.n) {
                TimerRing(key: e.id.uuidString)
            } set: { j in
                Button { Workout.toggle(e.id.uuidString, j) } label: { SetBox(on: e.s[j], n: j + 1) }.buttonStyle(.plain)
            }
            .sensoryFeedback(.selection, trigger: e.s)
            HStack(spacing: 8) {
                StepField(label: "Weight (lbs)", text: $e.w, step: 5, hint: "0")
                StepField(label: "Reps", text: $e.r, step: 1, hint: "10")
            }
            TextField("Notes", text: $e.note).submitLabel(.done)
                .padding(9).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8))
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// − [typed value] + ; steppers change every number in the text, so "10,8,8" works.
struct StepField: View {
    let label: String
    @Binding var text: String
    let step: Double
    let hint: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary).padding(.leading, 4)
            HStack(spacing: 2) {
                button("minus", -step)
                TextField(hint, text: $text).multilineTextAlignment(.center)
                    .keyboardType(.numbersAndPunctuation).submitLabel(.done)
                button("plus", step)
            }
            .padding(4).background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    func button(_ icon: String, _ d: Double) -> some View {
        Button { text = bump(text, d) } label: {
            Image(systemName: icon).frame(width: 34, height: 34)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
        }.buttonStyle(.plain)
    }
}

/// Ring that shrinks clockwise over 3 min. Tap: start / stop.
struct TimerRing: View {
    let key: String
    @EnvironmentObject var timer: RestTimer

    var body: some View {
        let on = timer.key == key
        Button { timer.toggle(key) } label: {
            TimelineView(.animation(minimumInterval: 0.25, paused: !on || timer.done)) { ctx in
                let f = !on ? 1 : timer.done ? 0 : max(timer.end.timeIntervalSince(ctx.date), 0) / RestTimer.length
                let col = !on ? Color.secondary : timer.done ? Color.red : Color.accentG
                ZStack {
                    Circle().stroke(Color(.separator), lineWidth: 2.5)
                    Circle().trim(from: 1 - f, to: 1)
                        .stroke(col, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: on ? "stop.fill" : "play.fill").font(.system(size: 10)).foregroundStyle(col)
                }
                .frame(width: 26, height: 26).padding(4)
                .scaleEffect(on && timer.done ? 1.15 : 1)
                .animation(on && timer.done ? .easeInOut(duration: 0.3).repeatCount(7, autoreverses: true) : .default, value: timer.done)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Rest timer")
    }
}

func bump(_ v: String, _ d: Double) -> String {
    guard v.contains(#/\d/#) else { return fmt(max(0, d)) }
    return v.replacing(#/\d+(\.\d+)?/#) { m in fmt(max(0, ((Double(m.output.0) ?? 0) + d) * 10).rounded() / 10) }
}

func fmt(_ x: Double) -> String { String(format: "%g", x) }
