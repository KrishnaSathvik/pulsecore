import SwiftUI
import WatchConnectivity
import WidgetKit
import PulseEngine

@main struct PulseCoreWatchApp: App {
    @State private var link = PhoneLink()
    @WKApplicationDelegateAdaptor(WristDelegate.self) private var delegate
    var body: some Scene { WindowGroup { WristView().environment(link).environment(WristDelegate.workout).task { link.start(); await WristDelegate.workout.bringBack()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-run"), !WristDelegate.workout.running { await WristDelegate.workout.begin(.run, "Run", "figure.run") }
        #endif
    } } }
}
/// The watch calls this when it opened the app again because a workout was still running.
final class WristDelegate: NSObject, WKApplicationDelegate {
    static let workout = WristWorkout()
    func handleActiveWorkoutRecovery() { Task { await Self.workout.bringBack() } }
}

/// Gets today's results from the phone and sends check-ins back.
@Observable final class PhoneLink: NSObject, WCSessionDelegate {
    var glance: Glance? = Glance.load()
    func start() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-example") { let f = DateFormatter(); f.locale = .init(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH:mm"; let n = f.date(from: "2026-12-30T07:24")!, (d, r) = Example.make(now: n, calendar: .current); var g = Glance(Analysis(data: d, records: r, calendar: .current, now: n), example: true); g.day = Day(.now, .current).n; glance = g; return }
        #endif
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self; WCSession.default.activate()
    }
    func send(_ n: WatchNote) { guard let d = try? JSONEncoder().encode(n) else { return }; WCSession.default.transferUserInfo(["note": d]) }
    private func take(_ d: Data) {
        if d.isEmpty { glance = nil; Glance.remove() } else if let g = try? JSONDecoder().decode(Glance.self, from: d) { glance = g; g.save() }
        WidgetCenter.shared.reloadAllTimelines()
    }
    nonisolated func session(_ s: WCSession, activationDidCompleteWith st: WCSessionActivationState, error: Error?) { if let d = s.receivedApplicationContext["glance"] as? Data { Task { @MainActor in self.take(d) } } }
    nonisolated func session(_ s: WCSession, didReceiveApplicationContext c: [String: Any]) { if let d = c["glance"] as? Data { Task { @MainActor in self.take(d) } } }
}

