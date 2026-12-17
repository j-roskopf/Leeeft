import Foundation

enum EquipmentType: String, CaseIterable, Codable, Identifiable {
    case cable = "Cable"
    case freeWeight = "Free Weight"
    case machine = "Machine"
    case bodyweight = "Bodyweight"
    case assisted = "Assisted"

    var id: String { rawValue }

    var defaultsToBodyweight: Bool {
        switch self {
        case .bodyweight, .assisted:
            return true
        case .cable, .freeWeight, .machine:
            return false
        }
    }
}

struct Exercise: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var equipment: EquipmentType
    var usesBodyweight: Bool

    init(
        id: UUID = UUID(),
        name: String,
        equipment: EquipmentType,
        usesBodyweight: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.equipment = equipment
        self.usesBodyweight = usesBodyweight ?? equipment.defaultsToBodyweight
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case equipment
        case usesBodyweight
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        equipment = try container.decode(EquipmentType.self, forKey: .equipment)
        usesBodyweight = try container.decodeIfPresent(Bool.self, forKey: .usesBodyweight)
            ?? equipment.defaultsToBodyweight
    }
}

struct ExerciseLog: Identifiable, Codable, Hashable {
    let id: UUID
    var exerciseID: UUID
    var date: Date
    var weight: Double
    var reps: Int
    var bodyWeight: Double?

    var effectiveWeight: Double {
        if let bodyWeight {
            return max(0, bodyWeight + weight)
        }
        return weight
    }

    var totalWeight: Double {
        effectiveWeight * Double(reps)
    }

    var compactSetSummary: String {
        if bodyWeight != nil {
            if weight == 0 {
                return "\(effectiveWeight.liftFormatted) (BW) x \(reps)"
            }
            return "\(effectiveWeight.liftFormatted) (\(weight.signedLiftFormatted)) x \(reps)"
        }
        return "\(weight.liftFormatted) x \(reps)"
    }

    var detailedSetSummary: String {
        if bodyWeight != nil {
            if weight == 0 {
                return "\(effectiveWeight.liftFormatted) lb (BW) x \(reps)"
            }
            return "\(effectiveWeight.liftFormatted) lb (\(weight.signedLiftFormatted)) x \(reps)"
        }
        return "\(weight.liftFormatted) lb x \(reps)"
    }

    var bodyweightBreakdown: String? {
        guard let bodyWeight else { return nil }
        if weight < 0 {
            return "BW \(bodyWeight.liftFormatted) - \(abs(weight).liftFormatted) lb"
        } else if weight > 0 {
            return "BW \(bodyWeight.liftFormatted) + \(weight.liftFormatted) lb"
        } else {
            return "BW \(bodyWeight.liftFormatted) lb"
        }
    }

    init(
        id: UUID = UUID(),
        exerciseID: UUID,
        date: Date,
        weight: Double,
        reps: Int,
        bodyWeight: Double? = nil
    ) {
        self.id = id
        self.exerciseID = exerciseID
        self.date = date
        self.weight = weight
        self.reps = reps
        self.bodyWeight = bodyWeight
    }
}

struct LiftDayTotal: Identifiable, Hashable {
    let date: Date
    let totalWeight: Double

    var id: Date { date }
}

struct WorkoutDayExerciseSummary: Identifiable, Hashable {
    let exerciseID: UUID
    let exercise: Exercise?
    let logs: [ExerciseLog]

    var id: UUID { exerciseID }

    var name: String {
        exercise?.name ?? "Deleted Workout"
    }

    var totalWeight: Double {
        logs.reduce(0) { $0 + $1.totalWeight }
    }
}

struct WorkoutDaySummary: Identifiable, Hashable {
    let date: Date
    let workouts: [WorkoutDayExerciseSummary]

    var id: Date { date }

    var totalWeight: Double {
        workouts.reduce(0) { $0 + $1.totalWeight }
    }

    var totalSets: Int {
        workouts.reduce(0) { $0 + $1.logs.count }
    }
}

extension Double {
    var liftFormatted: String {
        let rounded = (self * 10).rounded() / 10
        let normalized = rounded == 0 ? 0 : rounded
        if normalized.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(normalized))"
        }

        return String(format: "%.1f", normalized)
    }

    var signedLiftFormatted: String {
        let rounded = (self * 10).rounded() / 10
        if rounded > 0 {
            return "+\(rounded.liftFormatted)"
        }
        return rounded.liftFormatted
    }
}
