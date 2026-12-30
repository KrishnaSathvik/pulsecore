import SwiftUI
import PulseEngine

// MARK: Pages

/// A subject screen: a deep colored field with the answer and its main chart, then white cards.
struct SubjectPage<Hero: View, Cards: View>: View {
    let tone: Tone
    let title: String
    @ViewBuilder var hero: Hero
    @ViewBuilder var cards: Cards
    @State private var past = false

    var body: some View {
        PageScroll {
            VStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 0) { hero }
                    .foregroundStyle(tone.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20).padding(.top, 10).padding(.bottom, 22)
                    .background(alignment: .bottom) {
                        UnevenRoundedRectangle(bottomLeadingRadius: 34, bottomTrailingRadius: 34, style: .continuous)
                            .fill(tone.field)
                            .padding(.top, -160)
                            .background(alignment: .top) { tone.top.frame(height: 900).offset(y: -1040) }
                    }
                    .background { GeometryReader { g in Color.clear.onChange(of: g.frame(in: .global).maxY < 90, initial: true) { _, v in past = v } } }
                cards.padding(.horizontal, 16)
            }
            .padding(.bottom, 24)
        }
        .background(Ink.page)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(past || tone.darkInk ? nil : .dark, for: .navigationBar)
    }
}

/// A plain screen for lists, forms and settings.
struct PlainPage<Content: View>: View {
    let title: String
    var wash: Tone?
    var large = false
    @ViewBuilder var content: Content
    var body: some View {
        PageScroll {
            VStack(alignment: .leading, spacing: 14) { content }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 28)
        }
        .background { Ink.page.overlay(alignment: .top) { if let w = wash { LinearGradient(colors: [w.mark.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom).frame(height: 360) } }.ignoresSafeArea() }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(large ? .large : .inline)
    }
}

/// Scrolls on the phone. When a whole-page picture is taken it lays everything out at once.
struct PageScroll<Content: View>: View {
    @Environment(\.wholePage) private var whole
    @Environment(\.pageDepth) private var depth
    @ViewBuilder var content: Content
    var body: some View {
        if whole {
            content.fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { WholePage.shared.heights[depth] = $0 }
                .offset(y: -WholePage.shared.shift)
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        } else { ScrollView { content }.scrollDismissesKeyboard(.interactively) }
    }
}
extension EnvironmentValues {
    @Entry var wholePage = false
    @Entry var pageDepth = 0
}
/// How tall the page on top wants to be, and which part of it is showing, while a picture of all of it is taken.
@Observable final class WholePage {
    static let shared = WholePage()
    @ObservationIgnored var heights: [Int: CGFloat] = [:]
    var shift: CGFloat = 0
    var height: CGFloat { heights.max { $0.key < $1.key }?.value ?? 0 }
}

// MARK: Cards

struct Card<Content: View>: View {
    var tone: Tone = .recovery
    var icon: String?
    var label: String?
    var trailing: String?
    var title: String?
    var note: String?
    /// Where tapping the card leads. No arrow is shown without one.
    var to: Route?
    /// True when the chart inside answers to touch, so only the heading opens the next screen.
    var touchable = false
    @ViewBuilder var content: Content

    var body: some View {
        if let to, !touchable { NavigationLink(value: to) { inside }.buttonStyle(CardPress()) } else { inside }
    }
    private var heading: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label {
                HStack(spacing: 5) {
                    if let icon { Image(systemName: icon).font(.footnote.weight(.semibold)) }
                    Text(label).font(.subheadline.weight(.semibold))
                    Spacer(minLength: 6)
                    if let trailing { Text(trailing).font(.footnote.weight(.medium)).foregroundStyle(Ink.axis) }
                    if to != nil { Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Ink.axis) }
                }
                .foregroundStyle(tone.text)
            }
            if let title { Text(title).font(.title3.weight(.semibold)).foregroundStyle(Ink.main).fixedSize(horizontal: false, vertical: true) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }
    private var inside: some View {
        VStack(alignment: .leading, spacing: 14) {
            if label != nil || title != nil { if let to, touchable { NavigationLink(value: to) { heading }.buttonStyle(.plain) } else { heading } }
            content
            if let note { Text(note).font(.subheadline).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
        .multilineTextAlignment(.leading)
    }
}
struct CardPress: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.98 : 1).animation(.snappy(duration: 0.18), value: c.isPressed) }
}

