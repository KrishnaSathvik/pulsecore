import WidgetKit
import SwiftUI
import ActivityKit
import PulseEngine

@main struct PulseCoreWidgets: WidgetBundle {
    var body: some Widget { RecoveryWidget(); SleepWidget(); EnergyWidget(); LiveWorkout() }
}

nonisolated struct Moment: TimelineEntry { let date: Date, glance: Glance?, sample: Bool }
nonisolated struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Moment { .init(date: .now, glance: .sample, sample: true) }
    func getSnapshot(in context: Context, completion: @escaping (Moment) -> Void) { completion(.init(date: .now, glance: context.isPreview ? .sample : Glance.load(), sample: context.isPreview)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Moment>) -> Void) {
        let g = Glance.load(), now = Date.now, half = (0..<16).map { now.addingTimeInterval(Double($0) * 1800) }
        let night = Calendar.current.startOfDay(for: now).addingTimeInterval(86_400 + 60)
        completion(.init(entries: (half.filter { $0 < night } + [night]).map { .init(date: $0, glance: g, sample: false) }, policy: .after(night.addingTimeInterval(4 * 3600))))
    }
}
nonisolated extension Glance {
    /// Shown in the widget gallery only.
    static let sample: Glance = { let (d, r) = Example.make(now: .now, calendar: .current); return Glance(Analysis(data: d, records: r, calendar: .current, now: .now), example: false) }()
}

struct RecoveryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "recovery", provider: Provider()) { RecoveryFace(e: $0).widgetURL(URL(string: "pulsecore://recovery")) }
            .configurationDisplayName("Recovery").description("How rested you are today, in a word and a number.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
struct RecoveryFace: View {
    @Environment(\.widgetFamily) private var size
    let e: Moment
    var body: some View {
        let g = e.glance, fresh = g?.isToday(e.date) ?? false || e.sample
        switch size {
        case .accessoryInline: Text(fresh ? g!.short : "Open PulseCore").containerBackground(.clear, for: .widget)
        case .accessoryCircular:
            Group { if fresh, let g, let r = g.recovery, g.numbers { Gauge(value: Double(r), in: 0...100) { Image(systemName: "leaf.fill") } currentValueLabel: { Text("\(r)") }.gaugeStyle(.accessoryCircular) } else { ZStack { AccessoryWidgetBackground(); Image(systemName: "leaf.fill").font(.title2) } } }.containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) { Label("Recovery", systemImage: "leaf.fill").font(.caption.weight(.semibold)); Text(fresh ? g!.title : "Open PulseCore to see today").font(.headline).lineLimit(2).minimumScaleFactor(0.8); if fresh, let b = g?.sleep { Text("Slept \(Words(calendar: .current).hm(b))").font(.caption) } }.frame(maxWidth: .infinity, alignment: .leading).containerBackground(.clear, for: .widget)
        default:
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Recovery", systemImage: "leaf.fill").font(.footnote.weight(.semibold)).opacity(0.9)
                    Spacer(minLength: 0)
                    if fresh, let g {
                        if let r = g.recovery, g.numbers { Text("\(r)").font(.system(size: 50, weight: .bold)).tracking(-2) }
                        Text(g.short).font(g.recovery == nil || !g.numbers ? .title2.weight(.bold) : .headline).lineLimit(2).minimumScaleFactor(0.7)
                        if let l = g.usualLow, let h = g.usualHigh, g.numbers { Text("Usual \(l) to \(h)").font(.caption.weight(.medium)).opacity(0.86) }
                    } else { Text("Open to see today").font(.headline) }
                    if g?.isExample == true { Text("Example").font(.caption2.weight(.semibold)).opacity(0.8) }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if size == .systemMedium, fresh, let g {
                    VStack(alignment: .leading, spacing: 9) {
                        fact("moon.stars.fill", g.sleep.map { Words(calendar: .current).hm($0) + " asleep" } ?? "No sleep recorded", g.sleepWord)
                        fact("heart.fill", g.rest.map { "\($0) bpm at rest" } ?? "No heart rate", g.restLow.map { "Usual \($0) to \(g.restHigh ?? 0)" })
                        fact("bed.double.fill", g.bedtime.map { "Lights out \($0)" } ?? "No bedtime yet", nil)
                    }.frame(maxWidth: .infinity, alignment: .leading).frame(maxHeight: .infinity)
                }
            }.foregroundStyle(.white).containerBackground(for: .widget) { Tone.recovery.field }
        }
    }
    private func fact(_ s: String, _ t: String, _ d: String?) -> some View { HStack(alignment: .top, spacing: 7) { Image(systemName: s).font(.caption).frame(width: 16).padding(.top, 2); VStack(alignment: .leading, spacing: 0) { Text(t).font(.subheadline.weight(.semibold)); if let d { Text(d).font(.caption2.weight(.medium)).opacity(0.86) } }.lineLimit(1).minimumScaleFactor(0.7) } }
}

