import Foundation

public enum Export {
    public static func encoder() -> JSONEncoder { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.sortedKeys]; return e }
    public static func decoder() -> JSONDecoder { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }

    static func cell(_ s: String) -> String {
        // A leading = + - @ can run as a formula in a spreadsheet.
        let safe = s.first.map { "=+@".contains($0) } == true ? "'" + s : s
        return safe.contains(where: { ",\"\n\r".contains($0) }) ? "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : safe
    }
    static func table(_ rows: [[String]]) -> String { rows.map { $0.map(cell).joined(separator: ",") }.joined(separator: "\r\n") + "\r\n" }
    static func num(_ v: Double?) -> String { v.map { $0 == $0.rounded() && abs($0) < 1e9 ? String(Int($0)) : String(format: "%.3f", $0) } ?? "" }

    /// File name to contents. One table for each kind of thing.
    public static func csv(_ a: Analysis) -> [String: String] {
        let d = a.data, r = a.records, iso = ISO8601DateFormatter()
        var out: [String: String] = [:]
        let metrics = Metric.allCases.filter { m in d.days.values.contains { $0[m] != nil } }
        out["days.csv"] = table([["day"] + metrics.map(\.rawValue) + ["recovery_estimate", "stress_estimate"]] + d.days.keys.sorted().map { k in [k.description] + metrics.map { num(d[$0, k]) } + [num(a.recoveryHistory[k]?.rounded()), num(a.stressHistory[k])] })
        out["sleep.csv"] = table([["woke_up_on", "fell_asleep", "woke_up", "asleep_min", "deep_min", "rem_min", "light_min", "awake_min", "to_fall_asleep_min", "source"]] + d.sleep.map { s in [Day(s.end, a.calendar).description, iso.string(from: s.start), iso.string(from: s.end), num(s.asleep), num(s.minutes(.deep)), num(s.minutes(.rem)), num(s.minutes(.light)), num(s.awake), num(s.toFallAsleep), s.source] })
        out["workouts.csv"] = table([["start", "kind", "minutes", "km", "kcal", "average_heart", "top_heart", "felt_1_to_10", "load_estimate", "source"]] + d.workouts.map { w in [iso.string(from: w.start), w.activity.rawValue, num(w.minutes), num(w.km), num(w.kcal), num(w.averageHeart), num(w.topHeart), w.felt.map(String.init) ?? "", num(a.load[w.id]), w.source] })
        let ids = Set(r.checkIns.values.flatMap(\.habits.keys)).sorted()
        // Empty means not recorded. It is never written as no.
        let head: [String] = ["day", "feeling_1_to_3", "energy", "stress", "mood", "focus", "soreness", "sleep_liked"]
        var checks: [[String]] = [head + ids.map { a.habit($0)?.name ?? $0 } + ["symptoms", "note"]]
        for k in r.checkIns.keys.sorted() {
            let c = r.checkIns[k]!
            var row: [String] = [k.description, c.feeling.map { String($0.rawValue) } ?? ""]
            for v in [c.energy, c.stress, c.mood, c.focus, c.soreness, c.sleepLiked] { row.append(v.map(String.init) ?? "") }
            for i in ids { row.append(c.habits[i].map { $0 == .yes ? "yes" : "no" } ?? "") }
            row.append(c.symptoms.sorted().joined(separator: "; ")); row.append(c.note)
            checks.append(row)
        }
        out["check-ins.csv"] = table(checks)
        var sets: [[String]] = [["start", "exercise", "set", "kg", "reps_or_seconds", "could_have_done_more"]]
        for l in r.lifts { for e in l.entries { for (i, s) in e.sets.enumerated() where s.done {
            sets.append([iso.string(from: l.start), r.exercise(e.exercise)?.name ?? e.exercise, String(i + 1), num(s.kg), String(s.reps), s.left.map(String.init) ?? ""])
        } } }
        out["strength.csv"] = table(sets)
        out["labs.csv"] = table([["day", "lab", "result", "name_on_report", "value", "unit", "lab_low", "lab_high"]] + r.labs.sorted { $0.day < $1.day }.flatMap { l in l.values.map { v in [l.day.description, l.lab, Marker.byID[v.marker]?.name ?? v.printedName, v.printedName, (v.sign ?? "") + num(v.value), v.unit, num(v.low), num(v.high)] } })
        out["blood-pressure.csv"] = table([["at", "upper", "lower", "pulse", "source"]] + d.pressure.map { [iso.string(from: $0.at), num($0.upper), num($0.lower), num($0.pulse), $0.source] })
        return out.filter { $0.value.split(separator: "\r\n").count > 1 }
    }
}