/// A small colored tile with one value and its own little chart.
struct Tile<Content: View>: View {
    let tone: Tone, icon: String, label: String, value: String
    var unit: String?
    var to: Route?
    @ViewBuilder var content: Content
    var body: some View {
        NavigationLink(value: to) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: icon).font(.footnote.weight(.semibold))
                    Text(label).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 2)
                    Image(systemName: "chevron.right").font(.caption.weight(.bold)).opacity(0.75)
                }
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value).font(.title.weight(.bold)).minimumScaleFactor(0.6)
                    if let unit { Text(unit).font(.subheadline.weight(.medium)).minimumScaleFactor(0.75).opacity(0.84) }
                }.lineLimit(1)
                Spacer(minLength: 4)
                content
            }
            .foregroundStyle(tone.ink)
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 162, alignment: .topLeading)
            .background(tone.field, in: .rect(cornerRadius: 26, style: .continuous))
        }
        .buttonStyle(CardPress())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(label), \(value) \(unit ?? "")")
    }
}

// MARK: Words on the colored field

struct HeroNumber: View {
    let value: String
    var unit: String?
    @ScaledMetric(relativeTo: .largeTitle) private var size = 52
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) { big; if let unit { small(unit) } }
            VStack(alignment: .leading, spacing: 0) { big; if let unit { small(unit) } }
        }.accessibilityElement(children: .combine)
    }
    private var big: some View { Text(value).font(.system(size: min(size, 84), weight: .bold)).tracking(-1).lineLimit(1).minimumScaleFactor(0.5) }
    private func small(_ s: String) -> some View { Text(s).font(.title3.weight(.medium)).opacity(0.88) }
}
struct HeroTitle: View { let text: String; init(_ t: String) { text = t }
    var body: some View { Text(text).font(.title.weight(.bold)).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader) } }
struct HeroText: View { let text: String; init(_ t: String) { text = t }
    var body: some View { Text(text).font(.callout).opacity(0.88).fixedSize(horizontal: false, vertical: true).padding(.top, 4) } }
struct HeroNote: View { let text: String; init(_ t: String) { text = t }
    var body: some View { Text(text).font(.subheadline).opacity(0.88).fixedSize(horizontal: false, vertical: true).padding(.top, 14) } }

// MARK: Small parts

struct Legend: View {
    struct Item: Identifiable { var color: Color, text: String, value: String?; var dashed = false; var diamond = false; var id: String { text }
        init(_ c: Color, _ t: String, _ v: String? = nil, dashed: Bool = false, diamond: Bool = false) { color = c; text = t; value = v; self.dashed = dashed; self.diamond = diamond } }
    let items: [Item]
    var body: some View {
        FlowLayout(spacing: 14, line: 6) {
            ForEach(items) { i in
                HStack(spacing: 5) {
                    if i.dashed { RoundedRectangle(cornerRadius: 3).strokeBorder(i.color, style: .init(lineWidth: 1.2, dash: [2.5, 2.5])).frame(width: 14, height: 11) } else if i.diamond { Rectangle().fill(i.color).frame(width: 8, height: 8).rotationEffect(.degrees(45)).padding(.horizontal, 1) } else { Circle().fill(i.color).frame(width: 9, height: 9) }
                    Text(i.text).opacity(0.82); if let v = i.value { Text(v).fontWeight(.semibold) }
                }.font(.footnote.weight(.medium)).fixedSize()
            }
        }
    }
}

/// Lays small things in a row and starts a new one when it is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8, line: CGFloat = 8
    var centered = false
    private func rows(_ w: CGFloat, _ s: Subviews) -> [[(Int, CGSize)]] {
        var out: [[(Int, CGSize)]] = [[]], x: CGFloat = 0
        for i in s.indices {
            let z = s[i].sizeThatFits(.init(width: w, height: nil))
            if x > 0, x + z.width > w { out.append([]); x = 0 }
            out[out.count - 1].append((i, z)); x += z.width + spacing
        }
        return out
    }
    func sizeThatFits(proposal p: ProposedViewSize, subviews s: Subviews, cache: inout ()) -> CGSize {
        let w = p.width ?? 320, r = rows(w, s)
        let used = r.map { $0.reduce(0) { $0 + $1.1.width } + CGFloat(max(0, $0.count - 1)) * spacing }.max() ?? 0
        return .init(width: p.width ?? used, height: r.reduce(0) { $0 + ($1.map(\.1.height).max() ?? 0) } + CGFloat(max(0, r.count - 1)) * line)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews s: Subviews, cache: inout ()) {
        var y = b.minY
        for r in rows(b.width, s) {
            let h = r.map(\.1.height).max() ?? 0, w = r.reduce(0) { $0 + $1.1.width } + CGFloat(max(0, r.count - 1)) * spacing
            var x = b.minX + (centered ? (b.width - w) / 2 : 0)
            for (i, z) in r { s[i].place(at: .init(x: x, y: y + (h - z.height) / 2), proposal: .init(z)); x += z.width + spacing }
            y += h + line
        }
    }
}

