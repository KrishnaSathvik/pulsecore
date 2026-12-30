import SwiftUI
import PulseEngine
import PhotosUI
import PDFKit
import Vision
import VisionKit
import QuickLook
import UniformTypeIdentifiers

struct LabsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let w = m.words, l = m.records.latestLabs, out = l.filter { [.above, .below].contains($0.value.value.place) }, last = m.records.labs.map(\.day).max()
        SubjectPage(tone: .labs, title: "Lab results") {
            if l.isEmpty { HeroTitle("Keep your lab results together"); HeroText("Take a photo of a report, choose a PDF, or type it in. It is read on this iPhone and stays here.") }
            else {
                HeroTitle(out.isEmpty ? "All in the lab’s range" : "\(w.count(out.count, "result is", "results are")) outside the lab’s range")
                HeroText("The latest of each result" + (last.map { ", newest from \(w.dateYear($0))" } ?? "") + ".")
                LabBoard(values: l.values.map(\.value).sorted { rank($0) < rank($1) }).padding(.top, 18)
                Legend(items: [.init(Color(hex: 0x5FE0A6), "In range"), .init(Color(hex: 0xFFC233), "Outside"), .init(.white.opacity(0.35), "No range given")]).environment(\.colorScheme, .dark).padding(.top, 14)
            }
            Button("Add a report") { m.sheet = .addLab }.buttonStyle(FieldButton()).padding(.top, 18).accessibilityIdentifier("addReport")
        } cards: {
            if !out.isEmpty {
                Group_(title: "Outside the lab’s range", note: "That isn’t always a problem. Labs set their ranges so that some healthy people fall outside. Your doctor can say what it means for you.") { ForEach(out.values.map(\.value).sorted { rank($0) < rank($1) }) { x in NavigationLink(value: Route.lab(x.marker)) { LabRow(value: x, words: w) }.buttonStyle(.plain) } }
            }
            let rest = l.values.map(\.value).filter { ![.above, .below].contains($0.place) }
            if !rest.isEmpty {
                Fold(title: out.isEmpty ? "See all \(rest.count) results" : "\(w.count(rest.count, "other result"))", detail: rest.contains { $0.place == .noRange } ? "In the lab’s range, or without one" : "All in the lab’s range", icon: "checkmark.circle.fill", tone: .recovery) {
                    ForEach(LabGroup.allCases, id: \.self) { g in
                        let v = rest.filter { (Marker.byID[$0.marker]?.group ?? .other) == g }.sorted { rank($0) < rank($1) }
                        if !v.isEmpty { Group_(title: g.name) { ForEach(v) { x in NavigationLink(value: Route.lab(x.marker)) { LabRow(value: x, words: w) }.buttonStyle(.plain) } } }
                    }
                }
            }
            if !m.records.labs.isEmpty { Group_(title: "Your reports") { ForEach(m.records.labs.sorted { $0.day > $1.day }) { r in NavigationLink(value: Route.labReport(r.id)) { Row(icon: "doc.text.fill", tint: Tone.labs.text, title: w.dateYear(r.day), detail: "\(r.lab.isEmpty ? "" : r.lab + ", ")\(w.count(r.values.count, "result"))") }.buttonStyle(.plain) } } }
        }
    }
    private func rank(_ v: LabValue) -> Int { Marker.all.firstIndex { $0.id == v.marker } ?? 999 }
}
/// All results at once, one mark each on its own range. Built to show in a second where to look.
struct LabBoard: View {
    let values: [LabValue]
    var body: some View {
        GeometryReader { g in
            let w = g.size.width / CGFloat(max(1, values.count))
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(hex: 0x5FE0A6).opacity(0.16)).frame(height: 56).offset(y: 42)
                ForEach(Array(values.enumerated()), id: \.offset) { i, v in
                    let y = spot(v), c: Color = v.place == .noRange ? .white.opacity(0.35) : v.place == .inside ? Color(hex: 0x5FE0A6) : Color(hex: 0xFFC233)
                    Capsule().fill(c.opacity(0.25)).frame(width: 2, height: max(98, y) - min(42, y)).offset(x: w * (CGFloat(i) + 0.5) - 1, y: min(42, y))
                    Circle().fill(c).frame(width: v.place == .inside || v.place == .noRange ? 13 : 18).offset(x: w * (CGFloat(i) + 0.5) - (v.place == .inside || v.place == .noRange ? 6.5 : 9), y: y - 8)
                    if v.place == .above || v.place == .below { Text(Marker.byID[v.marker]?.name ?? v.printedName).font(.footnote.weight(.bold)).fixedSize().frame(width: 1, alignment: i < values.count / 3 ? .leading : i > values.count * 2 / 3 ? .trailing : .center).offset(x: w * (CGFloat(i) + 0.5), y: v.place == .above ? max(0, y - 30) : min(122, y + 12)) }
                }
                Text("Lab’s range").font(.caption2.weight(.semibold)).opacity(0.85).offset(x: 2, y: 102)
            }
        }.frame(height: 140).accessibilityElement(children: .ignore).accessibilityLabel(values.map { "\(Marker.byID[$0.marker]?.name ?? $0.printedName) \($0.place == .inside ? "in range" : $0.place == .above ? "above" : $0.place == .below ? "below" : "no range")" }.joined(separator: ", "))
    }
    private func spot(_ v: LabValue) -> CGFloat {
        switch v.place {
        case .noRange: return 70
        case .above: return 24
        case .below: return 116
        case .inside:
            if let l = v.low, let h = v.high { return 98 - 56 * CGFloat((v.value - l) / max(1e-9, h - l)) }
            if let h = v.high { return 98 - 50 * CGFloat(min(1, v.value / max(1e-9, h))) }
            if let l = v.low { return max(46, 98 - 30 * CGFloat(v.value / max(1e-9, l) - 1) - 6) }
            return 70
        }
    }
}
struct LabRow: View {
    let value: LabValue, words: Words
    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(Marker.byID[value.marker]?.name ?? value.printedName).font(.body.weight(.medium)).foregroundStyle(Ink.main)
                Spacer()
                Text("\(value.sign ?? "")\(Self.number(value.value, words))").font(.headline).foregroundStyle(Ink.main); Text(value.unit).font(.footnote).foregroundStyle(Ink.sub); Chevron()
            }
            // A name like TSH or ALT says nothing by itself.
            if let a = Marker.byID[value.marker]?.about { Text(a).font(.footnote).foregroundStyle(Ink.sub).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading) }
            LabBar(value: value)
        }.padding(.vertical, 7).contentShape(.rect).accessibilityElement(children: .ignore).accessibilityLabel("\(Marker.byID[value.marker]?.name ?? value.printedName), \(Self.number(value.value, words)) \(value.unit), \(value.place == .inside ? "in range" : value.place == .above ? "above the range" : value.place == .below ? "below the range" : "no range"). \(Marker.byID[value.marker]?.about ?? "")").accessibilityAddTraits(.isButton)
    }
    static func number(_ v: Double, _ w: Words) -> String { w.number(v, v == v.rounded() ? 0 : v < 10 && (v * 10).rounded() != v * 10 ? 2 : 1) }
}

