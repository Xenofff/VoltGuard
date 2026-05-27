import SwiftUI

import Charts

@available(macOS 13.0, *)
struct BatteryPercentageChart: View {
    let samples: [BatterySample]
    let period: AnalyticsPeriod

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Battery Level")
                .font(.caption)
                .foregroundColor(.secondary)

            Chart {
                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Percentage", sample.percentage)
                    )
                    .foregroundStyle(.blue.gradient)

                    AreaMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Percentage", sample.percentage)
                    )
                    .foregroundStyle(.blue.opacity(0.1).gradient)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: xStride)) { value in
                    if let date = value.as(Date.self) {
                        AxisValueLabel(xLabel(for: date))
                    }
                }
            }
            .chartYAxis {
                AxisMarks(values: .stride(by: 20))
            }
            .chartYScale(domain: 0...100)
            .frame(height: 200)
        }
    }

    private var xStride: Calendar.Component {
        switch period {
        case .day: return .hour
        case .week: return .day
        case .month: return .weekOfYear
        }
    }

    private func xLabel(for date: Date) -> String {
        let formatter = DateFormatter()
        switch period {
        case .day:
            formatter.dateFormat = "HH:mm"
        case .week:
            formatter.dateFormat = "EEEE"
        case .month:
            formatter.dateFormat = "MM/dd"
        }
        return formatter.string(from: date)
    }
}

@available(macOS 13.0, *)
struct BatteryTemperatureChart: View {
    let samples: [BatterySample]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Temperature")
                .font(.caption)
                .foregroundColor(.secondary)

            Chart {
                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Temperature", sample.temperature)
                    )
                    .foregroundStyle(.orange.gradient)
                }
            }
            .chartYAxis {
                AxisMarks(values: .stride(by: 5))
            }
            .frame(height: 150)
        }
    }
}

@available(macOS 13.0, *)
struct BatteryCycleChart: View {
    let samples: [BatterySample]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Cycle Count")
                .font(.caption)
                .foregroundColor(.secondary)

            Chart {
                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Cycles", sample.cycleCount)
                    )
                    .foregroundStyle(.purple.gradient)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic)
            }
            .frame(height: 150)
        }
    }
}

@available(macOS 13.0, *)
struct BatteryCapacityChart: View {
    let samples: [BatterySample]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Capacity Over Time")
                .font(.caption)
                .foregroundColor(.secondary)

            Chart {
                ForEach(samples) { sample in
                    LineMark(
                        x: .value("Time", sample.timestamp),
                        y: .value("Max Capacity", sample.maxCapacity)
                    )
                    .foregroundStyle(.green.gradient)
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic)
            }
            .frame(height: 150)
        }
    }
}

@available(macOS 13.0, *)
struct ChargingSessionsChart: View {
    let sessions: [ChargingSession]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Recent Charging Sessions")
                .font(.caption)
                .foregroundColor(.secondary)

            Chart {
                ForEach(sessions.suffix(20)) { session in
                    BarMark(
                        x: .value("Date", session.startDate),
                        y: .value("Duration", session.duration ?? 0)
                    )
                    .foregroundStyle(.blue.gradient)
                }
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day))
            }
            .chartYAxis {
                AxisMarks(values: .automatic) { value in
                    AxisValueLabel {
                        if let seconds = value.as(TimeInterval.self) {
                            Text("\(Int(seconds / 3600))h")
                        }
                    }
                }
            }
            .frame(height: 200)
        }
    }
}
