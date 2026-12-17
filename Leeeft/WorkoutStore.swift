import Foundation

@MainActor
final class WorkoutStore: ObservableObject {
    @Published var exercises: [Exercise] = [] {
        didSet { save() }
    }

    @Published var logs: [ExerciseLog] = [] {
        didSet { save() }
    }

    @Published var bodyWeight: Double? {
        didSet { save() }
    }

    private let fileURL: URL
    private var isLoading = false

    init(fileURL: URL? = nil) {
        self.fileURL = fileURL ?? Self.defaultFileURL
        load()
    }

    func logs(for exercise: Exercise) -> [ExerciseLog] {
        logs(for: exercise.id)
    }

    func logs(for exerciseID: UUID) -> [ExerciseLog] {
        logs
            .filter { $0.exerciseID == exerciseID }
            .sorted { $0.date < $1.date }
    }

    func logs(for exercise: Exercise, on date: Date, calendar: Calendar = .current) -> [ExerciseLog] {
        logs(for: exercise.id, on: date, calendar: calendar)
    }

    func logs(for exerciseID: UUID, on date: Date, calendar: Calendar = .current) -> [ExerciseLog] {
        logs(for: exerciseID)
            .filter { calendar.isDate($0.date, inSameDayAs: date) }
    }

    func latestLog(for exercise: Exercise) -> ExerciseLog? {
        latestLog(for: exercise.id)
    }

    func latestLog(for exerciseID: UUID) -> ExerciseLog? {
        logs(for: exerciseID).last
    }

    func hasLogToday(for exercise: Exercise, calendar: Calendar = .current) -> Bool {
        hasLogToday(for: exercise.id, calendar: calendar)
    }

    func hasLogToday(for exerciseID: UUID, calendar: Calendar = .current) -> Bool {
        logs(for: exerciseID).contains { calendar.isDateInToday($0.date) }
    }

    func dailyTotal(for exercise: Exercise, on date: Date, calendar: Calendar = .current) -> Double {
        dailyTotal(for: exercise.id, on: date, calendar: calendar)
    }

    func dailyTotal(for exerciseID: UUID, on date: Date, calendar: Calendar = .current) -> Double {
        logs(for: exerciseID, on: date, calendar: calendar)
            .reduce(0) { $0 + $1.totalWeight }
    }

    func exercise(with id: UUID) -> Exercise? {
        exercises.first { $0.id == id }
    }

    var totalLifted: Double {
        logs.reduce(0) { $0 + $1.totalWeight }
    }

    func dailyLiftTotals(calendar: Calendar = .current) -> [LiftDayTotal] {
        let groups = Dictionary(grouping: logs) { log in
            calendar.startOfDay(for: log.date)
        }

        return groups
            .map { date, logs in
                LiftDayTotal(date: date, totalWeight: logs.reduce(0) { $0 + $1.totalWeight })
            }
            .sorted { $0.date < $1.date }
    }

    func workoutDays(calendar: Calendar = .current) -> [WorkoutDaySummary] {
        let exercisesByID = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        let logsByDay = Dictionary(grouping: logs) { log in
            calendar.startOfDay(for: log.date)
        }

        return logsByDay
            .map { day, dayLogs in
                makeWorkoutDaySummary(for: day, logs: dayLogs, exercisesByID: exercisesByID)
            }
            .sorted { $0.date > $1.date }
    }

    func workoutDay(on date: Date, calendar: Calendar = .current) -> WorkoutDaySummary? {
        let dayLogs = logs.filter { calendar.isDate($0.date, inSameDayAs: date) }
        guard dayLogs.isEmpty == false else { return nil }

        let exercisesByID = Dictionary(uniqueKeysWithValues: exercises.map { ($0.id, $0) })
        let startOfDay = calendar.startOfDay(for: date)
        return makeWorkoutDaySummary(for: startOfDay, logs: dayLogs, exercisesByID: exercisesByID)
    }

