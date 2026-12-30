import Foundation

public enum LabGroup: String, Sendable, CaseIterable, Codable {
    case fats, sugar, blood, iron, liver, kidney, thyroid, vitamins, salts, inflammation, hormones, other
    public var name: String {
        switch self {
        case .fats: "Cholesterol and fats"; case .sugar: "Blood sugar"; case .blood: "Blood count"; case .iron: "Iron"
        case .liver: "Liver"; case .kidney: "Kidneys"; case .thyroid: "Thyroid"; case .vitamins: "Vitamins"
        case .salts: "Salts and minerals"; case .inflammation: "Inflammation"; case .hormones: "Hormones"; case .other: "Other"
        }
    }
}

public struct Marker: Sendable, Identifiable, Hashable {
    public var id: String, name: String, group: LabGroup, unit: String
    /// What it is, in one plain sentence.
    public var about: String
    /// Other names labs print, lowercase.
    public var aliases: [String]
    /// Other units: value in that unit times the factor gives the main unit.
    public var units: [String: Double]
    init(_ id: String, _ name: String, _ group: LabGroup, _ unit: String, _ about: String, _ aliases: [String] = [], _ units: [String: Double] = [:]) {
        self.id = id; self.name = name; self.group = group; self.unit = unit; self.about = about; self.aliases = aliases; self.units = units
    }
    public static func == (a: Marker, b: Marker) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }

    public static let all: [Marker] = [
        .init("chol", "Total cholesterol", .fats, "mg/dL", "All the cholesterol in your blood added together.", ["cholesterol, total", "total cholesterol", "cholesterol total", "cholesterol"], ["mmol/L": 38.67]),
        .init("ldl", "LDL cholesterol", .fats, "mg/dL", "The kind that can build up in blood vessels.", ["ldl cholesterol", "ldl-cholesterol", "ldl chol calc", "ldl cholesterol calc", "ldl-c", "ldl"], ["mmol/L": 38.67]),
        .init("hdl", "HDL cholesterol", .fats, "mg/dL", "The kind that helps carry cholesterol away.", ["hdl cholesterol", "hdl-cholesterol", "hdl-c", "hdl"], ["mmol/L": 38.67]),
        .init("trig", "Triglycerides", .fats, "mg/dL", "Fat in the blood that your body uses for energy. Eating before the test raises it.", ["triglycerides", "triglyceride", "trig"], ["mmol/L": 88.57]),
        .init("nonhdl", "Non-HDL cholesterol", .fats, "mg/dL", "Total cholesterol without the HDL part.", ["non-hdl cholesterol", "non hdl cholesterol", "non-hdl"], ["mmol/L": 38.67]),
        .init("apob", "ApoB", .fats, "mg/dL", "Counts the particles that carry cholesterol into blood vessels.", ["apolipoprotein b", "apo b", "apob"], ["g/L": 100]),
        .init("lpa", "Lipoprotein(a)", .fats, "nmol/L", "A cholesterol particle that mostly runs in families.", ["lipoprotein (a)", "lipoprotein(a)", "lp(a)", "lp (a)"]),
        .init("glucose", "Glucose", .sugar, "mg/dL", "Sugar in your blood at the moment of the test.", ["glucose, fasting", "fasting glucose", "glucose, serum", "glucose"], ["mmol/L": 18.016]),
        .init("a1c", "HbA1c", .sugar, "%", "Your average blood sugar over about three months.", ["hemoglobin a1c", "haemoglobin a1c", "hba1c", "a1c"]),
        .init("insulin", "Insulin", .sugar, "uIU/mL", "The hormone that moves sugar from blood into cells.", ["insulin, fasting", "fasting insulin", "insulin"], ["pmol/L": 1 / 6.0]),
        .init("wbc", "White blood cells", .blood, "10^3/uL", "Cells that fight infection.", ["white blood cell count", "white blood cells", "wbc"]),
        .init("rbc", "Red blood cells", .blood, "10^6/uL", "Cells that carry oxygen.", ["red blood cell count", "red blood cells", "rbc"]),
        .init("hgb", "Hemoglobin", .blood, "g/dL", "The part of red blood cells that holds oxygen.", ["hemoglobin", "haemoglobin", "hgb", "hb"], ["g/L": 0.1]),
        .init("hct", "Hematocrit", .blood, "%", "How much of your blood is red blood cells.", ["hematocrit", "haematocrit", "hct"]),
        .init("mcv", "Red cell size", .blood, "fL", "The average size of your red blood cells.", ["mean corpuscular volume", "mcv"]),
        .init("plt", "Platelets", .blood, "10^3/uL", "Cells that help blood clot.", ["platelet count", "platelets", "plt"]),
        .init("ferritin", "Ferritin", .iron, "ng/mL", "How much iron your body has stored.", ["ferritin"], ["ug/L": 1]),
        .init("iron", "Iron", .iron, "ug/dL", "Iron moving around in your blood right now.", ["iron, total", "iron, serum", "serum iron", "iron"], ["umol/L": 5.585]),
        .init("tibc", "Iron-binding capacity", .iron, "ug/dL", "How much iron your blood could carry.", ["iron binding capacity", "total iron binding capacity", "tibc"], ["umol/L": 5.585]),
        .init("tsat", "Iron saturation", .iron, "%", "How full your iron carriers are.", ["iron saturation", "transferrin saturation", "% saturation"]),
        .init("alt", "ALT", .liver, "U/L", "A liver enzyme. It can rise after hard exercise too.", ["alanine aminotransferase", "alt (sgpt)", "sgpt", "alt"], ["IU/L": 1]),
        .init("ast", "AST", .liver, "U/L", "An enzyme from the liver and muscles.", ["aspartate aminotransferase", "ast (sgot)", "sgot", "ast"], ["IU/L": 1]),
        .init("alp", "Alkaline phosphatase", .liver, "U/L", "An enzyme from the liver and bones.", ["alkaline phosphatase", "alk phos", "alp"], ["IU/L": 1]),
        .init("ggt", "GGT", .liver, "U/L", "A liver enzyme.", ["gamma-glutamyl transferase", "gamma gt", "ggt"], ["IU/L": 1]),
        .init("bili", "Bilirubin", .liver, "mg/dL", "Left over when old red blood cells are broken down.", ["bilirubin, total", "total bilirubin", "bilirubin total", "bilirubin"], ["umol/L": 1 / 17.1]),
        .init("albumin", "Albumin", .liver, "g/dL", "The main protein in your blood, made by the liver.", ["albumin"], ["g/L": 0.1]),
        .init("creat", "Creatinine", .kidney, "mg/dL", "Waste from muscles that the kidneys clear.", ["creatinine, serum", "creatinine"], ["umol/L": 1 / 88.42]),
        .init("egfr", "Kidney filtering (eGFR)", .kidney, "mL/min", "An estimate of how well the kidneys filter.", ["egfr if nonafricn am", "estimated gfr", "egfr"], ["mL/min/1.73": 1, "mL/min/1.73m2": 1]),
        .init("bun", "Urea nitrogen", .kidney, "mg/dL", "Waste from protein that the kidneys clear.", ["urea nitrogen (bun)", "blood urea nitrogen", "urea nitrogen", "bun"], ["mmol/L": 2.801]),
        .init("uric", "Uric acid", .kidney, "mg/dL", "Waste from some foods and old cells.", ["uric acid"], ["umol/L": 1 / 59.48]),
        .init("tsh", "TSH", .thyroid, "mIU/L", "The signal that tells your thyroid how hard to work.", ["thyroid stimulating hormone", "tsh"], ["uIU/mL": 1]),
        .init("ft4", "Free T4", .thyroid, "ng/dL", "The main thyroid hormone, the part ready to use.", ["t4, free", "free t4", "t4,free(direct)", "ft4"], ["pmol/L": 1 / 12.87]),
        .init("ft3", "Free T3", .thyroid, "pg/mL", "The active thyroid hormone, the part ready to use.", ["t3, free", "free t3", "ft3"], ["pmol/L": 1 / 1.536]),
        .init("vitd", "Vitamin D", .vitamins, "ng/mL", "Your vitamin D store. It is often lower in winter.", ["vitamin d, 25-hydroxy", "vitamin d,25-oh,total", "25-hydroxyvitamin d", "vitamin d 25-hydroxy", "vitamin d"], ["nmol/L": 1 / 2.496]),
        .init("b12", "Vitamin B12", .vitamins, "pg/mL", "Needed for nerves and red blood cells.", ["vitamin b12", "vitamin b-12", "b12", "cobalamin"], ["pmol/L": 1.355]),
        .init("folate", "Folate", .vitamins, "ng/mL", "A B vitamin needed to make new cells.", ["folate, serum", "folic acid", "folate"], ["nmol/L": 1 / 2.266]),
        .init("na", "Sodium", .salts, "mmol/L", "Balances water in your body.", ["sodium"], ["mEq/L": 1]),
        .init("k", "Potassium", .salts, "mmol/L", "Keeps muscles and heartbeat working.", ["potassium"], ["mEq/L": 1]),
        .init("cl", "Chloride", .salts, "mmol/L", "Works with sodium to balance fluids.", ["chloride"], ["mEq/L": 1]),
        .init("ca", "Calcium", .salts, "mg/dL", "Used by bones, nerves and muscles.", ["calcium"], ["mmol/L": 4.008]),
        .init("mg", "Magnesium", .salts, "mg/dL", "Used by muscles and nerves.", ["magnesium"], ["mmol/L": 2.431]),
        .init("crp", "CRP", .inflammation, "mg/L", "Rises when there is inflammation, such as after a cold.", ["c-reactive protein, cardiac", "hs-crp", "c-reactive protein", "crp"], ["mg/dL": 10]),
        .init("esr", "Sed rate", .inflammation, "mm/hr", "A slow, general sign of inflammation.", ["sed rate by modified westergren", "sedimentation rate", "esr"]),
        .init("hcy", "Homocysteine", .inflammation, "umol/L", "A building block of protein that B vitamins help clear.", ["homocysteine"]),
        .init("testo", "Testosterone", .hormones, "ng/dL", "All the testosterone in your blood. It is highest in the morning.", ["testosterone, total", "testosterone, serum", "total testosterone", "testosterone"], ["nmol/L": 28.84]),
        .init("ftesto", "Free testosterone", .hormones, "pg/mL", "The small part of testosterone ready to use.", ["free testosterone(direct)", "testosterone, free", "free testosterone"]),
        .init("shbg", "SHBG", .hormones, "nmol/L", "A protein that carries sex hormones.", ["sex hormone binding globulin", "sex horm binding glob, serum", "shbg"]),
        .init("estradiol", "Estradiol", .hormones, "pg/mL", "The main form of estrogen. It changes through the cycle.", ["estradiol, sensitive", "estradiol", "oestradiol", "e2"], ["pmol/L": 1 / 3.671]),
        .init("prog", "Progesterone", .hormones, "ng/mL", "Rises in the second half of the cycle.", ["progesterone"], ["nmol/L": 1 / 3.18]),
        .init("fsh", "FSH", .hormones, "mIU/mL", "A signal from the brain to the ovaries or testes.", ["follicle stimulating hormone", "fsh"], ["IU/L": 1]),
        .init("lh", "LH", .hormones, "mIU/mL", "A signal from the brain to the ovaries or testes.", ["luteinizing hormone", "lh"], ["IU/L": 1]),
        .init("cortisol", "Cortisol", .hormones, "ug/dL", "A hormone that is high in the morning and low at night.", ["cortisol - am", "cortisol, am", "cortisol"], ["nmol/L": 1 / 27.59]),
        .init("dheas", "DHEA-S", .hormones, "ug/dL", "A hormone the body turns into others.", ["dhea-sulfate", "dhea sulfate", "dhea-s"], ["umol/L": 36.81]),
        .init("prolactin", "Prolactin", .hormones, "ng/mL", "A hormone that is high while breastfeeding.", ["prolactin"], ["mIU/L": 1 / 21.2])
    ]
    public static let byID: [String: Marker] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
    public static func find(_ name: String) -> Marker? {
        let n = clean(name)
        if let exact = all.first(where: { $0.aliases.contains(n) || $0.name.lowercased() == n }) { return exact }
        // Longest alias that the printed name starts with, as a whole word.
        var best: (Marker, Int)?
        for m in all {
            for a in m.aliases where n.hasPrefix(a) && a.count > (best?.1 ?? 0) {
                if let c = n.dropFirst(a.count).first, c.isLetter || c.isNumber { continue }
                best = (m, a.count)
            }
        }
        return best?.0
    }
    static func clean(_ s: String) -> String { s.lowercased().replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: CharacterSet(charactersIn: " .:*•")) }
    static func unitKey(_ u: String) -> String {
        var k = u.lowercased().replacingOccurrences(of: "µ", with: "u").replacingOccurrences(of: "μ", with: "u").replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "²", with: "2").replacingOccurrences(of: "³", with: "^3").replacingOccurrences(of: "⁶", with: "^6")
        for (a, b) in [("x10e3/ul", "10^3/ul"), ("x10^3/ul", "10^3/ul"), ("k/ul", "10^3/ul"), ("thousand/ul", "10^3/ul"), ("10*3/ul", "10^3/ul"), ("x10e6/ul", "10^6/ul"), ("m/ul", "10^6/ul"), ("million/ul", "10^6/ul"), ("10*6/ul", "10^6/ul"), ("mcg/", "ug/"), ("iu/l", "iu/l")] { k = k.replacingOccurrences(of: a, with: b) }
        return k
    }
    /// The value in the marker's main unit. Nil if the unit isn't one we can convert, so it is never compared by mistake.
    public func normal(_ v: Double, _ unit: String) -> Double? {
        let k = Self.unitKey(unit)
        if k == Self.unitKey(self.unit) { return v }
        if id == "a1c", k == "mmol/mol" { return 0.09148 * v + 2.152 } // IFCC to NGSP
        if let f = units.first(where: { Self.unitKey($0.key) == k })?.value { return v * f }
        return nil
    }
}