struct SleepWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "sleep", provider: Provider()) { SleepFace(e: $0).widgetURL(URL(string: "pulsecore://sleep")) }
            .configurationDisplayName("Sleep").description("Last night, from falling asleep to waking up.").supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}
struct SleepFace: View {
    @Environment(\.widgetFamily) private var size
    let e: Moment
    var body: some View {
        let g = e.glance, fresh = g?.isToday(e.date) ?? false || e.sample, v = fresh ? g?.sleep : nil, w = Words(calendar: .current)
        if size == .accessoryRectangular {
            VStack(alignment: .leading, spacing: 2) { Label("Sleep", systemImage: "moon.stars.fill").font(.caption.weight(.semibold)); Text(v.map { w.hm($0) } ?? "Nothing yet").font(.headline); if v != nil, let s = g?.sleepWord { Text(s).font(.caption) } }.frame(maxWidth: .infinity, alignment: .leading).containerBackground(.clear, for: .widget)
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Label("Sleep", systemImage: "moon.stars.fill").font(.footnote.weight(.semibold)).opacity(0.9)
                Text(v.map { w.hm($0) } ?? "No night yet").font(.title.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
                if let g, v != nil {
                    Spacer(minLength: 2); NightStrip(bits: g.night).frame(maxHeight: size == .systemMedium ? 56 : 42)
                    HStack { Text(g.asleepAt ?? ""); Spacer(); Text(g.upAt ?? "") }.font(.caption2.weight(.medium)).opacity(0.86).lineLimit(1).minimumScaleFactor(0.7)
                } else { Spacer(); Text("Wear your watch to bed to see this.").font(.caption).opacity(0.86) }
            }.foregroundStyle(.white).frame(maxWidth: .infinity, alignment: .leading).containerBackground(for: .widget) { Tone.sleep.field }
        }
    }
}
/// Awake on top, deep sleep at the bottom.
struct NightStrip: View {
    let bits: [Glance.Bit]
    var body: some View {
        GeometryReader { g in ForEach(Array(bits.enumerated()), id: \.offset) { _, b in
            let s = SleepStage(rawValue: b.stage) ?? .asleep, r: CGFloat = [.awake: 0, .rem: 1, .light: 2, .asleep: 2, .deep: 3][s] ?? 2, h = g.size.height / 4.4, c = [SleepStage.awake: StageInk.awake, .rem: StageInk.rem, .light: StageInk.light, .deep: StageInk.deep][s] ?? StageInk.light
            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(LinearGradient(colors: c, startPoint: .top, endPoint: .bottom)).frame(width: max(2, g.size.width * CGFloat(b.to - b.from) - 1), height: h).offset(x: g.size.width * CGFloat(b.from), y: r * (g.size.height - h) / 3)
        } }.accessibilityHidden(true)
    }
}

