import SwiftUI
import Charts
import PulseEngine

struct YouView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let r = m.records, w = m.words
        SheetFrame(title: "You", cancel: "Done") {
            if m.isExample {
                VStack(alignment: .leading, spacing: 8) { Text("You’re looking at an example").font(.headline); Text("Everything here belongs to a made-up person. Nothing you change is saved.").font(.subheadline).opacity(0.88); Button("Leave the example") { Task { await m.leaveExample() } }.buttonStyle(FieldButton()).padding(.top, 6) }.foregroundStyle(.white).padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Tone.look.field, in: .rect(cornerRadius: 26, style: .continuous))
            }
            Group_ {
                link(.about, "person.fill", Tone.recovery, "About you", r.profile.age(m.today).map { "\($0) years old" } ?? "Age, height, sleep")
                link(.follows, "square.grid.2x2.fill", .movement, "What you follow", w.count(r.settings.follows.count, "subject"))
                Toggle(isOn: Binding { r.settings.showNumbers } set: { v in m.change { $0.settings.showNumbers = v } }) { Row(icon: "number", tint: Tone.pattern.text, title: "Show scores", detail: r.settings.showNumbers ? "Words and numbers" : "Only words") { EmptyView() } }.tint(Tone.recovery.mark).accessibilityIdentifier("showScores")
            }
            Group_ {
                link(.goals, "target", .training, "Goals", r.goals.isEmpty ? "Only if you want one" : w.count(r.goals.count, "goal"))
                link(.breaks, "leaf.fill", .recovery, "Take a break", r.onBreak(m.today).map { $0.to.map { "Until \(w.date($0))" } ?? "On a break now" } ?? "For an illness, a trip or a rest")
                link(.reminders, "bell.fill", .energy, "Reminders", r.settings.reminders.any ? "On" : "All off")
            }
            Group_ {
                link(.health, "heart.text.square.fill", .heart, "Apple Health", m.isExample ? "Not used in the example" : m.data.readAt.map { "Last read \(w.when(Day($0, m.calendar), today: m.today).lowercased() == "today" ? "today at " + w.time($0) : w.when(Day($0, m.calendar), today: m.today))" } ?? "Nothing read yet")
                link(.privacy, "lock.fill", .labs, "Privacy and your data", "Lock, save a copy, delete")
                link(.how, "questionmark.circle.fill", .pattern, "How it works", "Where each result comes from")
                link(.advanced, "waveform.path.ecg.rectangle.fill", .heart, "Advanced data", "The technical numbers")
            }
            if !m.isExample { Button("See an example") { Task { m.sheet = nil; await m.showExample() } }.buttonStyle(QuietButton()).accessibilityIdentifier("seeExample") }
            Text("PulseCore is not a medical device. It can’t find or rule out an illness. If something feels wrong, talk to a doctor.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6)
        }
    }
    private func link(_ r: Route, _ s: String, _ t: Tone, _ n: String, _ d: String) -> some View { NavigationLink(value: r) { Row(icon: s, tint: t.text, title: n, detail: d) }.buttonStyle(.plain).accessibilityIdentifier("you-\(n)") }
}