struct LabView: View {
    @Environment(AppModel.self) private var m
    let marker: String
    var body: some View {
        let w = m.words, k = Marker.byID[marker], h = m.records.labHistory(marker), l = m.records.latestLabs[marker]
        SubjectPage(tone: .labs, title: k?.name ?? l?.value.printedName ?? "Result") {
            if let l {
                HeroNumber(value: (l.value.sign ?? "") + LabRow.number(l.value.value, w), unit: l.value.unit)
                HeroText("\(m.a.rangeLine(l.value)) \(w.dateYear(l.day)).")
                if h.count >= 2 { LabHistory(points: h, words: w).padding(.top, 14); HeroNote(direction(h, w)) } else { HeroNote("Add another report later, and this shows how it changes.") }
            } else { HeroTitle("No result") }
        } cards: {
            if let k { Card(tone: .labs, icon: "info.circle.fill", label: "What it is", title: k.about, note: "PulseCore shows the lab’s own range and leaves what it means to you and your doctor.") { EmptyView() } }
            Group_(title: "Every result") { ForEach(m.records.labs.sorted { $0.day > $1.day }) { r in ForEach(r.values.filter { $0.marker == marker }) { v in NavigationLink(value: Route.labReport(r.id)) { Row(title: "\(v.sign ?? "")\(LabRow.number(v.value, w)) \(v.unit)", detail: "\(w.dateYear(r.day)). \(m.a.rangeLine(v))") }.buttonStyle(.plain) } } }
        }
    }
    private func direction(_ h: [LabPoint], _ w: Words) -> String { let a = h.first!, b = h.last!, k = (b.value - a.value) / max(1e-9, abs(a.value)); return abs(k) < 0.05 ? "About the same since \(w.dateYear(a.day))." : "\(k > 0 ? "Up" : "Down") from \(LabRow.number(a.value, w)) since \(w.dateYear(a.day)). The green band is the lab’s range." }
}

