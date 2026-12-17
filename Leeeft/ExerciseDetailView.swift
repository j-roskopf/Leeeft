import SwiftUI

struct ExerciseDetailView: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    let exerciseID: UUID

    @State private var date = Date()
    @State private var weight: Double = 0
    @State private var reps: Int = 10
    @State private var showingEditExercise = false
    @State private var showingDeleteWorkoutConfirmation = false
    @State private var logBeingEdited: ExerciseLog?
    @State private var logPendingDeletion: ExerciseLog?
    @State private var showingDeleteLogConfirmation = false

    private var exercise: Exercise? {
        store.exercise(with: exerciseID)
    }

    private var exerciseLogs: [ExerciseLog] {
        store.logs(for: exerciseID)
    }

    private var previousLog: ExerciseLog? {
        exerciseLogs.last
    }

    private var selectedDateLogs: [ExerciseLog] {
        store.logs(for: exerciseID, on: date)
    }

    private var selectedDateTotal: Double {
        selectedDateLogs.reduce(0) { $0 + $1.totalWeight }
    }

    private var pendingLog: ExerciseLog? {
        guard weight > 0, reps > 0 else { return nil }
        return ExerciseLog(exerciseID: exerciseID, date: date, weight: weight, reps: reps)
    }

    var body: some View {
        Group {
            if let exercise {
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        header(for: exercise)

                        ProgressChartView(logs: exerciseLogs, pendingLog: pendingLog)
                            .padding()
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))

                        previousStrip

                        logEntry

                        history
                    }
                    .padding()
                }
            } else {
                ContentUnavailableView(
                    "Workout Removed",
                    systemImage: "trash",
                    description: Text("This workout is no longer in your list.")
                )
            }
        }
        .navigationTitle(exercise?.name ?? "Workout")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if exercise != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            showingEditExercise = true
                        } label: {
                            Label("Edit Workout", systemImage: "pencil")
                        }

                        Button(role: .destructive) {
                            showingDeleteWorkoutConfirmation = true
                        } label: {
                            Label("Delete Workout", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Workout actions")
                }
            }
        }
        .onAppear {
            seedEntryFromPreviousLog()
        }
        .sheet(isPresented: $showingEditExercise) {
            if let exercise {
                WorkoutFormView(
                    title: "Edit Workout",
                    submitTitle: "Save",
                    name: exercise.name,
                    equipment: exercise.equipment,
                    onCancel: {
                        showingEditExercise = false
                    },
                    onSubmit: { name, equipment in
                        store.updateExercise(id: exercise.id, name: name, equipment: equipment)
                        showingEditExercise = false
                    }
                )
            }
        }
        .sheet(item: $logBeingEdited) { log in
            LogFormView(
                title: "Edit Set",
                submitTitle: "Save",
                date: log.date,
                weight: log.weight,
                reps: log.reps,
                onCancel: {
                    logBeingEdited = nil
                },
                onSubmit: { date, weight, reps in
                    store.updateLog(id: log.id, date: date, weight: weight, reps: reps)
                    logBeingEdited = nil
                    seedEntryFromPreviousLog()
                }
            )
        }
        .alert("Delete Workout?", isPresented: $showingDeleteWorkoutConfirmation) {
            Button("Delete Workout", role: .destructive) {
                store.deleteExercise(id: exerciseID)
                dismiss()
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes \(exercise?.name ?? "this workout") and all logged sets.")
        }
        .alert("Delete Set?", isPresented: $showingDeleteLogConfirmation, presenting: logPendingDeletion) { log in
            Button("Delete Set", role: .destructive) {
                store.deleteLog(id: log.id)
                logPendingDeletion = nil
                seedEntryFromPreviousLog()
            }

            Button("Cancel", role: .cancel) {
                logPendingDeletion = nil
            }
        } message: { log in
            Text("This removes \(log.weight.liftFormatted) lb x \(log.reps) from your history.")
        }
    }

    private func header(for exercise: Exercise) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(exercise.name)
                    .font(.largeTitle.bold())
                    .minimumScaleFactor(0.75)

                Text(exercise.equipment.rawValue)
                    .font(.headline)
                    .foregroundStyle(.blue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.blue.opacity(0.12), in: Capsule())
            }

            Spacer()

            Button {
                showingEditExercise = true
            } label: {
                Image(systemName: "pencil.circle.fill")
                    .font(.title2)
            }
            .accessibilityLabel("Edit workout")
        }
    }

    private var previousStrip: some View {
        HStack(spacing: 10) {
            ComparisonTile(title: "Previous", value: previousSummary)
            ComparisonTile(title: "Current", value: currentSummary)
        }
    }

    private var previousSummary: String {
        guard let previousLog else { return "No logs yet" }
        return "\(previousLog.date.formatted(date: .abbreviated, time: .omitted)) - \(previousLog.weight.liftFormatted) lb x \(previousLog.reps)"
    }

    private var currentSummary: String {
        guard let pendingLog else { return "Choose weight" }
        let total = selectedDateTotal + pendingLog.totalWeight
        return "\(total.liftFormatted) total lb for \(date.formatted(date: .abbreviated, time: .omitted))"
    }

    private var logEntry: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Set")
                .font(.title2.bold())

            DatePicker("Date", selection: $date, displayedComponents: .date)

            WeightControl(weight: $weight)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Reps")
                    Spacer()
                    Text("\(reps)")
                        .font(.headline)
                }

                Stepper(value: $reps, in: 1...100) {
                    EmptyView()
                }
            }

            Button {
                store.addLog(for: exerciseID, date: date, weight: weight, reps: reps)
                seedEntryFromPreviousLog()
            } label: {
                Label("Add Set", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(weight <= 0 || reps <= 0)
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var history: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("History")
                .font(.title2.bold())

            if exerciseLogs.isEmpty {
                ContentUnavailableView(
                    "No logs",
                    systemImage: "chart.line.uptrend.xyaxis",
                    description: Text("Add the first entry to start tracking this workout.")
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(dailyHistory) { day in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(day.date.formatted(date: .abbreviated, time: .omitted))
                                        .font(.headline)
                                    Text("\(day.logs.count) \(day.logs.count == 1 ? "set" : "sets")")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Text("\(day.totalWeight.liftFormatted) lb")
                                    .font(.headline)
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(day.logs) { log in
                                    LogHistoryRow(
                                        log: log,
                                        onEdit: {
                                            logBeingEdited = log
                                        },
                                        onDelete: {
                                            logPendingDeletion = log
                                            showingDeleteLogConfirmation = true
                                        }
                                    )
                                }
                            }
                        }
                        .padding(.vertical, 12)

                        if day.id != dailyHistory.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func seedEntryFromPreviousLog() {
        date = .now

        if let previousLog {
            weight = previousLog.weight
            reps = previousLog.reps
        } else {
            weight = exercise.map { defaultWeight(for: $0.equipment) } ?? 0
            reps = 10
        }
    }

    private func defaultWeight(for equipment: EquipmentType) -> Double {
        switch equipment {
        case .cable, .machine:
            return 80
        case .freeWeight:
            return 25
        case .bodyweight:
            return 0
        }
    }

    private var dailyHistory: [DailyExerciseLogs] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: exerciseLogs) { log in
            calendar.startOfDay(for: log.date)
        }

        return groups
            .map { date, logs in
                DailyExerciseLogs(date: date, logs: logs.sorted { $0.date < $1.date })
            }
            .sorted { $0.date > $1.date }
    }
}