struct MainButton: ButtonStyle {
    var tone: Tone?
    func makeBody(configuration c: Configuration) -> some View { MainButtonBody(c: c) }
    private struct MainButtonBody: View {
        let c: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var on
        var body: some View {
            c.label.font(.headline).foregroundStyle(Ink.page).frame(maxWidth: .infinity, minHeight: 52).padding(.horizontal, 16)
                .background(Ink.main, in: .capsule).opacity(on ? (c.isPressed ? 0.75 : 1) : 0.35)
        }
    }
}
struct QuietButton: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.headline).foregroundStyle(Ink.main).frame(maxWidth: .infinity, minHeight: 50).padding(.horizontal, 16).background(Ink.track, in: .capsule).opacity(c.isPressed ? 0.7 : 1)
    }
}

/// Shown instead of a chart when there is too little to say. Always names what is missing.
struct NotYet: View {
    let title: String, text: String
    var icon = "hourglass"
    var action: (String, () -> Void)?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.title2).foregroundStyle(Ink.axis)
            Text(title).font(.title3.weight(.semibold)).foregroundStyle(Ink.main)
            Text(text).font(.subheadline).foregroundStyle(Ink.sub)
            if let action { Button(action.0, action: action.1).buttonStyle(QuietButton()).padding(.top, 4) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(18).frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
    }
}

/// How sure a result is, in three steps.
struct SureBar: View {
    let sure: Sureness, tone: Tone
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(Array(["Too early", "Fairly sure", "Very sure"].enumerated()), id: \.offset) { i, l in
                VStack(alignment: .leading, spacing: 5) {
                    Capsule().fill(i <= sure.rawValue ? AnyShapeStyle(tone.mark.opacity(i == sure.rawValue ? 1 : 0.55)) : AnyShapeStyle(Ink.track)).frame(height: 10)
                    Text(l).font(.footnote.weight(i == sure.rawValue ? .bold : .medium)).foregroundStyle(i == sure.rawValue ? Ink.main : Ink.axis)
                }
            }
        }.accessibilityElement(children: .ignore).accessibilityLabel("How sure: \(sure.words)")
    }
}

/// A value on the person's own usual range.
struct RangeBar: View {
    let low: Double, high: Double, value: Double
    var tone: Tone = .sleep
    var span: ClosedRange<Double>?
    var height: CGFloat = 16
    var body: some View {
        let pad = max(high - low, 1e-6), r = span ?? (min(low - pad * 0.8, value - pad * 0.3)...max(high + pad * 0.8, value + pad * 0.3))
        GeometryReader { g in
            let x = { (v: Double) in g.size.width * CGFloat((min(max(v, r.lowerBound), r.upperBound) - r.lowerBound) / max(r.upperBound - r.lowerBound, 1e-9)) }
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.track).frame(height: 6)
                Capsule().fill(LinearGradient(colors: [tone.soft.opacity(0.75), tone.mark.opacity(0.7)], startPoint: .leading, endPoint: .trailing)).frame(width: max(height, x(high) - x(low)), height: height).offset(x: x(low))
                Circle().fill(Color(0x1B3FC0, 0xFFFFFF)).overlay { Circle().strokeBorder(Ink.card, lineWidth: 2.5) }.frame(width: 17, height: 17).offset(x: min(g.size.width - 17, max(0, x(value) - 8.5)))
            }.frame(maxHeight: .infinity)
        }.frame(height: 20).accessibilityHidden(true)
    }
}

/// A row in a list of choices or settings.
struct Row<Trailing: View>: View {
    var icon: String?
    var tint: Color = Ink.main
    let title: String
    var detail: String?
    /// At the largest text sizes a picker or a field goes under its name, so neither gets squeezed.
    var stacks = false
    @ViewBuilder var trailing: Trailing
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        let under = stacks && size.isAccessibilitySize, line = under ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 12))
        line {
            if let icon { Image(systemName: icon).font(.body.weight(.semibold)).foregroundStyle(tint).frame(width: 28) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium)).foregroundStyle(Ink.main)
                if let detail { Text(detail).font(.subheadline).foregroundStyle(Ink.sub) }
            }.fixedSize(horizontal: false, vertical: true)
            if !under { Spacer(minLength: 8) }
            trailing
        }.frame(minHeight: 48).frame(maxWidth: under ? .infinity : nil, alignment: .leading).contentShape(.rect)
    }
}
extension Row where Trailing == Chevron { init(icon: String? = nil, tint: Color = Ink.main, title: String, detail: String? = nil) { self.init(icon: icon, tint: tint, title: title, detail: detail) { Chevron() } } }
struct Chevron: View { var body: some View { Image(systemName: "chevron.right").font(.footnote.weight(.bold)).foregroundStyle(Ink.axis) } }

