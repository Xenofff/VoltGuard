import SwiftUI
import Charts

struct AnalyticsSettingsView: View {
    @EnvironmentObject var settings: AppSettings
    @StateObject private var analyticsManager = BatteryAnalyticsManager.shared

    @State private var selectedPeriod: AnalyticsPeriod = .day

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Controls
                HStack {
                    Picker("Period", selection: $selectedPeriod) {
                        ForEach(AnalyticsPeriod.allCases, id: \.self) { period in
                            Text(period.rawValue).tag(period)
                        }
                    }
                    .pickerStyle(.segmented)

                    Spacer()

                    Button("Export CSV") {
                        exportData()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                // Summary cards
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    StatCard(title: "Avg Discharge", value: dischargeRateText, icon: "arrow.down", color: .orange)
                    StatCard(title: "Avg Power Draw", value: powerDrawText, icon: "bolt", color: .blue)
                    StatCard(title: "Estimated Wear", value: wearText, icon: "drop", color: .red)
                    StatCard(title: "Samples", value: "\(analyticsManager.samples.count)", icon: "point.3.connected.trianglepath.dotted", color: .purple)
                }

                // Charts
                let periodSamples = analyticsManager.samplesForPeriod(selectedPeriod)

                if #available(macOS 13.0, *) {
                    BatteryPercentageChart(samples: periodSamples, period: selectedPeriod)
                        .padding(.vertical, 8)

                    if !periodSamples.isEmpty {
                        BatteryTemperatureChart(samples: periodSamples)
                            .padding(.vertical, 8)

                        BatteryCapacityChart(samples: periodSamples)
                            .padding(.vertical, 8)
                    }

                    ChargingSessionsChart(sessions: analyticsManager.sessions)
                        .padding(.vertical, 8)
                }

                // Settings
                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Toggle(isOn: $settings.analyticsEnabled) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Enable Analytics")
                            Text("Record battery statistics and charging patterns")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }

                    HStack {
                        Text("Sample Interval")
                        Spacer()
                        Picker("", selection: $settings.analyticsSampleInterval) {
                            Text("30s").tag(30)
                            Text("1m").tag(60)
                            Text("5m").tag(300)
                            Text("15m").tag(900)
                        }
                        .labelsHidden()
                        .frame(width: 80)
                    }

                    if #available(macOS 12.0, *) {
                        Button("Clear All Data", role: .destructive) {
                            analyticsManager.clearAllData()
                        }
                        .buttonStyle(.bordered)
                    } else {
                        Button("Clear All Data") {
                            analyticsManager.clearAllData()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var dischargeRateText: String {
        String(format: "%.1f%%/h", analyticsManager.averageDischargeRate)
    }

    private var powerDrawText: String {
        String(format: "%.1f mA", analyticsManager.averagePowerDraw)
    }

    private var wearText: String {
        String(format: "%.1f%%", analyticsManager.estimatedWear)
    }

    private func exportData() {
        guard let url = analyticsManager.exportCSV() else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.caption)
                    .foregroundColor(color)
                Text(title)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Text(value)
                .font(.title2)
                .fontWeight(.bold)
                .foregroundColor(.primary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.03))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.primary.opacity(0.06), lineWidth: 0.5)
        )
    }
}
