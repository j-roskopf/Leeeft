import Charts
import SwiftUI

struct ProgressChartView: View {
    var logs: [ExerciseLog]
    var pendingLog: ExerciseLog?

    private var allLogs: [ExerciseLog] {
        if let pendingLog {
            return logs + [pendingLog]
        }

        return logs
    }

    private var dailyTotals: [DailyTotal] {
        let calendar = Calendar.current
        let groups = Dictionary(grouping: allLogs) { log in
            calendar.startOfDay(for: log.date)
        }

        return groups
            .map { date, logs in
                DailyTotal(
                    date: date,
                    totalWeight: logs.reduce(0) { $0 + $1.totalWeight },
                    includesPendingLog: pendingLog.map { calendar.isDate($0.date, inSameDayAs: date) } ?? false
                )
            }
            .sorted { $0.date < $1.date }
    }

    var body: some View {
        Chart {
            ForEach(dailyTotals) { dailyTotal in
                LineMark(
                    x: .value("Date", dailyTotal.date),
                    y: .value("Total Weight", dailyTotal.totalWeight)
                )
                .foregroundStyle(.blue)
                .interpolationMethod(.catmullRom)

                PointMark(
                    x: .value("Date", dailyTotal.date),
                    y: .value("Total Weight", dailyTotal.totalWeight)
                )
                .foregroundStyle(dailyTotal.includesPendingLog ? .blue.opacity(0.35) : .blue)
                .symbolSize(dailyTotal.includesPendingLog ? 180 : 100)
                .annotation(position: .top, spacing: 6) {
                    if dailyTotal.includesPendingLog {
                        Text(dailyTotal.totalWeight.liftFormatted)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.blue)
                    }
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxisLabel("total lbs", position: .leading)
        .frame(height: 220)
    }

    private var yDomain: ClosedRange<Double> {
        let totals = dailyTotals.map(\.totalWeight)
        guard let minTotal = totals.min(), let maxTotal = totals.max() else {
            return 0...100
        }

        let padding = Swift.max((maxTotal - minTotal) * 0.2, 50)
        return Swift.max(0, minTotal - padding)...(maxTotal + padding)
    }
}

private struct DailyTotal: Identifiable {
    let date: Date
    let totalWeight: Double
    let includesPendingLog: Bool

    var id: Date { date }
}

struct OverallLiftChartView: View {
    var dailyTotals: [LiftDayTotal]

    var body: some View {
        Chart {
            ForEach(dailyTotals) { dailyTotal in
                BarMark(
                    x: .value("Date", dailyTotal.date),
                    y: .value("Total Lifted", dailyTotal.totalWeight)
                )
                .foregroundStyle(.green.opacity(0.38))
                .cornerRadius(4)

                LineMark(
                    x: .value("Date", dailyTotal.date),
                    y: .value("Total Lifted", dailyTotal.totalWeight)
                )
                .foregroundStyle(.green)
                .interpolationMethod(.catmullRom)
            }
        }
        .chartYScale(domain: yDomain)
        .chartYAxisLabel("total lbs", position: .leading)
        .frame(height: 170)
    }

    private var yDomain: ClosedRange<Double> {
        let totals = dailyTotals.map(\.totalWeight)
        guard let maxTotal = totals.max() else {
            return 0...100
        }

        return 0...(maxTotal + Swift.max(maxTotal * 0.2, 50))
    }
}