/// A white group of rows with thin lines between them.
struct Group_<Content: View>: View {
    var title: String?
    var note: String?
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title { Text(title).font(.headline).foregroundStyle(Ink.main).padding(.leading, 4).padding(.top, 6).accessibilityAddTraits(.isHeader) }
            VStack(spacing: 0) {
                Group(subviews: content) { s in
                    ForEach(Array(s.enumerated()), id: \.element.id) { i, v in if i > 0 { Rectangle().fill(Ink.grid).frame(height: 1).padding(.leading, 2) }; v.padding(.vertical, 6) }
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 4)
            .background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            if let note { Text(note).font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6).fixedSize(horizontal: false, vertical: true) }
        }
    }
}

/// Keeps what matters less behind one row, so the page starts with what changed.
struct Fold<Content: View>: View {
    let title: String
    var detail: String?
    var icon = "ellipsis.circle.fill"
    var tone: Tone = .labs
    @ViewBuilder var content: Content
    @State private var open = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button { withAnimation(.snappy) { open.toggle() } } label: { Row(icon: icon, tint: tone.text, title: title, detail: detail) { Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(Ink.axis).rotationEffect(.degrees(open ? 180 : 0)) } }
                .buttonStyle(.plain).padding(.horizontal, 18).padding(.vertical, 8).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous)).accessibilityHint(open ? "Hides them" : "Shows them").accessibilityIdentifier("fold")
            if open { content }
        }
    }
}

/// Two or three choices side by side.
struct Segments<T: Hashable>: View {
    let options: [(T, String)]
    @Binding var pick: T
    var onField = false
    var ink: Color = .white
    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.0) { v, l in
                Button { withAnimation(.snappy) { pick = v } } label: {
                    Text(l).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 36)
                        .foregroundStyle(onField ? (pick == v ? Color.black : ink) : (pick == v ? Ink.main : Ink.sub))
                        .background(pick == v ? (onField ? AnyShapeStyle(.white) : AnyShapeStyle(Ink.card)) : AnyShapeStyle(.clear), in: .capsule)
                }.buttonStyle(.plain).accessibilityAddTraits(pick == v ? .isSelected : [])
            }
        }.padding(4).background(onField ? AnyShapeStyle(ink.opacity(0.18)) : AnyShapeStyle(Ink.track), in: .capsule)
    }
}

struct Pill: View {
    let text: String
    var icon: String?
    var on = false
    var tone: Tone = .pattern
    var body: some View {
        HStack(spacing: 6) { if let icon { Image(systemName: icon).font(.footnote.weight(.semibold)) }; Text(text).font(.subheadline.weight(.semibold)) }
            .foregroundStyle(on ? Color.white : Ink.main).padding(.horizontal, 14).frame(minHeight: 40)
            .background(on ? AnyShapeStyle(tone.bottom) : AnyShapeStyle(Ink.track), in: .capsule)
    }
}
/// One to five, with words at both ends.
struct FiveSteps: View {
    let title: String, low: String, high: String
    var tone: Tone = .pattern
    @Binding var value: Int?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundStyle(Ink.main)
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { i in
                    Button { value = value == i ? nil : i } label: {
                        Text("\(i)").font(.headline).frame(maxWidth: .infinity, minHeight: 46).foregroundStyle(value == i ? .white : Ink.main)
                            .background(value == i ? AnyShapeStyle(tone.field) : AnyShapeStyle(Ink.track), in: .rect(cornerRadius: 15, style: .continuous))
                    }.buttonStyle(.plain).accessibilityLabel("\(title), \(i) of 5").accessibilityAddTraits(value == i ? .isSelected : [])
                }
            }
            HStack { Text(low); Spacer(); Text(high) }.font(.footnote).foregroundStyle(Ink.sub)
        }
    }
}

extension View {
    /// Text that belongs to a drawing grows only until it would cover the drawing. The words around it keep growing.
    func drawnText() -> some View { dynamicTypeSize(...DynamicTypeSize.xxLarge) }
}

/// Keeps the first and last label of an axis inside the chart.
func edge(_ i: Int, of n: Int) -> UnitPoint { i == 0 ? .topLeading : i == n - 1 ? .topTrailing : .top }