struct AboutView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = m.words, p = m.records.profile
        PlainPage(title: "About you") {
            AboutFields(profile: Binding { m.records.profile } set: { v in m.change { $0.profile = v } }, metric: Binding { m.records.settings.metric } set: { v in m.change { $0.settings.metric = v } })
            Text("Age and sex are used for heart rate limits, sleep advice and energy use. Skip what you like.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6)
            Group_(title: "Sleep") {
                Row(title: "Sleep you need", detail: p.sleepNeed == nil ? "Worked out from your nights: \(w.hm(a.need.minutes))" : "Set by you", stacks: true) { Picker("Sleep you need", selection: Binding { p.sleepNeed } set: { v in m.change { $0.profile.sleepNeed = v } }) { Text("Automatic").tag(Double?.none); ForEach(Array(stride(from: 5.0, through: 10.5, by: 0.25)), id: \.self) { Text(w.hm($0 * 60)).tag(Double?.some($0)) } }.labelsHidden().tint(Ink.act) }
                DatePicker("When you want to get up", selection: Binding { m.today.date(m.calendar).addingTimeInterval(Double(m.wakeAt) * 60) } set: { v in m.change { $0.profile.wakeAt = m.calendar.minuteOfDay(v) } }, displayedComponents: .hourAndMinute).frame(minHeight: 48)
                Toggle(isOn: Binding { p.irregularShifts } set: { v in m.change { $0.profile.irregularShifts = v } }) { Row(title: "I work changing shifts", detail: "Leaves out remarks about a regular bedtime") { EmptyView() } }.tint(Tone.sleep.mark)
            }
            Group_(title: "Heart", note: "Only change this if you’ve really seen a higher number, such as in a test. It sets what counts as easy or hard.") {
                Row(title: "Highest heart rate", detail: p.topHeart == nil ? "Estimated: \(w.number(a.limits.top)) bpm" : "Set by you", stacks: true) { Picker("Highest heart rate", selection: Binding { p.topHeart } set: { v in m.change { $0.profile.topHeart = v } }) { Text("Automatic").tag(Double?.none); ForEach(Array(stride(from: 130.0, through: 225, by: 1)), id: \.self) { Text(w.number($0)).tag(Double?.some($0)) } }.labelsHidden().tint(Ink.act) }
            }
        }
    }
}

struct FollowsView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        PlainPage(title: "What you follow") {
            Text("Turn off what you don’t care about. It disappears from the app, and your data stays.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            ForEach([false, true], id: \.self) { opt in
                Group_(title: opt ? "Only if you want it" : "The basics") { ForEach(Topic.allCases.filter { $0.optional == opt }) { t in
                    Toggle(isOn: Binding { m.records.follows(t) } set: { v in m.change { if v { $0.settings.follows.insert(t) } else { $0.settings.follows.remove(t) } }; if !v, (t == .training && m.tab == .training) || (t == .journal && m.tab == .journal) { m.tab = .today }; if v, !m.isExample { Task { try? await m.health.ask([t]); await m.readAgain() } } }) { Row(icon: t.symbol, tint: t.tone.text, title: t.name, detail: t.about) { EmptyView() } }.tint(t.tone.mark).accessibilityIdentifier("follows-\(t.rawValue)")
                } }
            }
        }
    }
}

// MARK: Goals