/// Finds results in the text of a lab report. What it finds is only a suggestion until the person has checked it.
public enum LabReader {
    public struct Found: Sendable, Equatable, Identifiable { public var id = UUID(); public var value: LabValue, line: String
        public static func == (a: Found, b: Found) -> Bool { a.value.marker == b.value.marker && a.value.value == b.value.value && a.line == b.line } }
    public struct Result: Sendable { public var found: [Found], day: Day?, lab: String? }

    static let unitPattern = #"(?:x?10[\^*Ee]?[36]/[uµμ]L|[KM]/[uµμ]L|(?:Thousand|Million)/[uµμ]L|m[Ll]/min(?:/1\.73(?:\s?m2|m²)?)?|mmol/mol|m?[uµμ]?IU/m?L|[munpµμ]?mol/L|[munpµμ]?c?g/[dmu]?L|mEq/L|[UI]{1,2}/L|mm/hr?|fL|pg|%)"#

    public static func read(_ text: String) -> Result {
        let lines = text.components(separatedBy: .newlines).map { $0.replacingOccurrences(of: "\t", with: "  ").trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var found: [Found] = [], seen: Set<String> = []
        for (i, l) in lines.enumerated() {
            guard let v = parse(l) ?? (Marker.find(l) != nil && i + 1 < lines.count ? parse(l + "  " + lines[i + 1]) : nil), !seen.contains(v.marker) else { continue }
            seen.insert(v.marker); found.append(.init(value: v, line: l))
        }
        return .init(found: found, day: day(lines), lab: lab(lines))
    }

    static func parse(_ line: String) -> LabValue? {
        // name, sign, number, optional flag, then unit and range in either order
        guard let m = line.range(of: #"^[A-Za-z%][A-Za-z0-9 ,\-/().%']*?[\s:]+(?=[<>]?\s?\d)"#, options: .regularExpression) else { return nil }
        var name = String(line[m]).trimmingCharacters(in: CharacterSet(charactersIn: " :."))
        var rest = String(line[m.upperBound...])
        // Names that hold a number, such as "Vitamin D, 25-Hydroxy" or "Vitamin B12".
        if Marker.find(name) == nil || name.lowercased().hasSuffix("vitamin d,") || name.lowercased() == "vitamin d", let r = rest.range(of: #"^(25[\- ]?(?:OH|Hydroxy)[A-Za-z, ]*|12)\s+(?=[<>]?\s?\d)"#, options: [.regularExpression, .caseInsensitive]) {
            name += " " + rest[r].trimmingCharacters(in: .whitespaces); rest = String(rest[r.upperBound...])
        }
        guard let marker = Marker.find(name), let n = rest.range(of: #"^[<>]?\s?\d+(?:[.,]\d+)?"#, options: .regularExpression) else { return nil }
        var number = rest[n].replacingOccurrences(of: " ", with: ""), sign: String?
        if let f = number.first, f == "<" || f == ">" { sign = String(f); number.removeFirst() }
        guard let value = Double(number.replacingOccurrences(of: ",", with: ".")) else { return nil }
        let tail = String(rest[n.upperBound...])
        let unit = tail.range(of: unitPattern, options: .regularExpression).map { String(tail[$0]) } ?? ""
        var low: Double?, high: Double?
        let noUnit = tail.replacingOccurrences(of: unitPattern, with: " ", options: .regularExpression)
        if let r = noUnit.range(of: #"\d+(?:\.\d+)?\s?(?:-|–|to)\s?\d+(?:\.\d+)?"#, options: .regularExpression) {
            let p = noUnit[r].components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted).filter { !$0.isEmpty }.compactMap(Double.init)
            if p.count == 2, p[0] < p[1] { low = p[0]; high = p[1] }
        } else if let r = noUnit.range(of: #"(?:<|≤|<=|under )\s?(?:or|OR)?\s?=?\s?\d+(?:\.\d+)?"#, options: .regularExpression) { high = Double(noUnit[r].filter { $0.isNumber || $0 == "." })
        } else if let r = noUnit.range(of: #"(?:>|≥|>=|over )\s?(?:or|OR)?\s?=?\s?\d+(?:\.\d+)?"#, options: .regularExpression) { low = Double(noUnit[r].filter { $0.isNumber || $0 == "." }) }
        return LabValue(marker: marker.id, printedName: name, value: value, unit: unit.isEmpty ? "" : unit, sign: sign, low: low, high: high)
    }

    static func day(_ lines: [String]) -> Day? {
        func find(_ s: String) -> Day? {
            if let r = s.range(of: #"\b20\d\d-\d\d-\d\d\b"#, options: .regularExpression) { return Day(iso: String(s[r])) }
            if let r = s.range(of: #"\b\d{1,2}/\d{1,2}/(?:20)?\d\d\b"#, options: .regularExpression) {
                let p = s[r].split(separator: "/").compactMap { Int($0) }
                let y = p[2] < 100 ? 2000 + p[2] : p[2]
                if (1...12).contains(p[0]), (1...31).contains(p[1]) { return Day(year: y, month: p[0], day: p[1]) }
                if (1...12).contains(p[1]), (1...31).contains(p[0]) { return Day(year: y, month: p[1], day: p[0]) }
            }
            let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
            if let r = s.range(of: #"\b[A-Za-z]{3,9}\.? \d{1,2},? 20\d\d\b"#, options: .regularExpression) {
                let p = s[r].replacingOccurrences(of: ",", with: "").replacingOccurrences(of: ".", with: "").split(separator: " ")
                if let m = months.firstIndex(of: String(p[0].lowercased().prefix(3))), let d = Int(p[1]), let y = Int(p[2]) { return Day(year: y, month: m + 1, day: d) }
            }
            return nil
        }
        for l in lines where l.range(of: "collect|drawn|specimen", options: [.regularExpression, .caseInsensitive]) != nil { if let d = find(l) { return d } }
        for l in lines where l.range(of: "birth|dob", options: [.regularExpression, .caseInsensitive]) == nil { if let d = find(l) { return d } }
        return nil
    }
    static func lab(_ lines: [String]) -> String? {
        lines.prefix(8).first { $0.range(of: #"\b(lab|labs|laboratory|laboratories|diagnostics|labcorp|clinic|hospital|health)\b"#, options: [.regularExpression, .caseInsensitive]) != nil && $0.count < 50 }
    }
}

public struct LabPoint: Sendable, Equatable, Identifiable { public var day: Day, value: Double, original: LabValue; public var id: UUID { original.id } }
public extension Records {
    /// All results for one marker in its main unit, oldest first. Values in units we can't convert are left out of the line.
    func labHistory(_ marker: String) -> [LabPoint] {
        labs.flatMap { r in r.values.filter { $0.marker == marker }.compactMap { v in
            let n = Marker.byID[marker].map { $0.normal(v.value, v.unit.isEmpty ? $0.unit : v.unit) } ?? v.value
            return n.map { LabPoint(day: r.day, value: $0, original: v) }
        } }.sorted { $0.day < $1.day }
    }
    var latestLabs: [String: (day: Day, value: LabValue)] {
        var o: [String: (Day, LabValue)] = [:]
        for r in labs.sorted(by: { $0.day < $1.day }) { for v in r.values { o[v.marker] = (r.day, v) } }
        return o
    }
}
