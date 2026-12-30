import SwiftUI
import PulseEngine

@main struct PulseCoreApp: App {
    @State private var model: AppModel
    init() {
        #if DEBUG
        _model = State(initialValue: Launch.model())
        #else
        _model = State(initialValue: AppModel())
        #endif
        Shared_.model = _model.wrappedValue
    }
    var body: some Scene { WindowGroup { RootView().environment(model) } }
}
/// Lets Siri and Shortcuts reach the open app.
enum Shared_ { static var model: AppModel? }

struct RootView: View {
    @Environment(AppModel.self) private var m
    @Environment(\.scenePhase) private var scene
    @State private var hidden = false

    var body: some View {
        ZStack {
            switch m.phase {
            case .opening: Ink.page.ignoresSafeArea()
            case .start: StartFlow().transition(.opacity)
            case .damaged: DamagedView()
            case .ready: MainTabs().transition(.opacity)
            }
            if m.locked { LockView() } else if hidden, m.records.settings.lock { Ink.page.ignoresSafeArea().overlay { Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(Ink.axis) } }
        }
        .animation(.smooth, value: m.phase)
        .task {
            #if DEBUG
            if await Launch.run(m) { if m.isExample, !Launch.has("-tall"), !Launch.has("-shot") { await m.workout.bringBack(example: true); await m.showWhatWasGoingOn() }; return }
            #endif
            await m.open()
        }
        .onChange(of: scene) { _, s in
            hidden = s != .active
            if s == .background, m.records.settings.lock { m.locked = true }
            if s == .active { Task { await m.wake() } }
        }
        .onOpenURL { m.open(url: $0) }
    }
}

struct LockView: View {
    @Environment(AppModel.self) private var m
    /// An open sheet is covered too, but only the screen behind it asks for Face ID.
    var asks = true
    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill").font(.system(size: 44)).foregroundStyle(Tone.recovery.text)
            Text("PulseCore is locked").font(.title2.weight(.bold))
            Button("Open") { Task { await open() } }.buttonStyle(MainButton()).frame(width: 200)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.page).task { if asks { await open() } }
    }
    private func open() async { if await Lock.open() { m.locked = false } }
}

/// Shown if the file with the person's own notes can't be read. It is never overwritten without asking.
struct DamagedView: View {
    @Environment(AppModel.self) private var m
    @State private var sure = false
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Text("Your notes couldn’t be opened").font(.title.weight(.bold))
            Text("The file may be damaged, or your iPhone may still be locked. Unlock your iPhone and open PulseCore again. Nothing has been deleted.").foregroundStyle(Ink.sub)
            Spacer()
            Button("Delete my notes and start again", role: .destructive) { sure = true }.buttonStyle(QuietButton())
        }.padding(24).frame(maxWidth: .infinity, alignment: .leading).background(Ink.page)
        .confirmationDialog("Delete everything you wrote in PulseCore?", isPresented: $sure, titleVisibility: .visible) { Button("Delete", role: .destructive) { Task { await m.deleteEverything() } } } message: { Text("Apple Health is not touched.") }
    }
}

struct MainTabs: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        @Bindable var m = m
        VStack(spacing: 0) {
            if m.isExample, !Self.bare { ExampleBar() }
            TabView(selection: $m.tab) {
                Tab("Today", systemImage: "sun.horizon.fill", value: Tab_.today) { stack(.today) { TodayView() } }
                if hasBody { Tab("Body", systemImage: "heart.fill", value: Tab_.body) { stack(.body) { BodyView() } } }
                if m.records.follows(.training) { Tab("Training", systemImage: "figure.run", value: Tab_.training) { stack(.training) { TrainingView() } } }
                if m.records.follows(.journal) { Tab("Journal", systemImage: "book.closed.fill", value: Tab_.journal) { stack(.journal) { JournalView() } } }
                Tab("Ask", systemImage: "text.bubble.fill", value: Tab_.ask, role: .search) { stack(.ask) { AskView() } }
            }
        }
        .tint(Ink.act)
        .sheet(item: $m.sheet) { s in SheetView(sheet: s).overlay { if m.locked { LockView(asks: false) } }.environment(m) }
        .overlay(alignment: .bottom) { if let t = m.toast { Toast(text: t).padding(.bottom, 74).transition(.move(edge: .bottom).combined(with: .opacity)).task(id: t) { try? await Task.sleep(for: .seconds(2.6)); m.toast = nil } } }
        .animation(.snappy, value: m.toast)
    }
    /// Pictures for the App Store leave the black bar out.
    private static var bare: Bool {
        #if DEBUG
        Launch.has("-nobar")
        #else
        false
        #endif
    }
    private var hasBody: Bool { true }
    private func stack<V: View>(_ t: Tab_, @ViewBuilder _ v: () -> V) -> some View {
        NavigationStack(path: Binding { m.paths[t] ?? [] } set: { m.paths[t] = $0 }) { v().navigationDestination(for: Route.self) { ScreenFor(route: $0).environment(\.pageDepth, 1) } }
    }
}
struct Toast: View { let text: String; var body: some View { Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Ink.page).padding(.horizontal, 18).padding(.vertical, 12).background(Ink.main, in: .capsule).padding(.horizontal, 24).accessibilityAddTraits(.isStaticText) } }