struct GoalsView: View {
    @Environment(AppModel.self) private var m
    @State private var adding = false
    var body: some View {
        let a = m.a, w = a.words, t = a.today
        PlainPage(title: "Goals", wash: .training) {
            Text(m.records.goals.isEmpty ? "No goals, and that’s fine" : "This week so far").font(.title.weight(.bold)).padding(.horizontal, 4)
            Text("Goals count by the week, so one missed day changes little. There are no streaks to lose.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            ForEach(m.records.goals) { g in
                let p = a.progress(g, week: t), mins: Bool = { if case .activeMinutes = g.kind { true } else { false } }()
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 2) { Text(w.goalName(g.kind, m.records.habits)).font(.title3.weight(.semibold)); Text(g.paused ? "Paused" : p.done >= p.of ? "Done for this week" : mins ? "\(w.number(p.done)) of \(w.number(p.of)) minutes" : "\(w.number(p.done)) of \(w.count(Int(p.of), "day"))").font(.subheadline).foregroundStyle(Ink.sub) }
                        Spacer(); Menu { Button(g.paused ? "Go on" : "Pause") { set(g.id) { $0.paused.toggle() } }; Button("Remove", role: .destructive) { m.change { $0.goals.removeAll { $0.id == g.id } } } } label: { Image(systemName: "ellipsis").font(.headline).frame(width: 44, height: 36) }.tint(Ink.main).accessibilityLabel("Change this goal")
                    }
                    if mins { GeometryReader { x in ZStack(alignment: .leading) { Capsule().fill(Ink.track); Capsule().fill(Tone.training.mark.gradient).frame(width: max(14, x.size.width * CGFloat(min(1, p.done / max(1, p.of))))) } }.frame(height: 14).accessibilityHidden(true) }
                    else { HStack(spacing: 8) { ForEach(0..<7, id: \.self) { i in let d = t.weekStart + i, on = d <= t && a.done(g, on: d); VStack(spacing: 5) { ZStack { Circle().fill(on ? AnyShapeStyle(Tone.training.mark.gradient) : AnyShapeStyle(Ink.track)); if on { Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(.white) } }.frame(height: 32); Text(Words.weekdays[i].prefix(1)).font(.caption2.weight(d == t ? .bold : .medium)).foregroundStyle(d == t ? Ink.main : Ink.axis) }.frame(maxWidth: .infinity) } }.accessibilityHidden(true) }
                }.opacity(g.paused ? 0.55 : 1).padding(18).background(Ink.card, in: .rect(cornerRadius: 26, style: .continuous))
            }
            Button { adding = true } label: { Label("Add a goal", systemImage: "plus") }.buttonStyle(MainButton()).accessibilityIdentifier("addGoal")
        }.sheet(isPresented: $adding) { AddGoalView() }
    }
    private func set(_ id: UUID, _ f: (inout Goal) -> Void) { m.change { r in if let i = r.goals.firstIndex(where: { $0.id == id }) { f(&r.goals[i]) } } }
}
struct AddGoalView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.dismiss) private var dismiss
    @State private var pick = 0
    @State private var week = 5
    @State private var own = ""
    var body: some View {
        let w = m.words, k = kinds
        SheetFrame(title: "New goal", done: "Add", canDone: pick < k.count || !own.trimmingCharacters(in: .whitespaces).isEmpty, action: add) {
            Group_ {
                ForEach(k.indices, id: \.self) { i in Button { pick = i; week = k[i].1 } label: { HStack { Text(w.goalName(k[i].0, m.records.habits)).foregroundStyle(Ink.main); Spacer(); Image(systemName: pick == i ? "checkmark.circle.fill" : "circle").foregroundStyle(pick == i ? Tone.training.text : Ink.axis) }.frame(minHeight: 48).contentShape(.rect) }.buttonStyle(.plain) }
                HStack { TextField("Something else", text: $own).onChange(of: own) { pick = k.count }; Image(systemName: pick == k.count ? "checkmark.circle.fill" : "circle").foregroundStyle(pick == k.count ? Tone.training.text : Ink.axis) }.frame(minHeight: 48)
            }
            if !(pick < k.count && k[pick].1 == 7) { Group_(note: "Start lower than you think. You can raise it later.") { Stepper(value: $week, in: 1...7) { Text("\(w.count(week, "day")) a week").font(.body.weight(.medium)) }.frame(minHeight: 48) } }
        }
    }
    private var kinds: [(Goal.Kind, Int)] {
        var o: [(Goal.Kind, Int)] = [(.sleepHours(7), 5), (.sameBedtime, 5), (.activeMinutes(150), 7), (.strengthDays(2), 2), (.stepsDays(7000), 5)]
        if m.records.follows(.food) { o.append((.water(2000), 5)) }
        return o + m.records.habits.filter { ["walk", "sunlight", "read", "stretch", "meditate"].contains($0.id) || $0.custom }.map { (.habit($0.id), 4) }
    }
    private func add() { m.change { $0.goals.append(.init(kind: pick < kinds.count ? kinds[pick].0 : .custom(own.trimmingCharacters(in: .whitespaces)), perWeek: week, since: m.today)) }; m.say("Goal added"); dismiss() }
}

// MARK: Breaks

