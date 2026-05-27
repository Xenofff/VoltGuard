import Foundation

import Combine

@MainActor
final class BatteryAnalyticsManager: ObservableObject {
    static let shared = BatteryAnalyticsManager()

    @Published private(set) var samples: [BatterySample] = []
    @Published private(set) var sessions: [ChargingSession] = []
    @Published private(set) var averageDischargeRate: Double = 0
    @Published private(set) var averagePowerDraw: Double = 0
    @Published private(set) var estimatedWear: Double = 0

    private let store = AnalyticsStore.shared
    private let settings = AppSettings.shared
    private var currentSession: ChargingSession?
    private var lastSample: BatterySample?
    private var sampleTask: Task<Void, Never>?

    private init() {
        loadHistoricalData()
        startSampling()
    }

    private func loadHistoricalData() {
        samples = store.loadSamples()
        sessions = store.loadSessions()
        computeStats()
    }

    private func startSampling() {
        sampleTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self = self else { break }
                if self.settings.analyticsEnabled {
                    await self.recordSample()
                }
                let interval = max(30, self.settings.analyticsSampleInterval)
                try? await Task.sleep(nanoseconds: UInt64(interval) * 1_000_000_000)
            }
        }
    }

    func recordSample() async {
        let batteryManager = BatteryManager.shared
        let info = batteryManager.batteryInfo

        let sample = BatterySample(
            percentage: info.percentage,
            temperature: info.temperature,
            voltage: info.voltage,
            amperage: info.amperage,
            chargingState: info.chargingState,
            cycleCount: info.cycleCount,
            maxCapacity: info.maxCapacity,
            designCapacity: info.designCapacity
        )

        samples.append(sample)
        trackChargingSession(sample: sample, info: info)

        if samples.count > 10000 {
            samples = Array(samples.suffix(5000))
        }

        store.saveSamples(samples)
        computeStats()
    }

    private func trackChargingSession(sample: BatterySample, info: BatteryInfo) {
        if info.isCharging || info.chargingState == .charging {
            if currentSession == nil {
                currentSession = ChargingSession(
                    startPercentage: sample.percentage,
                    maxCapacity: sample.maxCapacity
                )
            }
        } else if !info.isCharging && currentSession != nil {
            currentSession?.endDate = Date()
            currentSession?.endPercentage = sample.percentage
            if let session = currentSession {
                sessions.append(session)
                store.saveSessions(sessions)
            }
            currentSession = nil
        }
    }

    private func computeStats() {
        guard samples.count > 1 else { return }

        let recentSamples = samples.suffix(100)
        let sortedByTime = recentSamples.sorted { $0.timestamp < $1.timestamp }

        let totalAmperage = sortedByTime.reduce(0) { $0 + abs($1.amperage) }
        averagePowerDraw = sortedByTime.isEmpty ? 0 : Double(totalAmperage) / Double(sortedByTime.count)

        if let first = sortedByTime.first, let last = sortedByTime.last {
            let timeDiff = last.timestamp.timeIntervalSince(first.timestamp)
            let percentDiff = first.percentage - last.percentage
            if timeDiff > 0 && percentDiff > 0 {
                averageDischargeRate = (percentDiff / timeDiff) * 3600
            }
        }

        if let lastSample = samples.last {
            let design = lastSample.designCapacity
            let current = lastSample.maxCapacity
            if design > 0 {
                estimatedWear = (1.0 - Double(current) / Double(design)) * 100.0
            }
        }
    }

    func samplesForPeriod(_ period: AnalyticsPeriod) -> [BatterySample] {
        let cutoff: Date
        switch period {
        case .day: cutoff = Calendar.current.date(byAdding: .hour, value: -24, to: Date()) ?? Date()
        case .week: cutoff = Calendar.current.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        case .month: cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        }
        return samples.filter { $0.timestamp >= cutoff }
    }

    func exportCSV() -> URL? {
        let csvHeader = "timestamp,percentage,temperature,voltage,amperage,chargingState,cycleCount,maxCapacity,designCapacity\n"
        let csvRows = samples.map { sample in
            "\(sample.timestamp.timeIntervalSince1970),\(sample.percentage),\(sample.temperature),\(sample.voltage),\(sample.amperage),\(sample.chargingState.rawValue),\(sample.cycleCount),\(sample.maxCapacity),\(sample.designCapacity)"
        }
        let csvString = csvHeader + csvRows.joined(separator: "\n")

        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("voltguard_export.csv")
        do {
            try csvString.write(to: tempURL, atomically: true, encoding: .utf8)
            return tempURL
        } catch {
            VoltGuardLogger.logError(error, context: "Failed to export CSV", category: .analytics)
            return nil
        }
    }

    func clearAllData() {
        samples.removeAll()
        sessions.removeAll()
        store.clearAll()
        computeStats()
    }

    deinit {
        sampleTask?.cancel()
    }
}

enum AnalyticsPeriod: String, CaseIterable {
    case day = "Day"
    case week = "Week"
    case month = "Month"
}
