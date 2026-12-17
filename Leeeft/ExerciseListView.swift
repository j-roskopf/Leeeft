import SwiftUI

struct ExerciseListView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var searchText = ""
    @State private var showingAddExercise = false
    @State private var editingExercise: Exercise?
    @State private var exercisePendingDeletion: Exercise?
    @State private var showingDeleteConfirmation = false

    private var filteredExercises: [Exercise] {
        store.exercises
            .filter { exercise in
                searchText.isEmpty || exercise.name.localizedCaseInsensitiveContains(searchText)
            }
            .sorted { lhs, rhs in
                lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    SummaryDashboard(
                        exerciseCount: store.exercises.count,
                        logCount: store.logs.count,
                        totalLifted: store.totalLifted,
                        dailyTotals: store.dailyLiftTotals()
                    )
                }

                Section("Workouts") {
                    ForEach(filteredExercises) { exercise in
                        let latestLog = store.latestLog(for: exercise)
                        let isLoggedToday = store.hasLogToday(for: exercise)

                        NavigationLink(value: exercise.id) {
                            ExerciseRow(
                                exercise: exercise,
                                latestLog: latestLog,
                                latestDayTotal: latestLog.map { store.dailyTotal(for: exercise, on: $0.date) },
                                isLoggedToday: isLoggedToday
                            )
                        }
                        .listRowBackground(isLoggedToday ? Color.green.opacity(0.12) : nil)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                exercisePendingDeletion = exercise
                                showingDeleteConfirmation = true
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }

                            Button {
                                editingExercise = exercise
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                        .contextMenu {
                            Button {
                                editingExercise = exercise
                            } label: {
                                Label("Edit Workout", systemImage: "pencil")
                            }

                            Button(role: .destructive) {
                                exercisePendingDeletion = exercise
                                showingDeleteConfirmation = true
                            } label: {
                                Label("Delete Workout", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: UUID.self) { exerciseID in
                ExerciseDetailView(exerciseID: exerciseID)
            }
            .navigationTitle("Leeeft")
            .searchable(text: $searchText, prompt: "Find a workout")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddExercise = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add workout")
                }
            }
            .sheet(isPresented: $showingAddExercise) {
                WorkoutFormView(
                    title: "Add Workout",
                    submitTitle: "Add",
                    onCancel: {
                        showingAddExercise = false
                    },
                    onSubmit: { name, equipment in
                        store.addExercise(named: name, equipment: equipment)
                        showingAddExercise = false
                    }
                )
            }
            .sheet(item: $editingExercise) { exercise in
                WorkoutFormView(
                    title: "Edit Workout",
                    submitTitle: "Save",
                    name: exercise.name,
                    equipment: exercise.equipment,
                    onCancel: {
                        editingExercise = nil
                    },
                    onSubmit: { name, equipment in
                        store.updateExercise(id: exercise.id, name: name, equipment: equipment)
                        editingExercise = nil
                    }
                )
            }
            .alert("Delete Workout?", isPresented: $showingDeleteConfirmation, presenting: exercisePendingDeletion) { exercise in
                Button("Delete Workout", role: .destructive) {
                    store.deleteExercise(id: exercise.id)
                    exercisePendingDeletion = nil
                }

                Button("Cancel", role: .cancel) {
                    exercisePendingDeletion = nil
                }
            } message: { exercise in
                Text("This removes \(exercise.name) and all logged sets.")
            }
        }
    }
}

struct WorkoutFormView: View {
    let title: String
    let submitTitle: String
    var onCancel: () -> Void
    var onSubmit: (String, EquipmentType) -> Void

    @State private var name: String
    @State private var equipment: EquipmentType

    init(
        title: String,
        submitTitle: String,
        name: String = "",
        equipment: EquipmentType = .cable,
        onCancel: @escaping () -> Void,
        onSubmit: @escaping (String, EquipmentType) -> Void
    ) {
        self.title = title
        self.submitTitle = submitTitle
        self.onCancel = onCancel
        self.onSubmit = onSubmit
        _name = State(initialValue: name)
        _equipment = State(initialValue: equipment)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Workout") {
                    TextField("Name", text: $name)
                    Picker("Equipment", selection: $equipment) {
                        ForEach(EquipmentType.allCases) { equipment in
                            Text(equipment.rawValue).tag(equipment)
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
                        onSubmit(trimmedName, equipment)
                    }
                    .disabled(trimmedName.isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private struct SummaryDashboard: View {
    var exerciseCount: Int
    var logCount: Int
    var totalLifted: Double
    var dailyTotals: [LiftDayTotal]

    private let columns = [
        GridItem(.adaptive(minimum: 96), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("Total Lifted", systemImage: "chart.bar.fill")
                    .font(.headline)

                Spacer()

                Text("\(totalLifted.liftFormatted) lb")
                    .font(.title3.bold())
                    .foregroundStyle(.green)
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                MetricTile(title: "Workouts", value: "\(exerciseCount)")
                MetricTile(title: "Logs", value: "\(logCount)")
                MetricTile(title: "Total", value: "\(totalLifted.liftFormatted) lb")
            }

            if dailyTotals.isEmpty {
                ContentUnavailableView(
                    "No lift totals",
                    systemImage: "chart.xyaxis.line",
                    description: Text("Add sets to fill this graph.")
                )
                .frame(height: 170)
            } else {
                OverallLiftChartView(dailyTotals: dailyTotals)
            }
        }
        .padding(.vertical, 8)
    }
}

private struct MetricTile: View {
    var title: String
    var value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.65)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct ExerciseRow: View {
    var exercise: Exercise
    var latestLog: ExerciseLog?
    var latestDayTotal: Double?
    var isLoggedToday: Bool

    var body: some View {
        HStack(spacing: 12) {
            equipmentBubble

            VStack(alignment: .leading, spacing: 4) {
                Text(exercise.name)
                    .font(.headline)

                Text(exercise.equipment.rawValue)
                    .font(.subheadline)
                    .foregroundStyle(isLoggedToday ? .green : .secondary)

                if let latestLog {
                    Text("Last logged \(latestLog.date.formatted(date: .abbreviated, time: .omitted))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if let latestLog {
                VStack(alignment: .trailing, spacing: 4) {
                    if isLoggedToday {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .accessibilityLabel("Logged today")
                    }

                    Text("\((latestDayTotal ?? latestLog.totalWeight).liftFormatted) lb")
                        .font(.headline)
                    Text("\(latestLog.weight.liftFormatted) x \(latestLog.reps)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var equipmentBubble: some View {
        Text(exercise.equipment.rawValue.prefix(1))
            .font(.headline)
            .foregroundStyle(isLoggedToday ? .green : .blue)
            .frame(width: 42, height: 42)
            .background((isLoggedToday ? Color.green : Color.blue).opacity(0.12), in: Circle())
    }
}