private struct DailyExerciseLogs: Identifiable {
    let date: Date
    let logs: [ExerciseLog]

    var id: Date { date }

    var totalWeight: Double {
        logs.reduce(0) { $0 + $1.totalWeight }
    }
}

private struct WeightControl: View {
    @Binding var weight: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Weight")
                Spacer()
                Text("\(weight.liftFormatted) lb")
                    .font(.headline)
            }

            Stepper(value: $weight, in: 0...500, step: 2.5) {
                EmptyView()
            }

            HStack(spacing: 10) {
                Button {
                    adjustWeight(by: -10)
                } label: {
                    Label("-10", systemImage: "minus.circle")
                        .frame(maxWidth: .infinity)
                }

                Button {
                    adjustWeight(by: 10)
                } label: {
                    Label("+10", systemImage: "plus.circle")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private func adjustWeight(by amount: Double) {
        weight = min(max(weight + amount, 0), 500)
    }
}

private struct LogHistoryRow: View {
    var log: ExerciseLog
    var onEdit: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(log.weight.liftFormatted) lb x \(log.reps) reps")
                    .font(.subheadline.weight(.semibold))

                Text("\(log.totalWeight.liftFormatted) lb total")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: onEdit) {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Edit set")

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Delete set")
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .contextMenu {
            Button(action: onEdit) {
                Label("Edit Set", systemImage: "pencil")
            }

            Button(role: .destructive, action: onDelete) {
                Label("Delete Set", systemImage: "trash")
            }
        }
    }
}

private struct LogFormView: View {
    let title: String
    let submitTitle: String
    var onCancel: () -> Void
    var onSubmit: (Date, Double, Int) -> Void

    @State private var date: Date
    @State private var weight: Double
    @State private var reps: Int

    init(
        title: String,
        submitTitle: String,
        date: Date,
        weight: Double,
        reps: Int,
        onCancel: @escaping () -> Void,
        onSubmit: @escaping (Date, Double, Int) -> Void
    ) {
        self.title = title
        self.submitTitle = submitTitle
        self.onCancel = onCancel
        self.onSubmit = onSubmit
        _date = State(initialValue: date)
        _weight = State(initialValue: weight)
        _reps = State(initialValue: reps)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Set") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                    WeightControl(weight: $weight)

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Reps")
                            Spacer()
                            Text("\(reps)")
                                .font(.headline)
                        }

                        Stepper(value: $reps, in: 1...100) {
                            EmptyView()
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(submitTitle) {
                        onSubmit(date, weight, reps)
                    }
                    .disabled(weight <= 0 || reps <= 0)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct ComparisonTile: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}