struct LabReportView: View {
    @Environment(AppModel.self) private var m
    let id: UUID
    @State private var sure = false
    @State private var file: URL?
    var body: some View {
        let w = m.words
        PlainPage(title: "Report", wash: .labs) {
            if let r = m.records.labs.first(where: { $0.id == id }) {
                VStack(alignment: .leading, spacing: 2) { Text(w.dateYear(r.day)).font(.title.weight(.bold)); if !r.lab.isEmpty { Text(r.lab).foregroundStyle(Ink.sub) } }.padding(.horizontal, 4)
                if let f = r.file { Button { file = m.store.report(f) } label: { Label("Open the original", systemImage: "doc.viewfinder") }.buttonStyle(QuietButton()) }
                Group_ { ForEach(r.values) { v in NavigationLink(value: Route.lab(v.marker)) { LabRow(value: v, words: w) }.buttonStyle(.plain) } }
                Button("Delete this report", role: .destructive) { sure = true }.buttonStyle(QuietButton())
            }
        }
        .quickLookPreview($file)
        .confirmationDialog("Delete this report and its results?", isPresented: $sure, titleVisibility: .visible) { Button("Delete", role: .destructive) { if let f = m.records.labs.first(where: { $0.id == id })?.file { m.store.removeReport(f) }; if !m.paths[m.tab, default: []].isEmpty { m.paths[m.tab]!.removeLast() }; m.change { $0.labs.removeAll { $0.id == id } } } }
    }
}

// MARK: Adding a report

/// Reads text from a picture or a PDF. Everything happens on this phone.
nonisolated enum ReportReader {
    struct Problem: Error { var text: String }
    static func pdf(_ d: Data) async throws -> String {
        guard let doc = PDFDocument(data: d) else { throw Problem(text: "This PDF couldn’t be opened.") }
        if doc.isLocked { throw Problem(text: "This PDF has a password. Save a copy without one, then try again.") }
        var out: [String] = []
        for i in 0..<min(doc.pageCount, 20) {
            guard let p = doc.page(at: i) else { continue }
            if let s = p.string, s.filter(\.isLetter).count > 40 { out.append(s) }
            else {
                // A scanned page has no text of its own, so it is read like a photo.
                let r = p.bounds(for: .mediaBox), k = min(3, 3000 / max(r.width, r.height, 1)), img = p.thumbnail(of: .init(width: r.width * k, height: r.height * k), for: .mediaBox)
                if let c = img.cgImage { out.append(try await image(c)) }
            }
        }
        return out.joined(separator: "\n")
    }
    static func photo(_ d: Data) async throws -> String {
        guard let u = UIImage(data: d) else { throw Problem(text: "This picture couldn’t be opened.") }
        // Drawn again so that a picture taken sideways is read the right way up.
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let k = min(1, 4000 / max(u.size.width, u.size.height)), z = CGSize(width: u.size.width * k, height: u.size.height * k), r = UIGraphicsImageRenderer(size: z, format: f).image { _ in u.draw(in: .init(origin: .zero, size: z)) }
        guard let c = r.cgImage else { throw Problem(text: "This picture couldn’t be opened.") }
        return try await image(c)
    }
    static func image(_ c: CGImage) async throws -> String {
        var q = RecognizeTextRequest(); q.recognitionLevel = .accurate; q.usesLanguageCorrection = false
        let t = try await q.perform(on: c)
        // Pieces at the same height belong to one line of the table.
        var rows: [(y: CGFloat, h: CGFloat, bits: [(CGFloat, String)])] = []
        for o in t.sorted(by: { $0.boundingBox.cgRect.midY > $1.boundingBox.cgRect.midY }) {
            guard let s = o.topCandidates(1).first?.string else { continue }
            let b = o.boundingBox.cgRect
            if let i = rows.lastIndex(where: { abs($0.y - b.midY) < max($0.h, b.height) * 0.5 }) { rows[i].bits.append((b.minX, s)) } else { rows.append((b.midY, b.height, [(b.minX, s)])) }
        }
        return rows.map { $0.bits.sorted { $0.0 < $1.0 }.map(\.1).joined(separator: "  ") }.joined(separator: "\n")
    }
}

