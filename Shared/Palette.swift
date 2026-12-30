import SwiftUI

nonisolated extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, opacity: opacity)
    }
    /// One color in light mode, another in dark mode.
    init(_ light: UInt32, _ dark: UInt32) {
        #if os(watchOS)
        self.init(hex: dark)
        #else
        self.init(uiColor: UIColor { t in UIColor(Color(hex: t.userInterfaceStyle == .dark ? dark : light)) })
        #endif
    }
}

/// One deep color for each subject. The same subject has the same color everywhere: app, widgets and watch.
nonisolated struct Tone: Hashable {
    let name: String
    /// Top and bottom of the colored field.
    let top: Color, bottom: Color
    /// Small labels on white or black cards.
    let text: Color
    /// Main marks on cards.
    let mark: Color, soft: Color
    /// Energy is bright in light mode, so its text is dark there.
    var darkInk = false

    static func == (a: Tone, b: Tone) -> Bool { a.name == b.name }
    func hash(into h: inout Hasher) { h.combine(name) }

    var ink: Color { darkInk ? Color(0x231500, 0xFFFFFF) : .white }
    var field: LinearGradient { LinearGradient(colors: [top, bottom], startPoint: .init(x: 0.4, y: 0), endPoint: .init(x: 0.6, y: 1)) }

    static let recovery = Tone(name: "recovery", top: Color(0x04403B, 0x032A27), bottom: Color(0x0B7568, 0x084F47), text: Color(0x007D6C, 0x4FE0C5), mark: Color(0x17C7AE, 0x1FD6BB), soft: Color(0x5FE0A6, 0x7CF0B8))
    static let sleep = Tone(name: "sleep", top: Color(0x0E1850, 0x0A1138), bottom: Color(0x2A4FC4, 0x1C3383), text: Color(0x1C55E0, 0x7FB0FF), mark: Color(0x4A8BFF, 0x5C95FF), soft: Color(0x7DB1FF, 0x8FB6FF))
    static let heart = Tone(name: "heart", top: Color(0x97092F, 0x470619), bottom: Color(0xC41D44, 0x8F1636), text: Color(0xD81B47, 0xFF7C94), mark: Color(0xFF4D6D, 0xFF4D6D), soft: Color(0xFF9DAE, 0xFF9DAE))
    static let energy = Tone(name: "energy", top: Color(0xFFDC6B, 0x3F2500), bottom: Color(0xFFB347, 0x8C5207), text: Color(0xA35400, 0xFFC466), mark: Color(0xFFA02E, 0xFFB648), soft: Color(0xFFD071, 0xFFE3A3), darkInk: true)
    static let training = Tone(name: "training", top: Color(0x073F25, 0x052615), bottom: Color(0x0D6D3C, 0x0B4F2D), text: Color(0x1C7C36, 0x6FDE84), mark: Color(0x35B45A, 0x35AE57), soft: Color(0x7FD98A, 0x7DF09A))
    static let pattern = Tone(name: "pattern", top: Color(0x063F5E, 0x04283C), bottom: Color(0x086986, 0x084E65), text: Color(0x0B6E99, 0x6FD0F5), mark: Color(0x1C9AC9, 0x35A9EC), soft: Color(0x8ADCF8, 0x8ADCF8))
    static let movement = Tone(name: "movement", top: Color(0x07437D, 0x062B50), bottom: Color(0x1378C4, 0x0D548C), text: Color(0x0F68AE, 0x74BFFA), mark: Color(0x2196EE, 0x3AA5F5), soft: Color(0x93D0FF, 0x93D0FF))
    static let weight = Tone(name: "weight", top: Color(0x06404A, 0x042A31), bottom: Color(0x127687, 0x0C5360), text: Color(0x0B6C7C, 0x6BD3E4), mark: Color(0x1DA3B9, 0x2CB6CC), soft: Color(0x8FE0EC, 0x8FE0EC))
    static let food = Tone(name: "food", top: Color(0x33510A, 0x203405), bottom: Color(0x5C8A12, 0x42660B), text: Color(0x4C7410, 0xB3DB5E), mark: Color(0x86B92B, 0x9CCB3E), soft: Color(0xCBE58B, 0xCBE58B))
    static let cycle = Tone(name: "cycle", top: Color(0x741044, 0x48092A), bottom: Color(0xB3246D, 0x7C184B), text: Color(0xB01E68, 0xFF8CC0), mark: Color(0xE2468F, 0xEF5C9F), soft: Color(0xFFADD2, 0xFFADD2))
    static let pregnancy = Tone(name: "pregnancy", top: Color(0x8A2E22, 0x541A13), bottom: Color(0xC65640, 0x8A3829), text: Color(0xB0432F, 0xFF9C88), mark: Color(0xEE7058, 0xF57F68), soft: Color(0xFFC0B2, 0xFFC0B2))
    static let menopause = Tone(name: "menopause", top: Color(0x6B2D0C, 0x431B07), bottom: Color(0xAF5418, 0x773810), text: Color(0x99480F, 0xFFAE75), mark: Color(0xE57A2E, 0xF08A3E), soft: Color(0xFFC79E, 0xFFC79E))
    static let labs = Tone(name: "labs", top: Color(0x1B2532, 0x121922), bottom: Color(0x3B4F68, 0x283749), text: Color(0x3C526C, 0xA9C1DC), mark: Color(0x5B7FA8, 0x7FA3CC), soft: Color(0xB5CBE4, 0xB5CBE4))
    static let look = Tone(name: "look", top: Color(0x0D2B45, 0x091D2F), bottom: Color(0x1E6A74, 0x154A52), text: Color(0x17606A, 0x74CBD6), mark: Color(0x2A9DAB, 0x3BB0BE), soft: Color(0x95DDE5, 0x95DDE5))
}

