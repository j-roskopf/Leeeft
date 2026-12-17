import SwiftUI

struct ExerciseListView: View {
    @EnvironmentObject private var store: WorkoutStore
    @State private var navigationPath = NavigationPath()
    @State private var searchText = ""
    @State private var showingAddExercise = false
    @State private var showingBodyWeightSheet = false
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
        NavigationStack(path: $navigationPath) {
            List {
                Section {
                    SummaryDashboard(
                        exerciseCount: store.exercises.count,
                        logCount: store.logs.count,
                        totalLifted: store.totalLifted,
                        dailyTotals: store.dailyLiftTotals(),
                        onSelectWorkouts: {
                            navigationPath.append(WorkoutHistoryDestination())
                        }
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
            .navigationDestination(for: WorkoutHistoryDestination.self) { _ in
                WorkoutHistoryView()
            }
            .navigationTitle("Leeeft")
            .searchable(text: $searchText, prompt: "Find a workout")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showingBodyWeightSheet = true
                    } label: {
                        Label(
                            store.bodyWeight.map { "\($0.liftFormatted) lb" } ?? "Body Weight",
                            systemImage: "figure.stand"
                        )
                        .labelStyle(.titleAndIcon)
                    }
                    .accessibilityLabel("Set body weight")
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAddExercise = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add workout")
                }
            }
            .sheet(isPresented: $showingBodyWeightSheet) {
                BodyWeightFormView(
                    bodyWeight: store.bodyWeight ?? 0,
                    onCancel: {
                        showingBodyWeightSheet = false
                    },
                    onSave: { newBodyWeight in
                        store.updateBodyWeight(newBodyWeight)
                        showingBodyWeightSheet = false
                    }
                )
            }
            .sheet(isPresented: $showingAddExercise) {
                WorkoutFormView(
                    title: "Add Workout",
                    submitTitle: "Add",
                    onCancel: {
                        showingAddExercise = false
                    },
                    onSubmit: { name, equipment, usesBodyweight in
                        store.addExercise(named: name, equipment: equipment, usesBodyweight: usesBodyweight)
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
                    usesBodyweight: exercise.usesBodyweight,
                    onCancel: {
                        editingExercise = nil
                    },
                    onSubmit: { name, equipment, usesBodyweight in
                        store.updateExercise(
                            id: exercise.id,
                            name: name,
                            equipment: equipment,
                            usesBodyweight: usesBodyweight
                        )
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
    var onSubmit: (String, EquipmentType, Bool) -> Void

    @State private var name: String
    @State private var equipment: EquipmentType
    @State private var usesBodyweight: Bool

    init(
        title: String,
        submitTitle: String,
        name: String = "",
        equipment: EquipmentType = .cable,
        usesBodyweight: Bool? = nil,
        onCancel: @escaping () -> Void,
        onSubmit: @escaping (String, EquipmentType, Bool) -> Void
    ) {
        self.title = title
        self.submitTitle = submitTitle
        self.onCancel = onCancel
        self.onSubmit = onSubmit
        _name = State(initialValue: name)
        _equipment = State(initialValue: equipment)
        _usesBodyweight = State(initialValue: usesBodyweight ?? equipment.defaultsToBodyweight)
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

                Section {
                    Toggle("Include Body Weight", isOn: $usesBodyweight)
                } footer: {
                    Text("For assisted or bodyweight lifts. Enter negative weight for assistance, 0 for bodyweight only, or positive weight for added load.")
                }
            }
            .onChange(of: equipment) { _, newValue in
                usesBodyweight = newValue.defaultsToBodyweight
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button(submitTitle) {
                        onSubmit(trimmedName, equipment, usesBodyweight)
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

private struct BodyWeightFormView: View {
    var onCancel: () -> Void
    var onSave: (Double?) -> Void

    @State private var bodyWeight: Double

    init(
        bodyWeight: Double,
        onCancel: @escaping () -> Void,
        onSave: @escaping (Double?) -> Void
    ) {
        self.onCancel = onCancel
        self.onSave = onSave
        _bodyWeight = State(initialValue: bodyWeight)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    BodyWeightControl(bodyWeight: $bodyWeight)
                } header: {
                    Text("Your Body Weight")
                } footer: {
                    Text("Used to calculate lift weight on assisted and bodyweight exercises. You can also adjust it whenever you log a set.")
                }

                if bodyWeight > 0 {
                    Section {
                        Button("Clear Body Weight", role: .destructive) {
                            onSave(nil)
                        }
                    }
                }
            }
            .navigationTitle("Body Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(bodyWeight > 0 ? bodyWeight : nil)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct WorkoutHistoryDestination: Hashable {}

private struct SummaryDashboard: View {
    var exerciseCount: Int
    var logCount: Int
    var totalLifted: Double
    var dailyTotals: [LiftDayTotal]
    var onSelectWorkouts: () -> Void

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
                Button(action: onSelectWorkouts) {
                    MetricTile(title: "Workouts", value: "\(exerciseCount)", showsChevron: true)
                        .contentShape(RoundedRectangle(cornerRadius: 8))
                }
                .buttonStyle(.plain)
                .accessibilityHint("View workouts by date")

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
    var showsChevron = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(value)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                if showsChevron {
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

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

                Text(equipmentLabel)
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
                    Text(latestLog.compactSetSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 6)
    }

    private var equipmentLabel: String {
        if exercise.usesBodyweight && exercise.equipment.defaultsToBodyweight == false {
            return "\(exercise.equipment.rawValue) · Body Weight"
        }
        return exercise.equipment.rawValue
    }

    private var equipmentBubble: some View {
        Text(exercise.equipment.rawValue.prefix(1))
            .font(.headline)
            .foregroundStyle(isLoggedToday ? .green : .blue)
            .frame(width: 42, height: 42)
            .background((isLoggedToday ? Color.green : Color.blue).opacity(0.12), in: Circle())
    }
}
