import Foundation

enum EquipmentType: String, CaseIterable, Codable, Identifiable {
    case cable = "Cable"
    case freeWeight = "Free Weight"
    case machine = "Machine"
    case bodyweight = "Bodyweight"

    var id: String { rawValue }
}

struct Exercise: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var equipment: EquipmentType

    init(id: UUID = UUID(), name: String, equipment: EquipmentType) {
        self.id = id
        self.name = name
        self.equipment = equipment
    }
}

struct ExerciseLog: Identifiable, Codable, Hashable {
    let id: UUID
    var exerciseID: UUID
    var date: Date
    var weight: Double
    var reps: Int

    var totalWeight: Double {
        weight * Double(reps)
    }

    init(id: UUID = UUID(), exerciseID: UUID, date: Date, weight: Double, reps: Int) {
        self.id = id
        self.exerciseID = exerciseID
        self.date = date
        self.weight = weight
        self.reps = reps
    }
}

struct LiftDayTotal: Identifiable, Hashable {
    let date: Date
    let totalWeight: Double

    var id: Date { date }
}

extension Double {
    var liftFormatted: String {
        let rounded = (self * 10).rounded() / 10
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded))"
        }

        return String(format: "%.1f", rounded)
    }
}