/// Colors that carry a meaning inside charts.
nonisolated enum Ink {
    static let page = Color(0xF3F5F9, 0x000000)
    static let card = Color(0xFFFFFF, 0x14171C)
    static let main = Color(0x0A0E14, 0xF6F8FB)
    static let sub = Color(0x59626F, 0xA7B0BC)
    static let axis = Color(0x69727F, 0x8D97A4)
    static let grid = Color(0xE9EDF2, 0x262B32)
    static let track = Color(0xEEF1F5, 0x1F242B)
    static let act = Color(0x0A6CFF, 0x5AA2FF)

    static let asleep = Color(0x2A5BEB, 0x3D74F5), asleepSoft = Color(0x5B9BFF, 0x7DB1FF)
    static let rest = Color(0x2CC4AA, 0x1A8F7E), restSoft = Color(0x8BE3D2, 0x49CDB6)
    static let move = Color(0xFF6A3D, 0xFF6A3D), moveSoft = Color(0xFFB45C, 0xFFB45C)

    /// Effort, easy to very hard, on the green field.
    static let effort: [(Color, Color)] = [(Color(hex: 0xF2FFF6), Color(hex: 0xCFF7DC)), (Color(hex: 0x62DB90), Color(hex: 0x35BE6D)), (Color(hex: 0xFFE07A), Color(hex: 0xFFC93C)), (Color(hex: 0xFFA891), Color(hex: 0xFF8064))]
    /// The same levels on a card.
    static let effortCard: [Color] = [Color(0x9BE3B4, 0xB9F3CB), Color(0x2FAF62, 0x35BE6D), Color(0xF0B21C, 0xFFC93C), Color(0xF0644A, 0xFF8064)]
    static let good = Color(0x1FC98B, 0x2BDB9B), mid = Color(0xFFC233, 0xFFC233), low = Color(0xFF6B4A, 0xFF6B4A)
    static let calm: [Color] = [Color(0xFFF1D2, 0x2B2517), Color(0xFFD071, 0x7D5716), Color(0xFF9142, 0xE8803A), Color(0xDE2F4B, 0xFF4F62)]
    static let greens: [Color] = [Color(0xEEF1F5, 0x1F242B), Color(0x7FD98A, 0x23713A), Color(0x35B45A, 0x35AE57), Color(0x137A3A, 0x7DF09A)]
    static let said = Color(0x0A6CFF, 0x62A8FF)

    /// A color between the four calm-to-tense steps. k is 0 to 1.
    static func calmColor(_ k: Double) -> Color {
        let x = min(1, max(0, k)) * 3, i = min(2, Int(x))
        return calm[i].mix(with: calm[i + 1], by: x - Double(i))
    }
}

/// Sleep stages, lightest to deepest, on the night field.
nonisolated enum StageInk {
    static let awake = [Color(hex: 0xFFC0A0), Color(hex: 0xFF9166)], rem = [Color(hex: 0x8FF1FF), Color(hex: 0x45CDF2)], light = [Color(hex: 0x93BAFF), Color(hex: 0x6297FF)], deep = [Color.white, Color(hex: 0xD5E0FF)]
}
