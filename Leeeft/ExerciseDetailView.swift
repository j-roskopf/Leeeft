import SwiftUI

struct ExerciseDetailView: View {
    @EnvironmentObject private var store: WorkoutStore
    @Environment(\.dismiss) private var dismiss

    let exerciseID: UUID

    @State private var date = Date()
    @State private var weight: Double = 0
    @State private var bodyWeight: Double = 0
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

    private var usesBodyweight: Bool {
        exercise?.usesBodyweight ?? false
    }

    private var effectiveLiftWeight: Double {
        usesBodyweight ? bodyWeight + weight : weight
    }

    private var canAddSet: Bool {
        guard reps > 0 else { return false }
        if usesBodyweight {
            return bodyWeight > 0 && effectiveLiftWeight > 0
        }
        return weight > 0
    }

    private var pendingLog: ExerciseLog? {
        guard canAddSet else { return nil }
        return ExerciseLog(
            exerciseID: exerciseID,
            date: date,
            weight: weight,
            reps: reps,
            bodyWeight: usesBodyweight ? bodyWeight : nil
        )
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
                    usesBodyweight: exercise.usesBodyweight,
                    onCancel: {
                        showingEditExercise = false
                    },
                    onSubmit: { name, equipment, usesBodyweight in
                        let didChangeMode = exercise.usesBodyweight != usesBodyweight
                        store.updateExercise(
                            id: exercise.id,
                            name: name,
                            equipment: equipment,
                            usesBodyweight: usesBodyweight
                        )
                        showingEditExercise = false
                        if didChangeMode {
                            seedEntryFromPreviousLog()
                        }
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
                bodyWeight: log.bodyWeight ?? store.bodyWeight ?? 0,
                usesBodyweight: log.bodyWeight != nil,
                canToggleBodyweight: usesBodyweight || log.bodyWeight != nil,
                onCancel: {
                    logBeingEdited = nil
                },
                onSubmit: { date, weight, reps, bodyWeight in
                    store.updateLog(
                        id: log.id,
                        date: date,
                        weight: weight,
                        reps: reps,
                        bodyWeight: bodyWeight
                    )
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
            Text("This removes \(log.detailedSetSummary) from your history.")
        }
    }

    private func header(for exercise: Exercise) -> some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(exercise.name)
                    .font(.largeTitle.bold())
                    .minimumScaleFactor(0.75)

                HStack(spacing: 8) {
                    Text(exercise.equipment.rawValue)
                        .font(.headline)
                        .foregroundStyle(.blue)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(Color.blue.opacity(0.12), in: Capsule())

                    if exercise.usesBodyweight && exercise.equipment.defaultsToBodyweight == false {
                        Text("Body Weight")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.orange.opacity(0.14), in: Capsule())
                    }
                }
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
        return "\(previousLog.date.formatted(date: .abbreviated, time: .omitted)) - \(previousLog.detailedSetSummary)"
    }

    private var currentSummary: String {
        if usesBodyweight {
            if bodyWeight <= 0 {
                return "Enter body weight"
            }
            if effectiveLiftWeight <= 0 {
                return "Assist exceeds body weight"
            }
        }
        guard let pendingLog else { return "Choose weight" }
        let total = selectedDateTotal + pendingLog.totalWeight
        return "\(total.liftFormatted) total lb for \(date.formatted(date: .abbreviated, time: .omitted))"
    }

    private var logEntry: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add Set")
                .font(.title2.bold())

            DatePicker("Date", selection: $date, displayedComponents: .date)

            if usesBodyweight {
                BodyWeightControl(bodyWeight: $bodyWeight)

                WeightControl(weight: $weight, allowsNegative: true)

                LiftWeightSummaryRow(bodyWeight: bodyWeight, offsetWeight: weight)
            } else {
                WeightControl(weight: $weight)
            }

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
                store.addLog(
                    for: exerciseID,
                    date: date,
                    weight: weight,
                    reps: reps,
                    bodyWeight: usesBodyweight ? bodyWeight : nil
                )
                seedEntryFromPreviousLog()
            } label: {
                Label("Add Set", systemImage: "plus.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(canAddSet == false)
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

        let isBodyweightExercise = exercise?.usesBodyweight ?? false
        if isBodyweightExercise {
            bodyWeight = store.bodyWeight ?? previousLog?.bodyWeight ?? 0
        }

        if let previousLog {
            if isBodyweightExercise {
                if previousLog.bodyWeight != nil {
                    weight = previousLog.weight
                } else {
                    weight = exercise.map(defaultWeight(for:)) ?? 0
                }
            } else {
                weight = previousLog.bodyWeight == nil
                    ? previousLog.weight
                    : (exercise.map(defaultWeight(for:)) ?? 0)
            }
            reps = previousLog.reps
        } else {
            weight = exercise.map(defaultWeight(for:)) ?? 0
            reps = 10
        }
    }

    private func defaultWeight(for exercise: Exercise) -> Double {
        switch exercise.equipment {
        case .cable, .machine:
            return exercise.usesBodyweight ? -40 : 80
        case .freeWeight:
            return exercise.usesBodyweight ? 0 : 25
        case .bodyweight:
            return 0
        case .assisted:
            return -40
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

struct BodyWeightControl: View {
    @Binding var bodyWeight: Double

    @State private var textValue: String
    @FocusState private var isFocused: Bool

    init(bodyWeight: Binding<Double>) {
        _bodyWeight = bodyWeight
        let initial = bodyWeight.wrappedValue
        _textValue = State(initialValue: initial > 0 ? initial.liftFormatted : "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Body Weight")

                Spacer()

                HStack(spacing: 4) {
                    TextField("0", text: $textValue)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .font(.headline)
                        .frame(width: 84)
                        .textFieldStyle(.roundedBorder)
                        .focused($isFocused)
                        .onChange(of: textValue) { _, newValue in
                            handleTextChange(newValue)
                        }
                        .onChange(of: isFocused) { _, focused in
                            if focused == false {
                                syncTextFromWeight()
                            }
                        }
                        .toolbar {
                            ToolbarItemGroup(placement: .keyboard) {
                                if isFocused {
                                    Spacer()
                                    Button("Done") {
                                        isFocused = false
                                    }
                                }
                            }
                        }

                    Text("lb")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Stepper(
                value: Binding(
                    get: { bodyWeight },
                    set: { newValue in
                        isFocused = false
                        bodyWeight = newValue
                        syncTextFromWeight()
                    }
                ),
                in: 0...600,
                step: 1
            ) {
                EmptyView()
            }

            HStack(spacing: 10) {
                Button {
                    adjustBodyWeight(by: -5)
                } label: {
                    Label("-5", systemImage: "minus.circle")
                        .frame(maxWidth: .infinity)
                }

                Button {
                    adjustBodyWeight(by: 5)
                } label: {
                    Label("+5", systemImage: "plus.circle")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
        }
        .onChange(of: bodyWeight) { _, newValue in
            guard isFocused == false else { return }
            let formatted = newValue > 0 ? newValue.liftFormatted : ""
            if textValue != formatted {
                textValue = formatted
            }
        }
    }

    private func handleTextChange(_ newValue: String) {
        let normalized = newValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        if normalized.isEmpty {
            if bodyWeight != 0 {
                bodyWeight = 0
            }
            return
        }

        if let parsed = Double(normalized) {
            let clamped = min(max(parsed, 0), 600)
            if bodyWeight != clamped {
                bodyWeight = clamped
            }
        }
    }

    private func syncTextFromWeight() {
        textValue = bodyWeight > 0 ? bodyWeight.liftFormatted : ""
    }

    private func adjustBodyWeight(by amount: Double) {
        isFocused = false
        bodyWeight = min(max(bodyWeight + amount, 0), 600)
        syncTextFromWeight()
    }
}

private struct WeightControl: View {
    @Binding var weight: Double
    var allowsNegative: Bool = false

    private var minWeight: Double {
        allowsNegative ? -500 : 0
    }

    private var maxWeight: Double {
        500
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(allowsNegative ? "Assist / Added Weight" : "Weight")
                Spacer()
                HStack(spacing: 6) {
                    if allowsNegative {
                        Text(modeBadgeTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(modeTint)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(modeTint.opacity(0.14), in: Capsule())
                    }

                    Text(formattedWeight)
                        .font(.headline)
                }
            }

            Stepper(value: $weight, in: minWeight...maxWeight, step: 2.5) {
                EmptyView()
            }

            HStack(spacing: 10) {
                Button {
                    adjustWeight(by: -10)
                } label: {
                    Label("-10", systemImage: "minus.circle")
                        .frame(maxWidth: .infinity)
                }

                if allowsNegative {
                    Button {
                        weight = 0
                    } label: {
                        Text("0")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(weight == 0)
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

    private var formattedWeight: String {
        if allowsNegative {
            return "\(weight.signedLiftFormatted) lb"
        }
        return "\(weight.liftFormatted) lb"
    }

    private var modeBadgeTitle: String {
        if weight < 0 {
            return "Assist"
        } else if weight > 0 {
            return "Added"
        }
        return "Bodyweight"
    }

    private var modeTint: Color {
        if weight < 0 {
            return .orange
        } else if weight > 0 {
            return .green
        }
        return .blue
    }

    private func adjustWeight(by amount: Double) {
        weight = min(max(weight + amount, minWeight), maxWeight)
    }
}

private struct LiftWeightSummaryRow: View {
    var bodyWeight: Double
    var offsetWeight: Double

    private var effectiveWeight: Double {
        bodyWeight + offsetWeight
    }

    private var isValid: Bool {
        bodyWeight > 0 && effectiveWeight > 0
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Lift Weight")
                    .font(.subheadline.weight(.semibold))

                Text(formulaDescription)
                    .font(.caption)
                    .foregroundStyle(isValid ? Color.secondary : Color.orange)
            }

            Spacer()

            Text(isValid ? "\(effectiveWeight.liftFormatted) lb" : "—")
                .font(.title3.bold())
                .foregroundStyle(isValid ? Color.blue : Color.secondary)
        }
        .padding(12)
        .background(Color(.tertiarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
    }

    private var formulaDescription: String {
        if bodyWeight <= 0 {
            return "Enter your body weight above"
        }
        if effectiveWeight <= 0 {
            return "Assist exceeds body weight"
        }
        if offsetWeight < 0 {
            return "\(bodyWeight.liftFormatted) lb body weight - \(abs(offsetWeight).liftFormatted) lb assist"
        } else if offsetWeight > 0 {
            return "\(bodyWeight.liftFormatted) lb body weight + \(offsetWeight.liftFormatted) lb added"
        } else {
            return "\(bodyWeight.liftFormatted) lb body weight"
        }
    }
}

private struct LogHistoryRow: View {
    var log: ExerciseLog
    var onEdit: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(log.effectiveWeight.liftFormatted) lb x \(log.reps) reps")
                    .font(.subheadline.weight(.semibold))

                if let breakdown = log.bodyweightBreakdown {
                    Text("\(log.totalWeight.liftFormatted) lb total · \(breakdown)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(log.totalWeight.liftFormatted) lb total")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
    let canToggleBodyweight: Bool
    var onCancel: () -> Void
    var onSubmit: (Date, Double, Int, Double?) -> Void

    @State private var date: Date
    @State private var weight: Double
    @State private var reps: Int
    @State private var bodyWeight: Double
    @State private var usesBodyweight: Bool

    init(
        title: String,
        submitTitle: String,
        date: Date,
        weight: Double,
        reps: Int,
        bodyWeight: Double,
        usesBodyweight: Bool,
        canToggleBodyweight: Bool,
        onCancel: @escaping () -> Void,
        onSubmit: @escaping (Date, Double, Int, Double?) -> Void
    ) {
        self.title = title
        self.submitTitle = submitTitle
        self.canToggleBodyweight = canToggleBodyweight
        self.onCancel = onCancel
        self.onSubmit = onSubmit
        _date = State(initialValue: date)
        _weight = State(initialValue: weight)
        _reps = State(initialValue: reps)
        _bodyWeight = State(initialValue: bodyWeight)
        _usesBodyweight = State(initialValue: usesBodyweight)
    }

    private var canSubmit: Bool {
        guard reps > 0 else { return false }
        if usesBodyweight {
            return bodyWeight > 0 && (bodyWeight + weight) > 0
        }
        return weight > 0
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Set") {
                    DatePicker("Date", selection: $date, displayedComponents: .date)

                    if canToggleBodyweight {
                        Toggle("Include Body Weight", isOn: $usesBodyweight)
                    }

                    if usesBodyweight {
                        BodyWeightControl(bodyWeight: $bodyWeight)
                        WeightControl(weight: $weight, allowsNegative: true)
                        LiftWeightSummaryRow(bodyWeight: bodyWeight, offsetWeight: weight)
                    } else {
                        WeightControl(weight: $weight)
                    }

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
            .onChange(of: usesBodyweight) { _, isEnabled in
                if isEnabled == false, weight < 0 {
                    weight = 0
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
                        onSubmit(date, weight, reps, usesBodyweight ? bodyWeight : nil)
                    }
                    .disabled(canSubmit == false)
                }
            }
        }
        .presentationDetents(usesBodyweight ? [.large] : [.medium, .large])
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
