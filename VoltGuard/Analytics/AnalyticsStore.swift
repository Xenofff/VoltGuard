import Foundation

final class AnalyticsStore {
    static let shared = AnalyticsStore()

    private let samplesFileURL: URL
    private let sessionsFileURL: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let queue = DispatchQueue(label: "com.voltguard.analytics", qos: .utility)

    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appDir = appSupport.appendingPathComponent("VoltGuard")
        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        samplesFileURL = appDir.appendingPathComponent("battery_samples.json")
        sessionsFileURL = appDir.appendingPathComponent("charging_sessions.json")
    }

    // MARK: - Battery Samples

    func saveSamples(_ samples: [BatterySample]) {
        // queue.async НИЧЕГО не возвращает, внутри нет return!
        queue.async { [weak self] in
            guard let self = self else { return }
            do {
                let data = try self.encoder.encode(samples)
                try data.write(to: self.samplesFileURL, options: .atomic)
            } catch {
                print("Failed to save battery samples: \(error)")
            }
        }
    }

    func loadSamples() -> [BatterySample] {
        // Явно указываем тип результата для всего вызова
        return queue.sync { [weak self] () -> [BatterySample] in
            guard let self = self else { return [] }
            
            // Читаем данные
            guard let data = try? Data(contentsOf: self.samplesFileURL) else {
                return []
            }
            
            // Декодируем
            guard let samples = try? self.decoder.decode([BatterySample].self, from: data) else {
                return []
            }
            
            // Фильтруем
            let cutoff = Calendar.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
            let result = samples.filter { $0.timestamp > cutoff }
            
            return result // ОДИН выход для [BatterySample]
        }
    }

    // MARK: - Charging Sessions

    func saveSessions(_ sessions: [ChargingSession]) {
        queue.async { [weak self] in
            guard let self = self else { return }
            do {
                let data = try self.encoder.encode(sessions)
                try data.write(to: self.sessionsFileURL, options: .atomic)
            } catch {
                print("Failed to save charging sessions: \(error)")
            }
        }
    }

    func loadSessions() -> [ChargingSession] {
        return queue.sync { [weak self] in
            guard let self = self else { return [] }
            
            guard let data = try? Data(contentsOf: self.sessionsFileURL) else {
                return []
            }
            
            guard let sessions = try? self.decoder.decode([ChargingSession].self, from: data) else {
                return []
            }
            
            return sessions
        }
    }

    // MARK: - Maintenance

    func clearAll() {
        queue.async { [weak self] in
            guard let self = self else { return }
            try? FileManager.default.removeItem(at: self.samplesFileURL)
            try? FileManager.default.removeItem(at: self.sessionsFileURL)
        }
    }
}