struct AddLabView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var photo: PhotosPickerItem?
    @State private var files = false
    @State private var scan = false
    @State private var busy = false
    @State private var problem: String?
    @State private var draft: LabDraft?
    var body: some View {
        NavigationStack {
            Group {
                if let d = draft { CheckLabs(draft: d) { draft = nil } done: { dismiss() } }
                else {
                    PageScroll {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("PulseCore finds the results for you. You check them before anything is saved.").font(.callout).foregroundStyle(Ink.sub).padding(.bottom, 4)
                            if VNDocumentCameraViewController.isSupported { choice("camera.fill", "Take a photo", "Of a paper report") { scan = true } }
                            PhotosPicker(selection: $photo, matching: .images) { label("photo.on.rectangle", "Choose a photo", "Or a screenshot of your results") }.buttonStyle(CardPress())
                            choice("doc.fill", "Choose a PDF", "From Files, or saved from your lab’s site") { files = true }
                            choice("keyboard.fill", "Type it in", "For just a few results") { draft = .init(day: m.today, lab: "", rows: []) }.accessibilityIdentifier("typeLabs")
                            if m.isExample { choice("wand.and.stars", "Try a sample report", "A made-up page, to see how it works") { take(LabDraft.sample, nil) }.accessibilityIdentifier("sampleReport") }
                            if busy { HStack(spacing: 10) { ProgressView(); Text("Reading it on this iPhone") }.padding(.top, 10) }
                            if let p = problem { Text(p).font(.subheadline.weight(.medium)).foregroundStyle(Tone.heart.text).padding(.top, 6) }
                        }.padding(20)
                    }.background(Ink.page).navigationTitle("Add a report").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
                }
            }
        }
        #if DEBUG
        .onAppear { if let d = Launch.draft { draft = d; Launch.draft = nil } }
        #endif
        .fileImporter(isPresented: $files, allowedContentTypes: [.pdf, .image]) { r in
            guard case .success(let u) = r else { return }
            let ok = u.startAccessingSecurityScopedResource(); defer { if ok { u.stopAccessingSecurityScopedResource() } }
            guard let d = try? Data(contentsOf: u) else { problem = "This file couldn’t be opened."; return }
            let isPDF = UTType(filenameExtension: u.pathExtension)?.conforms(to: .pdf) == true
            read(d, isPDF ? "pdf" : "jpg")
        }
        .onChange(of: photo) { _, p in guard let p else { return }; Task { if let d = try? await p.loadTransferable(type: Data.self) { read(d, "jpg") } else { problem = "This picture couldn’t be opened." }; photo = nil } }
        .fullScreenCover(isPresented: $scan) { Scanner { pages in scan = false; if let d = pages { read(d, "pdf") } }.ignoresSafeArea() }
    }
    private func label(_ s: String, _ t: String, _ d: String) -> some View {
        HStack(spacing: 14) { Image(systemName: s).font(.title3.weight(.semibold)).foregroundStyle(.white).frame(width: 52, height: 52).background(Tone.labs.field, in: .rect(cornerRadius: 16, style: .continuous)); VStack(alignment: .leading, spacing: 2) { Text(t).font(.headline).foregroundStyle(Ink.main); Text(d).font(.subheadline).foregroundStyle(Ink.sub).multilineTextAlignment(.leading) }; Spacer(minLength: 0); Chevron() }.padding(14).background(Ink.card, in: .rect(cornerRadius: 24, style: .continuous))
    }
    private func choice(_ s: String, _ t: String, _ d: String, _ f: @escaping () -> Void) -> some View { Button(action: f) { label(s, t, d) }.buttonStyle(CardPress()) }
    private func read(_ d: Data, _ ext: String) {
        busy = true; problem = nil
        Task {
            do { let t = ext == "pdf" ? try await ReportReader.pdf(d) : try await ReportReader.photo(d); take(t, (d, ext)) }
            catch let e as ReportReader.Problem { problem = e.text } catch { problem = "This couldn’t be read. A sharper photo often helps." }
            busy = false
        }
    }
    private func take(_ text: String, _ file: (Data, String)?) {
        let r = LabReader.read(text)
        if r.found.isEmpty { problem = "No results were found. Try a sharper photo, or type them in."; return }
        draft = .init(day: r.day ?? m.today, foundDay: r.day != nil, lab: r.lab ?? "", rows: r.found.map { .init(value: $0.value, line: $0.line) }, file: file)
    }
}
struct Scanner: UIViewControllerRepresentable {
    let done: (Data?) -> Void
    func makeCoordinator() -> C { C(done) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController { let v = VNDocumentCameraViewController(); v.delegate = context.coordinator; return v }
    func updateUIViewController(_ v: VNDocumentCameraViewController, context: Context) {}
    final class C: NSObject, VNDocumentCameraViewControllerDelegate {
        let done: (Data?) -> Void; init(_ d: @escaping (Data?) -> Void) { done = d }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFinishWith s: VNDocumentCameraScan) {
            let p = PDFDocument(); for i in 0..<s.pageCount { if let g = PDFPage(image: s.imageOfPage(at: i)) { p.insert(g, at: p.pageCount) } }; done(p.dataRepresentation())
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) { done(nil) }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError e: Error) { done(nil) }
    }
}

