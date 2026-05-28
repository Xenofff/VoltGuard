import Foundation
import IOKit
import IOKit.pwr_mgt

print("HELPER_STARTUP_LOG: Helper process has started")
NSLog("HELPER_STARTUP_LOG: Helper process has started (service: com.voltguard.app.VoltGuardHelper)")

let helper = HelperDelegate()
let listener = NSXPCListener(machServiceName: "com.voltguard.app.VoltGuardHelper")
listener.delegate = helper
listener.resume()
print("HELPER_STARTUP_LOG: Listener resumed, entering RunLoop")
RunLoop.main.run()