struct BreaksView: View {
    @Environment(AppModel.self) private var m
    @State private var why = Break.Reason.rest
    @State private var open = true
    @State private var until = Clock.now.addingTimeInterval(3 * 86_400)
    static func name(_ r: Break.Reason) -> String { switch r { case .rest: "A rest"; case .ill: "I’m ill"; case .injured: "I’m injured"; case .vacation: "Vacation"; case .other: "Something else" } }
    var body: some View {
        let w = m.words, t = m.today, now = m.records.onBreak(t)
        PlainPage(title: "Take a break", wash: .recovery) {
            Text(now == nil ? "Life gets in the way sometimes" : "You’re on a break").font(.title.weight(.bold)).padding(.horizontal, 4)
            Text("On a break there are no scores, goals or reminders. These days don’t count toward your usual, so coming back is easy.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if let b = now {
                Group_ { Row(title: Self.name(b.reason), detail: "Since \(w.date(b.from))" + (b.to.map { ", until \(w.date($0))" } ?? "")) { EmptyView() } }
                Button("I’m back") { m.change { r in if let i = r.breaks.lastIndex(where: { $0.id == b.id }) { if b.from == t { r.breaks.remove(at: i) } else { r.breaks[i].to = t - 1 } } }; m.say("Welcome back"); Reminder.plan(m) }.buttonStyle(MainButton()).accessibilityIdentifier("endBreak")
            } else {
                FlowLayout { ForEach(Break.Reason.allCases, id: \.self) { r in Button { why = r } label: { Pill(text: Self.name(r), on: why == r, tone: .recovery) }.buttonStyle(.plain) } }
                Group_ { Toggle("Until I say I’m back", isOn: $open).tint(Tone.recovery.mark).frame(minHeight: 48); if !open { DatePicker("Last day", selection: $until, in: m.now..., displayedComponents: .date).frame(minHeight: 48) } }
                Button("Start the break") { m.change { $0.breaks.append(.init(reason: why, from: t, to: open ? nil : Day(until, m.calendar))) }; m.say("Break started. Take care."); Reminder.plan(m) }.buttonStyle(MainButton()).accessibilityIdentifier("startBreak")
            }
            let old = m.records.breaks.filter { $0.id != now?.id }
            if !old.isEmpty { Group_(title: "Earlier breaks") { ForEach(old.reversed()) { b in Row(title: Self.name(b.reason), detail: "\(w.date(b.from)) to \(b.to.map { w.date($0) } ?? "now")") { Button { m.change { $0.breaks.removeAll { $0.id == b.id } } } label: { Image(systemName: "trash").foregroundStyle(Ink.axis).frame(width: 40, height: 40) }.accessibilityLabel("Delete") } } } }
        }
    }
}

// MARK: Reminders

