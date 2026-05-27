import Foundation

import SwiftUI
import IOKit

extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let divisor = pow(10.0, Double(places))
        return (self * divisor).rounded() / divisor
    }

    func formattedPercentage() -> String {
        String(format: "%.1f%%", self)
    }

    func formattedWatts() -> String {
        String(format: "%.1f W", self)
    }

    func formattedTemperature() -> String {
        String(format: "%.1f°C", self)
    }

    func formattedVoltage() -> String {
        String(format: "%.3f V", self)
    }

    func formattedTimeRemaining() -> String {
        guard self > 0 else { return "--" }
        let hours = Int(self) / 3600
        let minutes = (Int(self) % 3600) / 60
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}

extension Int {
    func formattedCycleCount() -> String {
        return "\(self) cycles"
    }

    func formattedCapacity() -> String {
        return "\(self) mAh"
    }

    func formattedPercentage() -> String {
        return "\(self)%"
    }
}

extension Color {
    static let batteryGreen = Color(red: 0.29, green: 0.78, blue: 0.31)
    static let batteryYellow = Color(red: 0.95, green: 0.70, blue: 0.15)
    static let batteryRed = Color(red: 0.85, green: 0.23, blue: 0.15)
    static let batteryBlue = Color(red: 0.15, green: 0.50, blue: 0.95)

    static func batteryColor(for percentage: Double) -> Color {
        switch percentage {
        case ..<20: return .batteryRed
        case ..<50: return .batteryYellow
        default: return .batteryGreen
        }
    }

    static func healthColor(for health: Double) -> Color {
        switch health {
        case ..<80: return .batteryRed
        case ..<90: return .batteryYellow
        default: return .batteryGreen
        }
    }
}

extension View {
    @ViewBuilder
    func conditionalBorderedProminent() -> some View {
        if #available(macOS 12.0, *) {
            self.buttonStyle(.borderedProminent)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}

extension Date {
    func formattedForAnalytics() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: self)
    }

    func formattedDateOnly() -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: self)
    }
}
