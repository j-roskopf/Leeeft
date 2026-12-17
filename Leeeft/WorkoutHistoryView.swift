import SwiftUI

struct WorkoutHistoryView: View {
    @EnvironmentObject private var store: WorkoutStore

    @State private var displayMode: DisplayMode = .list
    @State private var selectedDate: Date = Calendar.current.startOfDay(for: .now)
    @State private var displayedMonth: Date = Calendar.current.startOfDay(for: .now)
    @State private var didInitializeCalendarDate = false

    private let calendar = Calendar.current

    private var workoutDays: [WorkoutDaySummary] {
        store.workoutDays(calendar: calendar)
    }

    private var workoutDates: Set<Date> {
        Set(workoutDays.map(\.date))
    }

    private var selectedDaySummary: WorkoutDaySummary? {
        workoutDays.first { calendar.isDate($0.date, inSameDayAs: selectedDate) }
    }

    var body: some View {
        Group {
            if workoutDays.isEmpty {
                ContentUnavailableView(
                    "No Workouts Logged",
                    systemImage: "calendar",
                    description: Text("Log sets in any workout to see your history by date.")
                )
            } else {
                List {
                    Section {
                        Picker("View", selection: $displayMode) {
                            ForEach(DisplayMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }

                    switch displayMode {
                    case .list:
                        listSections
                    case .calendar:
                        calendarSections
                    }
                }
            }
        }
        .navigationTitle("Workouts by Date")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard didInitializeCalendarDate == false else { return }
            didInitializeCalendarDate = true
            let initialDate = workoutDays.first?.date ?? calendar.startOfDay(for: .now)
            selectedDate = initialDate
            displayedMonth = initialDate
        }
    }

    @ViewBuilder
    private var listSections: some View {
        ForEach(workoutDays) { day in
            Section {
                ForEach(day.workouts) { workout in
                    workoutRow(workout, isToday: calendar.isDateInToday(day.date))
                }
            } header: {
                DaySectionHeader(day: day, calendar: calendar)
            }
        }
    }

    @ViewBuilder
    private var calendarSections: some View {
        Section {
            WorkoutCalendarView(
                selectedDate: $selectedDate,
                displayedMonth: $displayedMonth,
                workoutDates: workoutDates,
                calendar: calendar
            )
            .padding(.vertical, 4)
        }

        if let selectedDaySummary {
            Section {
                ForEach(selectedDaySummary.workouts) { workout in
                    workoutRow(workout, isToday: calendar.isDateInToday(selectedDaySummary.date))
                }
            } header: {
                DaySectionHeader(day: selectedDaySummary, calendar: calendar)
            }
        } else {
            Section {
                VStack(spacing: 12) {
                    ContentUnavailableView(
                        "No Workouts Logged",
                        systemImage: "calendar.badge.minus",
                        description: Text("No sets were logged on \(selectedDate.formatted(date: .abbreviated, time: .omitted)).")
                    )

                    if let latestDate = workoutDays.first?.date {
                        Button("Jump to Latest Workout") {
                            selectedDate = latestDate
                            displayedMonth = latestDate
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }

    @ViewBuilder
    private func workoutRow(_ workout: WorkoutDayExerciseSummary, isToday: Bool) -> some View {
        if workout.exercise != nil {
            NavigationLink(value: workout.exerciseID) {
                WorkoutDayRow(workout: workout, isToday: isToday)
            }
        } else {
            WorkoutDayRow(workout: workout, isToday: isToday)
        }
    }
}

private enum DisplayMode: String, CaseIterable, Identifiable {
    case list = "By Date"
    case calendar = "Calendar"

    var id: String { rawValue }
}

private struct DaySectionHeader: View {
    var day: WorkoutDaySummary
    var calendar: Calendar

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(formattedDate)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Text(summaryText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(day.totalWeight.liftFormatted) lb")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)
        }
        .textCase(nil)
        .padding(.bottom, 2)
    }

    private var formattedDate: String {
        if calendar.isDateInToday(day.date) {
            return "Today · \(day.date.formatted(date: .abbreviated, time: .omitted))"
        }
        if calendar.isDateInYesterday(day.date) {
            return "Yesterday · \(day.date.formatted(date: .abbreviated, time: .omitted))"
        }
        return day.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
    }

    private var summaryText: String {
        let workoutLabel = day.workouts.count == 1 ? "workout" : "workouts"
        let setLabel = day.totalSets == 1 ? "set" : "sets"
        return "\(day.workouts.count) \(workoutLabel) · \(day.totalSets) \(setLabel)"
    }
}

private struct WorkoutDayRow: View {
    var workout: WorkoutDayExerciseSummary
    var isToday: Bool

    var body: some View {
        HStack(spacing: 12) {
            equipmentBubble

            VStack(alignment: .leading, spacing: 4) {
                Text(workout.name)
                    .font(.headline)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(isToday ? .green : .secondary)

                Text(setsSummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }

            Spacer()

            Text("\(workout.totalWeight.liftFormatted) lb")
                .font(.headline)
        }
        .padding(.vertical, 4)
    }

    private var subtitle: String {
        let setLabel = workout.logs.count == 1 ? "set" : "sets"
        if let equipment = workout.exercise?.equipment {
            return "\(equipment.rawValue) · \(workout.logs.count) \(setLabel)"
        }
        return "\(workout.logs.count) \(setLabel)"
    }

    private var setsSummary: String {
        workout.logs
            .map(\.compactSetSummary)
            .joined(separator: ", ")
    }

    private var equipmentBubble: some View {
        let initial = workout.exercise?.equipment.rawValue.prefix(1) ?? "?"
        let tint: Color = isToday ? .green : .blue

        return Text(initial)
            .font(.headline)
            .foregroundStyle(tint)
            .frame(width: 40, height: 40)
            .background(tint.opacity(0.12), in: Circle())
    }
}

private struct WorkoutCalendarView: View {
    @Binding var selectedDate: Date
    @Binding var displayedMonth: Date
    var workoutDates: Set<Date>
    var calendar: Calendar

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(spacing: 12) {
            header

            weekdayHeader

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(monthCells) { cell in
                    switch cell {
                    case .empty:
                        Color.clear
                            .frame(height: 40)
                    case .day(let date):
                        dayButton(for: date)
                    }
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text(monthTitle)
                .font(.headline)

            Spacer()

            if isShowingToday == false {
                Button("Today") {
                    let today = calendar.startOfDay(for: .now)
                    selectedDate = today
                    displayedMonth = today
                }
                .font(.subheadline.weight(.medium))
                .buttonStyle(.borderless)
            }

            Button {
                shiftMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Previous month")

            Button {
                shiftMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Next month")
        }
    }

    private var weekdayHeader: some View {
        HStack(spacing: 4) {
            ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func dayButton(for date: Date) -> some View {
        let isSelected = calendar.isDate(date, inSameDayAs: selectedDate)
        let isToday = calendar.isDateInToday(date)
        let hasWorkout = workoutDates.contains(date)
        let dayNumber = calendar.component(.day, from: date)

        return Button {
            selectedDate = date
        } label: {
            VStack(spacing: 3) {
                Text("\(dayNumber)")
                    .font(.subheadline.weight(isSelected || isToday ? .bold : .regular))
                    .foregroundStyle(foregroundColor(isSelected: isSelected, isToday: isToday, hasWorkout: hasWorkout))
                    .frame(width: 32, height: 32)
                    .background(backgroundColor(isSelected: isSelected, hasWorkout: hasWorkout), in: Circle())

                Circle()
                    .fill(hasWorkout ? Color.green : Color.clear)
                    .frame(width: 5, height: 5)
            }
            .frame(maxWidth: .infinity, minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: date, hasWorkout: hasWorkout))
    }

    private func foregroundColor(isSelected: Bool, isToday: Bool, hasWorkout: Bool) -> Color {
        if isSelected {
            return .white
        }
        if isToday {
            return hasWorkout ? .green : .blue
        }
        return .primary
    }

    private func backgroundColor(isSelected: Bool, hasWorkout: Bool) -> Color {
        if isSelected {
            return hasWorkout ? .green : .blue
        }
        if hasWorkout {
            return Color.green.opacity(0.14)
        }
        return .clear
    }

    private func accessibilityLabel(for date: Date, hasWorkout: Bool) -> String {
        let formatted = date.formatted(date: .complete, time: .omitted)
        return hasWorkout ? "\(formatted), workouts logged" : formatted
    }

    private var monthTitle: String {
        firstOfDisplayedMonth.formatted(.dateTime.month(.wide).year())
    }

    private var isShowingToday: Bool {
        calendar.isDateInToday(selectedDate)
            && calendar.isDate(displayedMonth, equalTo: .now, toGranularity: .month)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortWeekdaySymbols
        let startIndex = max(0, min(calendar.firstWeekday - 1, symbols.count - 1))
        return Array(symbols[startIndex...] + symbols[..<startIndex])
    }

    private var firstOfDisplayedMonth: Date {
        let components = calendar.dateComponents([.year, .month], from: displayedMonth)
        return calendar.date(from: components) ?? calendar.startOfDay(for: displayedMonth)
    }

    private var monthCells: [CalendarCell] {
        let firstDay = firstOfDisplayedMonth
        let weekday = calendar.component(.weekday, from: firstDay)
        let leadingEmptyCount = (weekday - calendar.firstWeekday + 7) % 7
        let daysInMonth = calendar.range(of: .day, in: .month, for: firstDay)?.count ?? 30

        var cells: [CalendarCell] = (0..<leadingEmptyCount).map { .empty($0) }
        for offset in 0..<daysInMonth {
            if let date = calendar.date(byAdding: .day, value: offset, to: firstDay) {
                cells.append(.day(calendar.startOfDay(for: date)))
            }
        }
        return cells
    }

    private func shiftMonth(by value: Int) {
        if let updated = calendar.date(byAdding: .month, value: value, to: firstOfDisplayedMonth) {
            displayedMonth = updated
        }
    }
}

private enum CalendarCell: Identifiable {
    case empty(Int)
    case day(Date)

    var id: String {
        switch self {
        case .empty(let index):
            return "empty-\(index)"
        case .day(let date):
            return "day-\(date.timeIntervalSince1970)"
        }
    }
}