struct RemindersView: View {
    @Environment(AppModel.self) private var m
    @State private var denied = false
    var body: some View {
        let r = m.records.settings.reminders
        PlainPage(title: "Reminders", wash: .energy) {
            Text("All of these are off until you turn them on. They never say anything about your health on the Lock Screen.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if denied { NotYet(title: "Notifications are off", text: "Turn them on for PulseCore in the Settings app, then come back.", icon: "bell.slash.fill", action: ("Open Settings", { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } })) }
            Group_ {
                one("Good morning", "When last night is ready", \.morning, "remindMorning"); if r.morning { time("At", \.morningAt) }
                one("Evening check-in", "A nudge to write down your day", \.checkIn, "remindCheckIn"); if r.checkIn { time("At", \.checkInAt) }
                one("Time to wind down", "45 minutes before lights out", \.bedtime, "remindBed")
                one("Your week", "Sunday morning", \.week, "remindWeek")
                one("Something unusual", "At most once a day", \.unusual, "remindUnusual")
                if m.records.follows(.medicines) { one("Medicines", "At the times you set", \.medicines, "remindMedicines") }
            }
            if r.any { Group_(title: "Quiet hours", note: "Medicines and bedtime still come at their own time.") { time("From", \.quietFrom); time("To", \.quietTo) } }
        }
    }
    private func one(_ t: String, _ d: String, _ k: WritableKeyPath<Reminders, Bool>, _ id: String) -> some View {
        Toggle(isOn: Binding { m.records.settings.reminders[keyPath: k] } set: { v in
            if !v || m.isExample { m.change { $0.settings.reminders[keyPath: k] = v }; Reminder.plan(m); return }
            Task { let ok = await Reminder.allow(); denied = !ok; if ok { m.change { $0.settings.reminders[keyPath: k] = true }; Reminder.plan(m) } }
        }) { Row(title: t, detail: d) { EmptyView() } }.tint(Tone.recovery.mark).accessibilityIdentifier(id)
    }
    private func time(_ t: String, _ k: WritableKeyPath<Reminders, Int>) -> some View {
        DatePicker(t, selection: Binding { m.today.date(m.calendar).addingTimeInterval(Double(m.records.settings.reminders[keyPath: k]) * 60) } set: { v in m.change { $0.settings.reminders[keyPath: k] = m.calendar.minuteOfDay(v) }; Reminder.plan(m) }, displayedComponents: .hourAndMinute).frame(minHeight: 48)
    }
}

// MARK: Apple Health

struct HealthView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.openURL) private var open
    var body: some View {
        let w = m.words, d = m.a.data
        PlainPage(title: "Apple Health", wash: .heart) {
            Text(d.isEmpty ? "Nothing came in yet" : "\(w.count((d.lastDay ?? m.today) - (d.firstDay ?? m.today) + 1, "day")) of history").font(.title.weight(.bold)).padding(.horizontal, 4)
            Text("PulseCore reads Apple Health on this phone and keeps what it works out here. Nothing is sent anywhere.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if !d.isEmpty { Group_(title: "What came in", note: "A gap here means your phone or watch didn’t record it, or you didn’t share it.") { ForEach(coverage(d), id: \.0) { n, s, t, v in HStack(spacing: 10) { Image(systemName: s).font(.body.weight(.semibold)).foregroundStyle(t.text).frame(width: 26); Text(n).font(.subheadline.weight(.medium)).foregroundStyle(Ink.main).frame(width: 96, alignment: .leading); HStack(spacing: 1.5) { ForEach(v.indices, id: \.self) { RoundedRectangle(cornerRadius: 2).fill(v[$0] ? AnyShapeStyle(t.mark) : AnyShapeStyle(Ink.track)).frame(height: 22) } } }.frame(minHeight: 40).accessibilityElement(children: .ignore).accessibilityLabel("\(n), on \(v.filter { $0 }.count) of the last 30 days") } }
                Text("Each stripe is one of the last 30 days.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6) }
            if !d.sources.isEmpty { Group_(title: "Where it comes from") { ForEach(d.sources) { s in Row(title: s.device.map { "\(s.name), \($0)" } ?? s.name, detail: s.kinds.sorted().joined(separator: ", ")) { EmptyView() } } } }
            if !m.isExample {
                if case .reading(let p, let t) = m.importing { ImportCard(share: p, text: t) }
                Group_ {
                    Toggle(isOn: Binding { m.records.settings.saveToHealth } set: { v in m.change { $0.settings.saveToHealth = v } }) { Row(title: "Save what I add to Apple Health", detail: "Weight, food, blood pressure and breathing") { EmptyView() } }.tint(Tone.recovery.mark)
                    Button { Task { try? await m.health.ask(m.records.settings.follows); await m.readAgain() } } label: { Row(title: "Read everything again", detail: "If something is missing or looks wrong") }.buttonStyle(.plain)
                    Button { if let u = URL(string: "x-apple-health://") { open(u) } } label: { Row(title: "Change what you share", detail: "In Health: your picture, Apps, PulseCore") }.buttonStyle(.plain)
                }
            }
        }
    }
    private func coverage(_ d: Dataset) -> [(String, String, Tone, [Bool])] {
        let a = m.a, t = a.today, r = days(t - 29, t), f = m.records.settings.follows
        var o: [(String, String, Tone, [Bool])] = []
        if f.contains(.sleep) { o.append(("Sleep", "moon.stars.fill", .sleep, r.map { a.sleep[$0] != nil })) }
        if f.contains(.heart) { o.append(("Heart rate", "heart.fill", .heart, r.map { d.heart[$0].map { $0.coverage > 0.05 } ?? false })); o.append(("Night signs", "waveform.path.ecg", .recovery, r.map { d[.variation, $0] != nil || d[.breathing, $0] != nil })) }
        if f.contains(.movement) { o.append(("Steps", "figure.walk", .movement, r.map { d[.steps, $0] != nil })) }
        if f.contains(.training) { o.append(("Workouts", "figure.run", .training, r.map { !a.workouts(on: $0).isEmpty })) }
        if f.contains(.weight) { o.append(("Weight", "scalemass.fill", .weight, r.map { d[.weight, $0] != nil })) }
        if f.contains(.food) { o.append(("Food", "fork.knife", .food, r.map { d[.energyIn, $0] != nil || d[.water, $0] != nil })) }
        return o
    }
}

// MARK: Privacy

struct PrivacyView: View {
    @Environment(AppModel.self) private var m
    @State private var sure = false
    @State private var file: URL?
    @State private var making = false
    @State private var noCode = false
    var body: some View {
        PlainPage(title: "Privacy and your data", wash: .labs) {
            Text("It stays on this phone").font(.title.weight(.bold)).padding(.horizontal, 4)
            Group_ {
                Row(icon: "iphone", tint: Tone.recovery.text, title: "No account, and nothing is sent to us", detail: "PulseCore has no way to send your data anywhere") { EmptyView() }
                Row(icon: "eye.slash.fill", tint: Tone.recovery.text, title: "No tracking and no ads", detail: "Nobody counts what you tap") { EmptyView() }
                Row(icon: "key.fill", tint: Tone.recovery.text, title: "Locked with your phone", detail: "The files can’t be opened while your phone is locked, except for a workout under way. What you wrote is part of your own iPhone backup. What came from Health is not.") { EmptyView() }
            }
            Group_ {
                Toggle(isOn: Binding { m.records.settings.lock } set: { v in if m.isExample { m.change { $0.settings.lock = v } } else { Task { if await Lock.open() { m.change { $0.settings.lock = v } } } } }) { Row(icon: "faceid", tint: Tone.labs.text, title: "Ask for \(Lock.kind)", detail: "Each time you open PulseCore") { EmptyView() } }.tint(Tone.recovery.mark).accessibilityIdentifier("lock")
                if Rephrase.available { Toggle(isOn: Binding { m.records.settings.useAppleModel } set: { v in m.change { $0.settings.useAppleModel = v } }) { Row(icon: "text.bubble.fill", tint: Tone.labs.text, title: "Friendlier answers in Ask", detail: "Apple Intelligence on this phone words them. It never sees your raw data.") { EmptyView() } }.tint(Tone.recovery.mark) }
            }
            Group_(title: "Save a copy", note: "Tables open in Numbers or Excel. The full copy holds everything. Keep it somewhere safe, because it isn’t locked.") {
                if let f = file { ShareLink(item: f) { Row(icon: "square.and.arrow.up", tint: Ink.act, title: "Share or save the copy", detail: f.lastPathComponent) }.buttonStyle(.plain).accessibilityIdentifier("shareCopy") }
                else { Button { make() } label: { Row(icon: "tray.and.arrow.down.fill", tint: Ink.act, title: making ? "Making your copy" : "Make a copy of everything") { if making { ProgressView() } else { Chevron() } } }.buttonStyle(.plain).disabled(making).accessibilityIdentifier("makeCopy") }
            }
            if !m.isExample { Group_(note: "Apple Health is not touched. To stop sharing, open Health, your picture, Apps, PulseCore.") { Button { sure = true } label: { Row(icon: "trash.fill", tint: Tone.heart.text, title: "Delete everything in PulseCore") }.buttonStyle(.plain).accessibilityIdentifier("deleteAll") } }
        }
        .confirmationDialog("Delete everything in PulseCore?", isPresented: $sure, titleVisibility: .visible) { Button("Delete everything", role: .destructive) { Task { await m.deleteEverything() } }.accessibilityIdentifier("reallyDelete") } message: { Text("Your journal, strength log, lab results, medicines and settings will be gone for good.") }
    }
    private func make() {
        making = true
        let a = m.a, day = m.today.description, ex = m.isExample
        Task { file = await Task.detached { try? Copy.make(a, day, ex) }.value; making = false; if file == nil { m.say("The copy couldn’t be made. Check your free space.") } }
    }
}
nonisolated enum Copy {
    /// A folder with one table for each kind of thing and one full file, zipped by the system.
    static func make(_ a: Analysis, _ day: String, _ example: Bool) throws -> URL {
        let fm = FileManager.default, top = URL.temporaryDirectory.appending(path: "copy-" + UUID().uuidString, directoryHint: .isDirectory), dir = top.appending(path: "PulseCore \(example ? "example " : "")\(day)", directoryHint: .isDirectory)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.protectionKey: FileProtectionType.complete])
        for (n, t) in Export.csv(a) { try Data(t.utf8).write(to: dir.appending(path: n)) }
        try Export.encoder().encode(a.records).write(to: dir.appending(path: "everything-you-wrote.json"))
        try Export.encoder().encode(a.data).write(to: dir.appending(path: "from-apple-health.json"))
        var out: URL?, err: NSError?, bad: Error?
        NSFileCoordinator().coordinate(readingItemAt: dir, options: .forUploading, error: &err) { z in
            let to = URL.temporaryDirectory.appending(path: dir.lastPathComponent + ".zip"); try? fm.removeItem(at: to)
            do { try fm.copyItem(at: z, to: to); out = to } catch { bad = error }
        }
        try? fm.removeItem(at: top)
        if let e = err ?? bad { throw e }
        return out!
    }
}