    private func makeWorkoutDaySummary(
        for day: Date,
        logs dayLogs: [ExerciseLog],
        exercisesByID: [UUID: Exercise]
    ) -> WorkoutDaySummary {
        let logsByExercise = Dictionary(grouping: dayLogs, by: \.exerciseID)
        let workouts = logsByExercise
            .map { exerciseID, exerciseLogs in
                WorkoutDayExerciseSummary(
                    exerciseID: exerciseID,
                    exercise: exercisesByID[exerciseID],
                    logs: exerciseLogs.sorted { $0.date < $1.date }
                )
            }
            .sorted { lhs, rhs in
                let lhsDate = lhs.logs.first?.date ?? day
                let rhsDate = rhs.logs.first?.date ?? day
                if lhsDate != rhsDate {
                    return lhsDate < rhsDate
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }

        return WorkoutDaySummary(date: day, workouts: workouts)
    }

    func addExercise(named name: String, equipment: EquipmentType, usesBodyweight: Bool? = nil) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedName.isEmpty == false else { return }

        exercises.append(
            Exercise(
                name: trimmedName,
                equipment: equipment,
                usesBodyweight: usesBodyweight
            )
        )
        exercises.sort { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    func updateExercise(id: UUID, name: String, equipment: EquipmentType, usesBodyweight: Bool? = nil) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedName.isEmpty == false else { return }
        guard let index = exercises.firstIndex(where: { $0.id == id }) else { return }

        var updatedExercises = exercises
        updatedExercises[index].name = trimmedName
        updatedExercises[index].equipment = equipment
        if let usesBodyweight {
            updatedExercises[index].usesBodyweight = usesBodyweight
        }
        exercises = updatedExercises.sorted { lhs, rhs in
            lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    func updateBodyWeight(_ weight: Double?) {
        if let weight, weight > 0 {
            bodyWeight = weight
        } else {
            bodyWeight = nil
        }
    }

    func deleteExercise(id: UUID) {
        exercises.removeAll { $0.id == id }
        logs.removeAll { $0.exerciseID == id }
    }

    func addLog(for exercise: Exercise, date: Date, weight: Double, reps: Int, bodyWeight: Double? = nil) {
        addLog(for: exercise.id, date: date, weight: weight, reps: reps, bodyWeight: bodyWeight)
    }

    func addLog(for exerciseID: UUID, date: Date, weight: Double, reps: Int, bodyWeight: Double? = nil) {
        guard exercises.contains(where: { $0.id == exerciseID }), reps > 0 else { return }

        let log = ExerciseLog(
            exerciseID: exerciseID,
            date: date,
            weight: weight,
            reps: reps,
            bodyWeight: bodyWeight
        )
        if let bodyWeight {
            guard bodyWeight > 0, log.effectiveWeight > 0 else { return }
        } else {
            guard weight > 0 else { return }
        }

        let latestBodyWeightDate = logs
            .filter { $0.bodyWeight != nil }
            .map(\.date)
            .max()

        logs.append(log)
        logs.sort { $0.date < $1.date }

        if let bodyWeight {
            syncBodyWeightIfLatest(bodyWeight, loggedOn: date, previousLatestDate: latestBodyWeightDate)
        }
    }

    func updateLog(id: UUID, date: Date, weight: Double, reps: Int, bodyWeight: Double? = nil) {
        guard reps > 0 else { return }
        if let bodyWeight {
            guard bodyWeight > 0, (bodyWeight + weight) > 0 else { return }
        } else {
            guard weight > 0 else { return }
        }
        guard let index = logs.firstIndex(where: { $0.id == id }) else { return }

        var updatedLogs = logs
        updatedLogs[index].date = date
        updatedLogs[index].weight = weight
        updatedLogs[index].reps = reps
        updatedLogs[index].bodyWeight = bodyWeight
        logs = updatedLogs.sorted { $0.date < $1.date }

        if let bodyWeight {
            let latestBodyWeightDate = logs
                .filter { $0.bodyWeight != nil }
                .map(\.date)
                .max()
            syncBodyWeightIfLatest(bodyWeight, loggedOn: date, previousLatestDate: latestBodyWeightDate)
        }
    }

    private func syncBodyWeightIfLatest(
        _ newBodyWeight: Double,
        loggedOn date: Date,
        previousLatestDate: Date?
    ) {
        let calendar = Calendar.current
        if self.bodyWeight == nil
            || previousLatestDate == nil
            || calendar.startOfDay(for: date) >= calendar.startOfDay(for: previousLatestDate!)
        {
            self.bodyWeight = newBodyWeight
        }
    }

    func deleteLog(id: UUID) {
        logs.removeAll { $0.id == id }
    }

    func deleteLogs(at offsets: IndexSet, for exercise: Exercise) {
        let exerciseLogs = logs(for: exercise)
        let logIDs = offsets.map { exerciseLogs[$0].id }
        logs.removeAll { logIDs.contains($0.id) }
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }

        guard
            let data = try? Data(contentsOf: fileURL),
            let snapshot = try? JSONDecoder.workout.decode(WorkoutSnapshot.self, from: data)
        else {
            exercises = []
            logs = []
            bodyWeight = nil
            return
        }

        exercises = snapshot.exercises
        logs = snapshot.logs
        bodyWeight = snapshot.bodyWeight
    }

    private func save() {
        guard isLoading == false else { return }
        let snapshot = WorkoutSnapshot(exercises: exercises, logs: logs, bodyWeight: bodyWeight)
        guard let data = try? JSONEncoder.workout.encode(snapshot) else { return }
        try? data.write(to: fileURL, options: [.atomic])
    }

    private static var defaultFileURL: URL {
        let directory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return directory.appendingPathComponent("leeeft-workouts.json")
    }
}

private struct WorkoutSnapshot: Codable {
    var exercises: [Exercise]
    var logs: [ExerciseLog]
    var bodyWeight: Double?
}

private extension JSONEncoder {
    static var workout: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    static var workout: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
