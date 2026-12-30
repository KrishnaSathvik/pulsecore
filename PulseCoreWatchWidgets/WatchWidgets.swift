import WidgetKit
import SwiftUI
import PulseEngine

@main struct PulseCoreWatchWidgets: WidgetBundle { var body: some Widget { RecoveryFaceWidget(); SleepFaceWidget() } }
nonisolated struct Spot: TimelineEntry { let date: Date, glance: Glance? }
nonisolated struct Source: TimelineProvider {
    static let sample: Glance = { let (d, r) = Example.make(now: .now, calendar: .current); return Glance(Analysis(data: d, records: r, calendar: .current, now: .now), example: false) }()
    func placeholder(in context: Context) -> Spot { .init(date: .now, glance: Self.sample) }
    func getSnapshot(in context: Context, completion: @escaping (Spot) -> Void) { completion(.init(date: .now, glance: context.isPreview ? Self.sample : Glance.load())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Spot>) -> Void) { let n = Calendar.current.startOfDay(for: .now).addingTimeInterval(86_400), g = Glance.load(); completion(.init(entries: [.init(date: .now, glance: g), .init(date: n, glance: g)], policy: .after(n.addingTimeInterval(4 * 3600)))) }
}
struct RecoveryFaceWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "watch-recovery", provider: Source()) { Face(e: $0, sleep: false) }.configurationDisplayName("Recovery").description("How rested you are today.").supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular]) }
}
struct SleepFaceWidget: Widget {
    var body: some WidgetConfiguration { StaticConfiguration(kind: "watch-sleep", provider: Source()) { Face(e: $0, sleep: true) }.configurationDisplayName("Sleep").description("How long you slept last night.").supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular]) }
}
struct Face: View {
    @Environment(\.widgetFamily) private var size
    let e: Spot, sleep: Bool
    var body: some View {
        let g = e.glance.flatMap { $0.isToday(e.date) ? $0 : nil }, w = Words(calendar: .current), icon = sleep ? "moon.stars.fill" : "leaf.fill", tint = sleep ? Tone.sleep.soft : Tone.recovery.mark
        let big = sleep ? g?.sleep.map { w.hm($0) } : g.flatMap { x in x.numbers ? x.recovery.map { "\($0)" } : nil }
        Group {
            switch size {
            case .accessoryInline: Label(sleep ? big.map { "Slept \($0)" } ?? "No night yet" : g?.short ?? "Open PulseCore", systemImage: icon)
            case .accessoryRectangular: VStack(alignment: .leading, spacing: 1) { Label(sleep ? "Sleep" : "Recovery", systemImage: icon).font(.caption.weight(.semibold)).foregroundStyle(tint); Text(sleep ? big ?? "No night yet" : g?.short ?? "Open PulseCore").font(.headline); Text(sleep ? g?.sleepWord ?? "" : g?.why ?? "").font(.caption2).lineLimit(1) }.frame(maxWidth: .infinity, alignment: .leading)
            case .accessoryCorner: Text(big ?? "–").font(.title3.weight(.bold)).foregroundStyle(tint).widgetLabel { if let r = g?.recovery, g?.numbers == true { Gauge(value: Double(r), in: 0...100) { Text("Recovery") }.tint(tint) } else { Text(g?.short ?? "Recovery") } }
            default: if !sleep, let r = g?.recovery, g?.numbers == true { Gauge(value: Double(r), in: 0...100) { Image(systemName: icon) } currentValueLabel: { Text("\(r)") }.gaugeStyle(.accessoryCircular).tint(tint) } else { VStack(spacing: 0) { Image(systemName: icon).foregroundStyle(tint); Text(big ?? "–").font(.system(size: 13, weight: .bold)).minimumScaleFactor(0.5) } }
            }
        }.containerBackground(.clear, for: .widget)
    }
}
