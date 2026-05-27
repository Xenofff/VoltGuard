import Foundation
import IOKit.ps
import Combine

@MainActor
final class PowerSourceObserver: ObservableObject {
    static let shared = PowerSourceObserver()

    @Published private(set) var isConnectedToPower: Bool = false
    @Published private(set) var isCharging: Bool = false

    private var runLoopSource: CFRunLoopSource?
    private var notificationSubject = PassthroughSubject<Void, Never>()

    var publisher: AnyPublisher<Void, Never> {
        notificationSubject.eraseToAnyPublisher()
    }

    private init() {
        setup()
    }

    private func setup() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        var sourceContext = CFRunLoopSourceContext()
        sourceContext.info = context
        sourceContext.perform = { _ in
            Task { @MainActor in
                PowerSourceObserver.shared.updateState()
            }
        }

        runLoopSource = CFRunLoopSourceCreate(kCFAllocatorDefault, 0, &sourceContext)
        if let source = runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(powerSourceChanged),
            name: Notification.Name("NSProcessInfoPowerStateDidChangeNotification"),
            object: nil
        )

        updateState()
    }

    @objc private func powerSourceChanged() {
        updateState()
        notificationSubject.send()
    }

    private func updateState() {
        let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue()
        guard let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let description = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
            return
        }

        let isConnected = description[kIOPSPowerSourceStateKey] as? String == "AC Power"
        let charging = description[kIOPSIsChargingKey] as? Bool ?? false

        isConnectedToPower = isConnected
        isCharging = charging
    }

    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        NotificationCenter.default.removeObserver(self)
    }
}