// MARK: Advanced

struct AdvancedView: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        let a = m.a, w = a.words, t = a.today, b = a.data.beats.last, v = b.flatMap { Variation(gaps: $0.gaps) }, clean = b.map { $0.gaps.filter { $0 >= 300 && $0 <= 2000 } } ?? []
        PlainPage(title: "Advanced data") {
            Text("For people who like the technical names. The rest of the app never needs them.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            if let b, let v {
                Card(tone: .heart, icon: "circle.grid.cross.fill", label: "Poincaré plot, \(w.date(Day(b.at, a.calendar))) at \(w.time(b.at))", title: "Each gap between beats next to the one before", note: "SD1 is the width of the cloud, SD2 its length.") {
                    Chart { ForEach(Array(zip(clean, clean.dropFirst()).enumerated()), id: \.offset) { _, p in PointMark(x: .value("This gap (ms)", p.0), y: .value("Next gap (ms)", p.1)).symbolSize(34).foregroundStyle(Tone.heart.mark.opacity(0.55)) } }
                        .chartXScale(domain: .automatic(includesZero: false)).chartYScale(domain: .automatic(includesZero: false)).chartXAxisLabel("RR n (ms)").chartYAxisLabel("RR n+1 (ms)").frame(height: 260)
                }
                Group_(title: "Heart rate variability", note: "From \(v.count) beats. \(v.dropped) left out as misread. Short recordings by a watch, so compare only with your own.") {
                    line("RMSSD", w.number(v.rmssd, 1) + " ms"); line("ln RMSSD", w.number(v.lnRmssd, 2)); line("SDNN", w.number(v.sdnn, 1) + " ms"); line("pNN50", w.number(v.pnn50, 1) + "%"); line("SD1, SD2", "\(w.number(v.sd1, 1)), \(w.number(v.sd2, 1)) ms"); line("Mean RR", w.number(v.meanGap) + " ms"); line("Coefficient of variation", w.number(v.coefficient, 1) + "%")
                }
            } else { NotYet(title: "No beat-to-beat data", text: "Apple Watch saves it with some of its readings. It appears here on its own.", icon: "waveform.path.ecg") }
            let g = a.sleep.regularity(upTo: t), rh = a.sleep.rhythm(upTo: t)
            Group_(title: "Sleep timing", note: "Over the last 28 nights.") {
                line("Sleep regularity index", g.map { w.number($0) } ?? "Not enough nights"); line("Social jetlag", rh?.weekendShift.map { w.hm(abs($0)) } ?? "Not enough nights"); line("Chronotype (MSFsc)", rh?.bodyClock.map { w.pastNoon($0) } ?? "Not enough nights")
            }
            let d = days(t - 42, t).map { a.dailyLoad[$0] ?? 0 }
            if d.contains(where: { $0 > 0 }) { let s = Stats.movingAverage(d, days: 7).last ?? 0, l = Stats.movingAverage(d, days: 28).last ?? 0; Group_(title: "Training load", note: "Banister TRIMP with moving averages. The ratio describes a change, it does not predict injury.") { line("Acute, 7 days", w.number(s, 1)); line("Chronic, 28 days", w.number(l, 1)); line("Ratio", l > 0 ? w.number(s / l, 2) : "None"); line("Monotony", Training.monotony(Array(d.suffix(7))).map { w.number($0, 2) } ?? "None"); line("Highest heart rate used", "\(w.number(a.limits.top)) bpm") } }
            Group_(title: "What Apple calls it") { line("Heartbeat variation", "SDNN"); line("Fitness", "Cardio fitness, VO2 max"); line("Light sleep", "Core sleep"); line("Heart recording", "ECG") }
        }
    }
    private func line(_ t: String, _ v: String) -> some View { Row(title: t) { Text(v).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Ink.main).multilineTextAlignment(.trailing) }.accessibilityElement(children: .combine) }
}

