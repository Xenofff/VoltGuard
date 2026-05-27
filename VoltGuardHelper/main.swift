import Foundation
import IOKit
import IOKit.pwr_mgt

let helper = HelperDelegate()
let listener = NSXPCListener(machServiceName: "com.voltguard.helper")
listener.delegate = helper
listener.resume()
RunLoop.main.run()