struct ExampleBar: View {
    @Environment(AppModel.self) private var m
    var body: some View {
        HStack(spacing: 8) {
            Text("Example. This is a made-up person.").font(.footnote.weight(.semibold)).lineLimit(2)
            Spacer(minLength: 4)
            Button("Leave") { Task { await m.leaveExample() } }.font(.footnote.weight(.bold)).padding(.horizontal, 12).frame(minHeight: 28).background(.white.opacity(0.2), in: .capsule).accessibilityIdentifier("leaveExample")
        }.foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 5).background { Color(0x0A0E14, 0x23282F).ignoresSafeArea(edges: .top) }
    }
}

struct ScreenFor: View {
    let route: Route
    var body: some View {
        switch route {
        case .recovery(let d): RecoveryView(day: d); case .unusual(let d): UnusualView(day: d)
        case .sleep(let d): SleepView(start: d); case .sleepTime: SleepTimeView(); case .tonight: TonightView()
        case .heart(let d): HeartView(start: d); case .variation: VariationView(); case .recordings: RecordingsView(); case .recording(let i): RecordingView(id: i); case .pressure: PressureView()
        case .energy(let d): EnergyView(day: d); case .stressDay(let d): StressDayView(start: d); case .movement: MovementView()
        case .workouts: WorkoutsView(); case .workout(let i): WorkoutView(id: i); case .strength: StrengthView(); case .exercise(let e): ExerciseView(id: e); case .fitness: FitnessView()
        case .weight: WeightView(); case .food: FoodView(); case .cycle: CycleView(); case .pregnancy: PregnancyView(); case .menopause: MenopauseView(); case .medicines: MedicinesView()
        case .labs: LabsView(); case .lab(let i): LabView(marker: i); case .labReport(let i): LabReportView(id: i)
        case .day(let d): DayView(day: d); case .habits: HabitsView(); case .patterns: PatternsView(); case .pattern(let i): PatternView(id: i); case .trials: TrialsView(); case .trial(let i): TrialView(id: i)
        case .lookBack: LookBackView(); case .years: YearsView()
        case .about: AboutView(); case .follows: FollowsView(); case .goals: GoalsView(); case .breaks: BreaksView(); case .reminders: RemindersView(); case .health: HealthView(); case .privacy: PrivacyView(); case .how: HowView()
        }
    }
}
struct SheetView: View {
    let sheet: Sheet
    var body: some View {
        switch sheet {
        case .you: YouView(); case .checkIn(let d): CheckInView(day: d); case .add: AddWorkoutView(); case .start: StartWorkoutView(); case .past: PastWorkoutView(); case .lift(let n): LiftView(plan: n); case .live: LiveWorkoutView(); case .breathe: BreatheView()
        case .addLab: AddLabView(); case .newTrial(let h, let o): NewTrialView(habit: h, outcome: o); case .follow: FollowMoreView(); case .addWeight: AddWeightView(); case .addPressure: AddPressureView(); case .addFood: AddFoodView(); case .flash: AddFlashView()
        }
    }
}
/// A sheet with a title, Cancel, and the one thing it is for.
struct SheetFrame<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var done: String?
    var canDone = true
    var cancel = "Cancel"
    var action: () -> Void = {}
    @ViewBuilder var content: Content
    var body: some View {
        NavigationStack {
            PageScroll { VStack(alignment: .leading, spacing: 18) { content }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 24) }
                .background(Ink.page).navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button(cancel) { dismiss() } }
                    if let done { ToolbarItem(placement: .confirmationAction) { Button(done) { action() }.disabled(!canDone) } }
                }
                .navigationDestination(for: Route.self) { ScreenFor(route: $0) }
        }
    }
}
