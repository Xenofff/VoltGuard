import Foundation

@MainActor
final class HelperManager: ObservableObject {
    static let shared = HelperManager()

    private var helperConnection: NSXPCConnection?

    @Published private(set) var isHelperInstalled: Bool = false
    @Published private(set) var helperVersion: String = ""

    private let machServiceName = "com.voltguard.app.VoltGuardHelper"

    private init() {
        // Intentionally do NOT auto-connect.
        // The helper is not fully configured yet; connecting eagerly causes log spam and repeated interruptions.
    }

    deinit {
        helperConnection?.invalidate()
    }

    private func ensureConnection() -> NSXPCConnection {
        if let existing = helperConnection { return existing }

        VoltGuardLogger.debug("Creating helper XPC connection (on-demand) to \(machServiceName)", category: .xpc)
        let connection = NSXPCConnection(serviceName: machServiceName)
        connection.remoteObjectInterface = NSXPCInterface(with: HelperProtocol.self)

        connection.interruptionHandler = { [weak self] in
            Task { @MainActor in
                VoltGuardLogger.notice("Helper XPC connection interrupted", category: .xpc)
                self?.isHelperInstalled = false
                self?.helperVersion = ""
                self?.helperConnection?.invalidate()
                self?.helperConnection = nil
            }
        }

        connection.invalidationHandler = { [weak self] in
            Task { @MainActor in
                VoltGuardLogger.notice("Helper XPC connection invalidated", category: .xpc)
                self?.isHelperInstalled = false
                self?.helperVersion = ""
                self?.helperConnection = nil
            }
        }

        connection.resume()
        helperConnection = connection
        return connection
    }

    private func proxy() throws -> HelperProtocol {
        let connection = ensureConnection()
        let proxy = connection.remoteObjectProxyWithErrorHandler { error in
            VoltGuardLogger.logError(error, context: "Helper proxy error", category: .xpc)
        }
        guard let typed = proxy as? HelperProtocol else {
            throw HelperError.notConnected
        }
        return typed
    }

    func checkHelperStatus() async {
        do {
            let version = try await proxy().getHelperVersion()
            helperVersion = version
            isHelperInstalled = true
        } catch {
            VoltGuardLogger.debug("Helper status check failed: \(error.localizedDescription)", category: .xpc)
            isHelperInstalled = false
            helperVersion = ""
        }
    }

    func installHelper() async -> Bool {
        await checkHelperStatus()
        return isHelperInstalled
    }

    func uninstallHelper() async -> Bool {
        isHelperInstalled = false
        helperVersion = ""
        helperConnection?.invalidate()
        helperConnection = nil
        return true
    }

    func setChargeLimit(percentage: Int, hysteresis: Int) async throws -> Bool {
        guard isHelperInstalled else { throw HelperError.notConnected }
        return try await proxy().setChargeLimit(percentage: percentage, hysteresis: hysteresis)
    }

    func setChargingEnabled(_ enabled: Bool) async throws -> Bool {
        guard isHelperInstalled else { throw HelperError.notConnected }
        return try await proxy().setChargingEnabled(enabled)
    }

    func setLowPowerMode(enabled: Bool) async throws -> Bool {
        guard isHelperInstalled else { throw HelperError.notConnected }
        return try await proxy().setLowPowerMode(enabled: enabled)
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
