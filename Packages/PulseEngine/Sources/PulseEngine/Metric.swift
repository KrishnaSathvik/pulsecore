import Foundation

/// Everything kept as one value a day. Values are always stored in the units named here.
public enum Metric: String, Codable, CaseIterable, Sendable, CodingKeyRepresentable {
    // Movement
    case steps, distance /* km */, flights, activeEnergy /* kcal */, restingEnergy, exerciseMinutes, standMinutes
    case pushes, wheelchairDistance, cyclingDistance, swimmingDistance
    // Heart and overnight signs
    case restingHeart /* bpm */, walkingHeart, sleepingHeart, variation /* SDNN, ms */, variationRMSSD /* ms */
    case breathing /* per minute */, oxygen /* percent */, wristTemp /* degrees C */, bodyTemp, basalTemp
    case fitness /* VO2 max, ml/kg/min */, heartRecovery /* bpm in the first minute */
    // Body
    case weight /* kg */, bodyFat /* percent */, leanMass /* kg */, waist /* cm */, glucose /* mg/dL */
    // Food and drinks
    case energyIn /* kcal */, protein /* g */, carbs, fat, fiber, sugar, sodium /* mg */, water /* ml */, caffeine /* mg */, alcohol /* drinks */
    // Walking quality
    case walkingSpeed /* km/h */, stepLength /* cm */, asymmetry /* percent */, doubleSupport /* percent */, steadiness /* percent */
    case sixMinuteWalk /* m */, stairsUp /* m/s */, stairsDown
    // Surroundings and mind
    case daylight /* minutes */, noise /* dB */, headphones /* dB */, mindful /* minutes */

    public var codingKey: CodingKey { RawKey(stringValue: rawValue)! }
    public init?<T: CodingKey>(codingKey: T) { self.init(rawValue: codingKey.stringValue) }
}

struct RawKey: CodingKey {
    var stringValue: String
    var intValue: Int? { nil }
    init?(stringValue: String) { self.stringValue = stringValue }
    init?(intValue: Int) { nil }
}