// MARK: How it works

struct HowView: View {
    private let all: [(String, Tone, String, String)] = [
        ("leaf.fill", .recovery, "Recovery", "Compares last night with your own last 60 days: how much your heartbeat varied, your heart rate asleep, how long you slept next to what you need, and recent training. Breathing and wrist temperature count a little. It needs 14 nights. The mix is our own choice, so it won’t match other apps."),
        ("moon.stars.fill", .sleep, "Sleep", "The times and parts come from your watch. The sleep you need is worked out from your own longer nights and kept inside what experts advise for your age."),
        ("bolt.fill", .energy, "Energy", "An estimate of how awake you’ll feel. It mixes how long you’ve been up, your body’s daily rhythm, last night’s recovery and what you did today."),
        ("waveform", .energy, "Stress", "How much faster your heart beats while you sit still, next to your own calm hours. Workouts and walking are left out. It can’t tell worry from coffee or joy."),
        ("figure.run", .training, "Training", "Easy, steady, hard and very hard come from your heart rate, between your resting and your highest. Without a heart rate, how hard it felt is used."),
        ("ruler.fill", .pattern, "Your usual", "The middle 8 of 10 of your own recent days. Breaks are left out. PulseCore never compares you with other people."),
        ("sparkle.magnifyingglass", .pattern, "Patterns", "Compares days with and without a habit, after taking out what the day of the week explains. A link is only shown if pure chance would rarely give it. It still isn’t proof."),
        ("flask.fill", .pattern, "Tests", "Days are picked at random. Only days that went to plan are compared."),
        ("circle.dotted", .cycle, "Cycle", "Counted from your last six cycles. The more they vary, the wider the range of days."),
        ("testtube.2", .labs, "Lab results", "The numbers and the ranges are your lab’s own. PulseCore only shows where you are in them and how they change.")
    ]
    @State private var open: Set<String> = ["Recovery"]
    var body: some View {
        PlainPage(title: "How it works", wash: .pattern) {
            Text("Every result compares you with yourself").font(.title.weight(.bold)).padding(.horizontal, 4)
            Text("When there’s too little to go on, PulseCore says so instead of guessing.").font(.callout).foregroundStyle(Ink.sub).padding(.horizontal, 4)
            ForEach(all, id: \.2) { s, t, n, d in
                VStack(alignment: .leading, spacing: 10) {
                    Button { withAnimation(.snappy) { if open.contains(n) { open.remove(n) } else { open.insert(n) } } } label: { HStack(spacing: 12) { Image(systemName: s).font(.body.weight(.semibold)).foregroundStyle(t.darkInk ? Color(hex: 0x231500) : .white).frame(width: 38, height: 38).background(t.darkInk ? AnyShapeStyle(t.mark) : AnyShapeStyle(t.field), in: .rect(cornerRadius: 12, style: .continuous)); Text(n).font(.headline).foregroundStyle(Ink.main); Spacer(); Image(systemName: "chevron.down").font(.footnote.weight(.bold)).foregroundStyle(Ink.axis).rotationEffect(.degrees(open.contains(n) ? 180 : 0)) }.contentShape(.rect) }.buttonStyle(.plain).accessibilityHint(open.contains(n) ? "Closes" : "Opens")
                    if open.contains(n) { Text(d).font(.subheadline).foregroundStyle(Ink.sub).fixedSize(horizontal: false, vertical: true) }
                }.padding(14).background(Ink.card, in: .rect(cornerRadius: 22, style: .continuous))
            }
            Text("PulseCore is not a medical device and doesn’t find illnesses.").font(.footnote).foregroundStyle(Ink.sub).padding(.horizontal, 6)
        }
    }
}
