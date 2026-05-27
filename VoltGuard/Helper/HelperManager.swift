import Foundation
import ServiceManagement

@MainActor
final class HelperManager: ObservableObject {
    static let shared = HelperManager()

    private let helperConnection: NSXPCConnection?
    private let helperProxy: HelperProtocol?

    @Published private(set) var isHelperInstalled: Bool = false
    @Published private(set) var helperVersion: String = ""

    private let machServiceName = "com.voltguard.helper"

    private init() {
        let connection = NSXPCConnection(machServiceName: machServiceName)
        connection.remoteObjectInterface = NSXPCInterface(with: HelperProtocol.self)
        self.helperConnection = connection
        self.helperProxy = connection.synchronousRemoteObjectProxyWithErrorHandler { error in
            VoltGuardLogger.logError(error, context: "Failed to create helper proxy", category: .helper)
        } as? HelperProtocol
        connection.interruptionHandler = { [weak self] in
            VoltGuardLogger.logHelperEvent("XPC connection interrupted")
            Task { @MainActor in
                self?.isHelperInstalled = false
            }
        }
        connection.invalidationHandler = { [weak self] in
            VoltGuardLogger.logHelperEvent("XPC connection invalidated")
            Task { @MainActor in
                self?.isHelperInstalled = false
            }
        }
        connection.resume()

        Task {
            await checkHelperStatus()
        }
    }

    deinit {
        helperConnection?.invalidate()
    }

    func checkHelperStatus() async {
        do {
            let version = try await helperProxy?.getHelperVersion() ?? "0.0.0"
            await MainActor.run {
                self.helperVersion = version
                self.isHelperInstalled = true
            }
        } catch {
            VoltGuardLogger.logHelperEvent("Helper not installed: \(error.localizedDescription)")
            await MainActor.run {
                self.isHelperInstalled = false
                self.helperVersion = ""
            }
        }
    }

    func installHelper() async -> Bool {
        if #available(macOS 13.0, *) {
            do {
                try SMAppService.daemon(plistName: machServiceName).register()
                VoltGuardLogger.logHelperEvent("Helper installed via SMAppService")
                await checkHelperStatus()
                return true
            } catch {
                VoltGuardLogger.logError(error, context: "Failed to install helper via SMAppService", category: .helper)
            }
        } else {
            var authRef: AuthorizationRef?
            let status = AuthorizationCreate(nil, nil, [], &authRef)
            guard status == errAuthorizationSuccess, let auth = authRef else {
                VoltGuardLogger.logHelperEvent("Authorization failed")
                return false
            }

            var error: Unmanaged<CFError>?
            if SMJobBless(kSMDomainSystemLaunchd, machServiceName as CFString, auth, &error) {
                VoltGuardLogger.logHelperEvent("Helper installed via SMJobBless")
                await checkHelperStatus()
                return true
            } else {
                let errDesc = error?.takeRetainedValue().localizedDescription ?? "Unknown error"
                VoltGuardLogger.logHelperEvent("SMJobBless failed: \(errDesc)")
            }
        }
        return false
    }

    func uninstallHelper() async -> Bool {
        if #available(macOS 13.0, *) {
            do {
                try await SMAppService.daemon(plistName: machServiceName).unregister()
                await MainActor.run { self.isHelperInstalled = false }
                return true
            } catch {
                VoltGuardLogger.logError(error, context: "Failed to uninstall helper", category: .helper)
            }
        }
        return false
    }

    func setChargeLimit(percentage: Int, hysteresis: Int) async throws -> Bool {
        guard let proxy = helperProxy else {
            throw HelperError.notConnected
        }
        return try await proxy.setChargeLimit(percentage: percentage, hysteresis: hysteresis)
    }

    func setChargingEnabled(_ enabled: Bool) async throws -> Bool {
        guard let proxy = helperProxy else {
            throw HelperError.notConnected
        }
        return try await proxy.setChargingEnabled(enabled)
    }

    func setLowPowerMode(enabled: Bool) async throws -> Bool {
        guard let proxy = helperProxy else {
            throw HelperError.notConnected
        }
        return try await proxy.setLowPowerMode(enabled: enabled)
    }
}

enum HelperError: LocalizedError {
    case notConnected
    case installationFailed

    var errorDescription: String? {
        switch self {
        case .notConnected: return "Helper tool is not connected. Please install the helper."
        case .installationFailed: return "Failed to install helper tool."
        }
    }
}