struct WristView: View {
    @Environment(PhoneLink.self) private var link
    @Environment(WristWorkout.self) private var workout
    @State private var page = ProcessInfo.processInfo.arguments.firstIndex(of: "-page").flatMap { Int(ProcessInfo.processInfo.arguments[$0 + 1]) } ?? 0
    var body: some View {
        if workout.running { LiveWrist() }
        else {
            TabView(selection: $page) { WristToday().tag(0); WristNight().tag(1); WristStart().tag(2); WristCheckIn().tag(3) }.tabViewStyle(.verticalPage).onChange(of: workout.note) { _, n in if n != nil { page = 2 } }
        }
    }
}
struct WristToday: View {
    @Environment(PhoneLink.self) private var link
    var body: some View {
        let g = link.glance
        Group {
            if let g, g.isToday() {
                VStack(spacing: 3) {
                    ZStack {
                        if let r = g.recovery, g.numbers {
                            Circle().trim(from: 0.12, to: 0.88).stroke(.white.opacity(0.2), style: .init(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(90))
                            Circle().trim(from: 0.12, to: 0.12 + 0.76 * Double(r) / 100).stroke(LinearGradient(colors: [Tone.recovery.mark, Tone.recovery.soft], startPoint: .bottom, endPoint: .top), style: .init(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(90))
                            VStack(spacing: -4) { Text("\(r)").font(.system(size: 46, weight: .bold)); Text("Recovery").font(.caption2.weight(.semibold)).opacity(0.9) }
                        } else { Image(systemName: "leaf.fill").font(.system(size: 44)).foregroundStyle(Tone.recovery.mark) }
                    }.frame(maxHeight: 104)
                    Text(g.short).font(.headline)
                    if let l = g.usualLow, let h = g.usualHigh, g.numbers { Text("Usual \(l) to \(h)").font(.caption2).opacity(0.86) } else { Text(g.why).font(.caption2).opacity(0.86).multilineTextAlignment(.center).lineLimit(3) }
                }
            } else { VStack(spacing: 8) { Image(systemName: "iphone").font(.title2); Text("Open PulseCore on your iPhone").font(.headline).multilineTextAlignment(.center); Text("Today shows up here after that.").font(.caption2).opacity(0.86).multilineTextAlignment(.center) } }
        }.foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity).containerBackground(Tone.recovery.field, for: .tabView).navigationTitle("Today")
    }
}
struct WristNight: View {
    @Environment(PhoneLink.self) private var link
    var body: some View {
        let g = link.glance
        VStack(alignment: .leading, spacing: 4) {
            Label("Sleep", systemImage: "moon.stars.fill").font(.footnote.weight(.semibold)).opacity(0.9)
            if let g, g.isToday(), let s = g.sleep {
                Text(Words(calendar: .current).hm(s)).font(.title.weight(.bold)); Text(g.sleepWord ?? "").font(.caption)
                WristStages(bits: g.night).frame(height: 40).padding(.top, 2)
                HStack { Text(g.asleepAt ?? ""); Spacer(); Text(g.upAt ?? "") }.font(.system(size: 11, weight: .medium)).opacity(0.86)
                if let b = g.bedtime { Text("Lights out \(b)").font(.caption.weight(.semibold)).padding(.top, 2) }
            } else { Text("No night yet").font(.title3.weight(.bold)); Text("Wear your watch to bed.").font(.caption) }
        }.foregroundStyle(.white).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).padding(.horizontal, 8).containerBackground(Tone.sleep.field, for: .tabView)
    }
}
struct WristStages: View {
    let bits: [Glance.Bit]
    var body: some View { GeometryReader { g in ForEach(Array(bits.enumerated()), id: \.offset) { _, b in let s = SleepStage(rawValue: b.stage) ?? .asleep, r: CGFloat = s == .awake ? 0 : s == .rem ? 1 : s == .deep ? 3 : 2, c = s == .awake ? StageInk.awake : s == .rem ? StageInk.rem : s == .deep ? StageInk.deep : StageInk.light, h = g.size.height / 4.4; RoundedRectangle(cornerRadius: 2.5).fill(c[1]).frame(width: max(1.5, g.size.width * CGFloat(b.to - b.from) - 0.7), height: h).offset(x: g.size.width * CGFloat(b.from), y: r * (g.size.height - h) / 3) } }.accessibilityHidden(true) }
}
struct WristStart: View {
    @Environment(WristWorkout.self) private var workout
    private let list: [(Activity, String, String)] = [(.walk, "Walk", "figure.walk"), (.run, "Run", "figure.run"), (.cycle, "Bike ride", "figure.outdoor.cycle"), (.strength, "Strength", "dumbbell.fill"), (.hike, "Hike", "figure.hiking"), (.intervals, "Intervals", "figure.highintensity.intervaltraining"), (.yoga, "Yoga", "figure.yoga"), (.other, "Other", "figure.mixed.cardio")]
    var body: some View {
        ScrollView { VStack(alignment: .leading, spacing: 6) {
            if let p = workout.note ?? workout.problem { Text(p).font(.caption).padding(9).frame(maxWidth: .infinity, alignment: .leading).background(.white.opacity(0.15), in: .rect(cornerRadius: 12)) }
            Text("Start a workout").font(.headline).padding(.bottom, 2)
            ForEach(list, id: \.1) { a, n, s in Button { Task { await workout.begin(a, n, s) } } label: { Label(n, systemImage: s).font(.headline).frame(maxWidth: .infinity, alignment: .leading) }.buttonStyle(.bordered).tint(.white) }
        } }.foregroundStyle(.white).containerBackground(Tone.training.field, for: .tabView)
    }
}
struct WristCheckIn: View {
    @Environment(PhoneLink.self) private var link
    @State private var feel: Int?
    @State private var sent = false
    @State private var done: [String: Bool] = [:]
    var body: some View {
        ScrollView { VStack(spacing: 8) {
            Text(sent ? "Saved to your iPhone" : "How do you feel?").font(.headline)
            HStack(spacing: 5) { ForEach([(1, "cloud.rain.fill", "Rough"), (2, "cloud.sun.fill", "Okay"), (3, "sun.max.fill", "Good")], id: \.0) { n, s, l in Button { feel = n; send() } label: { VStack(spacing: 3) { Image(systemName: s).font(.title3); Text(l).font(.system(size: 11, weight: .semibold)) }.frame(maxWidth: .infinity, minHeight: 58).background(.white.opacity(feel == n ? 0.38 : 0.15), in: .rect(cornerRadius: 14)) }.buttonStyle(.plain) } }
            if let h = link.glance?.habits, !h.isEmpty { Text("What did you do today?").font(.caption.weight(.semibold)).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 4); ForEach(h.sorted { $0.value < $1.value }, id: \.key) { k, v in Button { done[k] = !(done[k] ?? false); send() } label: { HStack { Text(v).font(.footnote.weight(.medium)).multilineTextAlignment(.leading); Spacer(); Image(systemName: done[k] == true ? "checkmark.circle.fill" : "circle") }.padding(9).background(.white.opacity(0.13), in: .rect(cornerRadius: 12)) }.buttonStyle(.plain) } }
        }.padding(.horizontal, 6) }.foregroundStyle(.white).containerBackground(Tone.pattern.field, for: .tabView)
    }
    private func send() { link.send(.init(day: Day(.now, .current).n, feeling: feel, energy: nil, habits: done)); sent = true }
}