struct EnergyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "energy", provider: Provider()) { EnergyFace(e: $0).widgetURL(URL(string: "pulsecore://energy")) }
            .configurationDisplayName("Energy").description("An estimate of your day, and where you are in it.").supportedFamilies([.systemMedium, .systemSmall])
    }
}
struct EnergyFace: View {
    let e: Moment
    var body: some View {
        let g = e.glance, fresh = g?.isToday(e.date) ?? false || e.sample, p = fresh ? g?.energy ?? [] : [], c = Calendar.current.dateComponents([.hour, .minute], from: e.date), now = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        VStack(alignment: .leading, spacing: 4) {
            Label("Energy", systemImage: "bolt.fill").font(.footnote.weight(.semibold)).opacity(0.9)
            Text(p.isEmpty ? "Open to see today" : word(p, now)).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
            Spacer(minLength: 4)
            if p.count > 2, let a = p.first?.minute, let z = p.last?.minute, z > a {
                GeometryReader { q in
                    let x = { (m: Int) in q.size.width * CGFloat(m - a) / CGFloat(z - a) }, y = { (v: Double) in q.size.height * (1 - CGFloat(min(100, v)) / 105) }
                    Path { l in l.move(to: .init(x: 0, y: q.size.height)); for s in p { l.addLine(to: .init(x: x(s.minute), y: y(s.value))) }; l.addLine(to: .init(x: q.size.width, y: q.size.height)) }.fill(LinearGradient(colors: [Color(0xFFFFFF, 0xFFD36B).opacity(0.75), Color(0xFFFFFF, 0xFFD36B).opacity(0.1)], startPoint: .top, endPoint: .bottom))
                    Path { l in for (i, s) in p.enumerated() { let k = CGPoint(x: x(s.minute), y: y(s.value)); if i == 0 { l.move(to: k) } else { l.addLine(to: k) } } }.stroke(Tone.energy.ink, style: .init(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    if let n = p.min(by: { abs($0.minute - now) < abs($1.minute - now) }), now >= a, now <= z { Circle().fill(Tone.energy.ink).frame(width: 13, height: 13).overlay { Circle().strokeBorder(Color(0xFFDC6B, 0x3F2500), lineWidth: 2) }.position(x: x(n.minute), y: y(n.value)) }
                }.accessibilityHidden(true)
            }
        }.foregroundStyle(Tone.energy.ink).frame(maxWidth: .infinity, alignment: .leading).containerBackground(for: .widget) { Tone.energy.field }
    }
    private func word(_ p: [Glance.Spot], _ now: Int) -> String {
        guard let a = p.first?.minute, let z = p.last?.minute, now >= a, now <= z, let v = p.min(by: { abs($0.minute - now) < abs($1.minute - now) })?.value else { return "Winding down" }
        return v >= 66 ? "High now" : v >= 40 ? "Medium now" : "Low now"
    }
}

// MARK: A workout on the Lock Screen

struct LiveWorkout: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivity.self) { c in
            VStack(spacing: 12) {
                HStack { Label(c.attributes.name, systemImage: c.attributes.symbol).font(.headline); Spacer(); clock(c.state).font(.title.weight(.bold)) }
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: "heart.fill").foregroundStyle(Color(hex: 0xFFA891)); Text(c.state.heart.map { "\($0)" } ?? "–").font(.title2.weight(.bold)).monospacedDigit(); Text(c.state.effort.flatMap { Effort(rawValue: $0)?.name } ?? "").font(.subheadline.weight(.semibold)).opacity(0.9)
                    Spacer(); if let d = c.state.distance { Text(d).font(.title3.weight(.semibold)) }
                }
                mix(c.state)
            }.foregroundStyle(.white).padding(16).activityBackgroundTint(Color(hex: 0x07331F)).activitySystemActionForegroundColor(.white).widgetURL(URL(string: "pulsecore://workout"))
        } dynamicIsland: { c in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Label(c.attributes.name, systemImage: c.attributes.symbol).font(.subheadline.weight(.semibold)) }
                DynamicIslandExpandedRegion(.trailing) { clock(c.state).font(.title3.weight(.bold)) }
                DynamicIslandExpandedRegion(.bottom) { HStack { Image(systemName: "heart.fill").foregroundStyle(Color(hex: 0xFFA891)); Text(c.state.heart.map { "\($0)" } ?? "–").font(.title2.weight(.bold)); Spacer(); if let d = c.state.distance { Text(d).font(.headline) } }; mix(c.state) }
            } compactLeading: { Image(systemName: c.attributes.symbol).foregroundStyle(Color(hex: 0x62DB90)) } compactTrailing: { Text(c.state.heart.map { "\($0)" } ?? "–").foregroundStyle(Color(hex: 0xFFA891)).monospacedDigit() } minimal: { Image(systemName: c.attributes.symbol).foregroundStyle(Color(hex: 0x62DB90)) }
            .widgetURL(URL(string: "pulsecore://workout"))
        }
    }
    @ViewBuilder private func clock(_ s: WorkoutActivity.ContentState) -> some View {
        if s.paused { let t = Int(s.pausedAt); Text(t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)).monospacedDigit().opacity(0.6) }
        else { Text(timerInterval: s.start...s.start.addingTimeInterval(12 * 3600), countsDown: false).monospacedDigit().multilineTextAlignment(.trailing).frame(maxWidth: 110, alignment: .trailing) }
    }
    private func mix(_ s: WorkoutActivity.ContentState) -> some View { GeometryReader { g in let t = max(0.001, s.mix.reduce(0, +)), used = s.mix.enumerated().filter { $0.element / t > 0.01 }; HStack(spacing: 2) { ForEach(used, id: \.offset) { i, v in Capsule().fill(Ink.effort[min(3, i)].1).frame(width: max(5, (g.size.width - CGFloat(used.count - 1) * 2) * CGFloat(v / t) - (used.count > 1 ? 2 : 0))) } } }.frame(height: 9).accessibilityHidden(true) }
}