struct LabDraft {
    struct R: Identifiable { var id = UUID(); var value: LabValue; var line: String?; var keep = true }
    var day: Day
    var foundDay = true
    var lab: String
    var rows: [R]
    var file: (Data, String)?
    static let sample = """
    Example Lab Services
    Collected: 12/14/2026
    Cholesterol, Total   182   mg/dL   <200
    LDL Cholesterol Calc   104 H   mg/dL   0-99
    HDL Cholesterol   61   mg/dL   >50
    Triglycerides   88   mg/dL   <150
    Hemoglobin A1c   5.2   %   <5.7
    Vitamin D, 25-Hydroxy   44.0   ng/mL   30.0-100.0
    Ferritin   41   ng/mL   16-154
    TSH   1.85   mIU/L   0.40-4.50
    """
}
/// Every value next to the line it came from. Nothing is saved before the person says it is right.
struct CheckLabs: View {
    @Environment(AppModel.self) private var m
    @State var draft: LabDraft
    let back: () -> Void, done: () -> Void
    @State private var editing: X?
    @State private var adding = false
    var body: some View {
        let w = m.words, n = draft.rows.filter(\.keep).count
        PageScroll {
            VStack(alignment: .leading, spacing: 16) {
                Text(draft.rows.isEmpty ? "Add your results" : "Is this right?").font(.title.weight(.bold))
                Text(draft.rows.isEmpty ? "Copy each number, its unit and the lab’s range from your report." : "PulseCore can misread a number. Look at each one next to the original line. Tap to fix it.").font(.callout).foregroundStyle(Ink.sub)
                Group_(note: draft.foundDay ? nil : "No date was found, so please check it.") {
                    DatePicker("Date of the test", selection: date, in: ...m.now, displayedComponents: .date).frame(minHeight: 48)
                    TextField("Lab name, if you like", text: $draft.lab).frame(minHeight: 48)
                }
                if !draft.rows.isEmpty { Group_ { ForEach($draft.rows) { $r in
                    HStack(alignment: .top, spacing: 12) {
                        Button { r.keep.toggle() } label: { Image(systemName: r.keep ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(r.keep ? Tone.recovery.text : Ink.axis).frame(width: 34, height: 44) }.buttonStyle(.plain).accessibilityLabel(r.keep ? "Included" : "Left out")
                        Button { editing = X(id: r.id) } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) { Text(Marker.byID[r.value.marker]?.name ?? r.value.printedName).font(.body.weight(.semibold)); Spacer(); Text("\(r.value.sign ?? "")\(LabRow.number(r.value.value, w))").font(.headline); Text(r.value.unit).font(.footnote).foregroundStyle(Ink.sub); Image(systemName: "pencil").font(.footnote.weight(.bold)).foregroundStyle(Ink.act) }
                                Text(m.a.rangeLine(r.value)).font(.footnote).foregroundStyle(Ink.sub)
                                if let l = r.line { Text(l).font(.caption.monospaced()).foregroundStyle(Ink.sub).padding(.horizontal, 8).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading).background(Ink.track, in: .rect(cornerRadius: 8)) }
                            }.foregroundStyle(Ink.main).contentShape(.rect)
                        }.buttonStyle(.plain).opacity(r.keep ? 1 : 0.45)
                    }.padding(.vertical, 4)
                } } }
                Button { adding = true } label: { Label("Add a result", systemImage: "plus") }.buttonStyle(QuietButton()).accessibilityIdentifier("addResult")
                Button(n == 0 ? "Nothing to save yet" : "These are right, save \(n)") { save() }.buttonStyle(MainButton()).disabled(n == 0).accessibilityIdentifier("saveLabs")
            }.padding(20)
        }
        .background(Ink.page).navigationTitle("Check the results").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back", action: back) } }
        .sheet(item: $editing) { x in EditLab(value: draft.rows.first { $0.id == x.id }?.value) { fix(x.id, $0) } }
        .sheet(isPresented: $adding) { EditLab(value: nil) { draft.rows.append(.init(value: $0, line: nil)) } }
    }
    private struct X: Identifiable { let id: UUID }
    private var date: Binding<Date> { Binding(get: { draft.day.date(m.calendar) }, set: { draft.day = Day($0, m.calendar) }) }
    private func fix(_ id: UUID, _ v: LabValue) { if let i = draft.rows.firstIndex(where: { $0.id == id }) { draft.rows[i].value = v; draft.rows[i].keep = true } }
    private func save() {
        // The original is kept only in real use, next to the person's own notes.
        let f = m.isExample ? nil : draft.file.flatMap { try? m.store.saveReport($0.0, ext: $0.1) }
        m.change { $0.labs.append(.init(day: draft.day, lab: draft.lab, values: draft.rows.filter(\.keep).map(\.value), file: f)) }
        m.say("Report saved"); done(); if m.paths[m.tab]?.last != .labs { m.open(.labs, in: .body) }
    }
}
struct EditLab: View {
    @Environment(\.dismiss) private var dismiss
    let value: LabValue?, save: (LabValue) -> Void
    @State private var marker = "chol"
    @State private var name = ""
    @State private var number = ""
    @State private var unit = ""
    @State private var low = ""
    @State private var high = ""
    var body: some View {
        SheetFrame(title: value == nil ? "Add a result" : "Fix this result", done: "Done", canDone: num(number) != nil && (marker != "other" || !name.isEmpty), action: go) {
            Group_(note: "Copy the range from the report. Leave a side empty if there is none.") {
                Row(title: "What", stacks: true) { Picker("What", selection: $marker) { ForEach(LabGroup.allCases.filter { $0 != .other }, id: \.self) { g in Section(g.name) { ForEach(Marker.all.filter { $0.group == g }) { Text($0.name).tag($0.id) } } }; Text("Something else").tag("other") }.labelsHidden().tint(Ink.act) }
                if marker == "other" { TextField("Name on the report", text: $name).frame(minHeight: 48) }
                line("Result", $number, "labNumber"); Row(title: "Unit", stacks: true) { TextField(Marker.byID[marker]?.unit ?? "Unit", text: $unit).multilineTextAlignment(.trailing).textInputAutocapitalization(.never).autocorrectionDisabled().font(.headline) }
                line("Range from", $low, "labLow"); line("Range to", $high, "labHigh")
            }
        }.presentationDetents([.medium, .large]).onAppear { if let v = value { marker = Marker.byID[v.marker] == nil ? "other" : v.marker; name = v.printedName; number = s(v.value); unit = v.unit; low = v.low.map(s) ?? ""; high = v.high.map(s) ?? "" } }
    }
    private func line(_ t: String, _ b: Binding<String>, _ id: String) -> some View { Row(title: t) { TextField("None", text: b).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(.headline).frame(width: 110).accessibilityIdentifier(id).accessibilityLabel(t) } }
    private func num(_ s: String) -> Double? { Double(s.replacingOccurrences(of: ",", with: ".")) }
    private func s(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(v) }
    private func go() {
        guard let v = num(number) else { return }
        let k = Marker.byID[marker]
        save(.init(marker: marker == "other" ? "custom:" + name.lowercased() : marker, printedName: k?.name ?? name, value: v, unit: unit.isEmpty ? k?.unit ?? "" : unit, sign: value?.value == v ? value?.sign : nil, low: num(low), high: num(high))); dismiss()
    }
}
