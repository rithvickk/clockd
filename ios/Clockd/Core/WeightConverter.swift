import Foundation

enum WeightConverter {
    static let kgPerPound: Double = 0.45359237

    /// Converts user-entered weight to kilograms rounded to 2 decimal places for DB storage.
    static func toStorageKg(_ value: Double, from unit: WeightUnit) -> Double {
        let rawKg: Double
        switch unit {
        case .kg:
            rawKg = value
        case .lb:
            rawKg = value * kgPerPound
        }
        return (rawKg * 100.0).rounded() / 100.0
    }

    /// Converts stored kilograms to user's preferred unit, rounding sensibly so 225 lb -> 102.06 kg -> 225 lb.
    static func fromStorageKg(_ weightKg: Double, to unit: WeightUnit) -> Double {
        switch unit {
        case .kg:
            return (weightKg * 100.0).rounded() / 100.0
        case .lb:
            let rawLb = weightKg / kgPerPound
            let nearestHalf = (rawLb * 2.0).rounded() / 2.0
            if abs(rawLb - nearestHalf) < 0.08 {
                return nearestHalf
            }
            return (rawLb * 10.0).rounded() / 10.0
        }
    }

    static func formatted(_ weightKg: Double, unit: WeightUnit) -> String {
        let converted = fromStorageKg(weightKg, to: unit)
        if converted.truncatingRemainder(dividingBy: 1.0) == 0 {
            return "\(Int(converted)) \(unit.rawValue)"
        }
        return String(format: "%.1f %@", converted, unit.rawValue)
    }
}
