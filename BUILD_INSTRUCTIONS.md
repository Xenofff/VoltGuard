# VoltGuard Build Instructions

## Quick Start

### Prerequisites
- macOS 11 Big Sur or newer
- Xcode 14+ (recommended) **or** Swift 5.7+ toolchain
- An Apple Developer account for code signing/notarization (optional for development)

### Method 1: Xcode (Recommended)

1. Open `Package.swift` in Xcode:
   ```
   open Package.swift
   ```

2. Select the Scheme:
   - Click on the scheme selector in the toolbar
   - Choose "VoltGuard" > "My Mac"

3. Build and Run:
   - `⌘R` to build and run
   - The app appears in the menu bar

4. To run tests:
   - `⌘U` or Product → Test

### Method 2: Command Line (SwiftPM)

```bash
# Build
swift build

# Run
swift run VoltGuard

# Test
swift test

# Release build
swift build -c release
```

---

## Project Structure

```
VoltGuard/
├── Package.swift              # SwiftPM manifest
├── VoltGuard/                 # Main application
│   ├── Info.plist
│   ├── VoltGuard.entitlements
│   ├── App/
│   │   ├── VoltGuardApp.swift       # @main entry point
│   │   └── AppDelegate.swift        # NSApplicationDelegate
│   ├── MenuBar/
│   │   ├── MenuBarController.swift  # NSStatusBar management
│   │   └── MenuBarPopover.swift     # SwiftUI popover view
│   ├── Battery/
│   │   ├── BatteryModels.swift      # Data models
│   │   └── BatteryManager.swift     # IOKit battery reading
│   ├── Charging/
│   │   └── ChargingController.swift # Charge limiting logic
│   ├── Analytics/
│   │   ├── AnalyticsStore.swift     # Persistence
│   │   ├── BatteryAnalyticsManager.swift
│   │   └── ChartViews.swift         # Swift Charts
│   ├── Settings/
│   │   ├── SettingsView.swift       # Tab container
│   │   ├── GeneralSettingsView.swift
│   │   ├── ChargingSettingsView.swift
│   │   ├── ProtectionSettingsView.swift
│   │   ├── NotificationSettingsView.swift
│   │   ├── AnalyticsSettingsView.swift
│   │   └── AdvancedSettingsView.swift
│   ├── Helper/
│   │   ├── HelperProtocol.swift     # XPC protocol
│   │   └── HelperManager.swift      # SMJobBless management
│   ├── Notifications/
│   │   └── NotificationManager.swift
│   ├── Services/
│   │   ├── PowerSourceObserver.swift
│   │   └── SleepWakeObserver.swift
│   ├── Utilities/
│   │   ├── Extensions.swift
│   │   ├── Logger.swift
│   │   └── UserDefaults+Keys.swift
│   └── Onboarding/
│       └── OnboardingView.swift
├── VoltGuardHelper/            # Privileged helper tool
│   ├── Info.plist
│   ├── VoltGuardHelper.entitlements
│   ├── main.swift
│   └── HelperDelegate.swift
├── VoltGuardLaunchAgent/
│   └── com.voltguard.helper.plist
├── VoltGuardTests/
│   └── VoltGuardTests.swift
├── README.md
└── BUILD_INSTRUCTIONS.md
```

---

## Xcode Project Setup (Manual)

If you prefer a traditional `.xcodeproj` instead of SwiftPM:

1. **Create Xcode Project**:
   - File → New → Project → macOS → App
   - Name: "VoltGuard"
   - Interface: SwiftUI
   - Language: Swift
   - Lifecycle: AppKit App Delegate

2. **Add Source Files**:
   - Drag the `VoltGuard/` directory into Xcode
   - Ensure "Create groups" is selected
   - Add to the VoltGuard target

3. **Add Helper Target**:
   - File → New → Target → macOS → XPC Service
   - Name: "VoltGuardHelper"
   - Bundle Identifier: `com.voltguard.helper`

4. **Configure Signing & Capabilities**:
   - Main app: Add Hardened Runtime + com.apple.security.device.usb
   - Helper: Hardened Runtime + IOKit entitlement

5. **Configure Info.plist**:
   - Verify `CFBundleIdentifier` = `com.voltguard.app`
   - Add `SMPrivilegedExecutables` with helper requirements

6. **Add Dependencies**:
   - None (all Apple frameworks)

---

## Code Signing

### Development Signing
In Xcode, the automatic signing works for development builds:
1. Open target settings → Signing & Capabilities
2. Select your team
3. Xcode handles automatic signing

### Distribution Signing

#### Main App
```bash
codesign --force --options runtime \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  --entitlements VoltGuard/VoltGuard.entitlements \
  VoltGuard.app
```

#### Helper Tool
```bash
codesign --force --options runtime \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  --entitlements VoltGuardHelper/VoltGuardHelper.entitlements \
  --identifier com.voltguard.helper \
  VoltGuardHelper
```

#### Verify
```bash
codesign -dvvv VoltGuard.app
codesign -dvvv VoltGuardHelper
```

---

## Helper Tool Installation

The helper tool requires root privileges and must be installed as a launch daemon.

### Automatic Installation (via SMJobBless)
The app includes `HelperManager` which can install the helper automatically:
1. Build both targets
2. Run the app
3. Go to Settings → Advanced → "Install Helper"
4. Authenticate when prompted

### Manual Installation
```bash
# Stop existing service (if any)
sudo launchctl unload /Library/LaunchDaemons/com.voltguard.helper.plist 2>/dev/null

# Copy helper binary
sudo cp build/VoltGuardHelper /Library/PrivilegedHelperTools/com.voltguard.helper
sudo chmod 755 /Library/PrivilegedHelperTools/com.voltguard.helper
sudo chown root:wheel /Library/PrivilegedHelperTools/com.voltguard.helper

# Install launch daemon plist
sudo cp VoltGuardLaunchAgent/com.voltguard.helper.plist /Library/LaunchDaemons/
sudo chmod 644 /Library/LaunchDaemons/com.voltguard.helper.plist
sudo chown root:wheel /Library/LaunchDaemons/com.voltguard.helper.plist

# Load the service
sudo launchctl load /Library/LaunchDaemons/com.voltguard.helper.plist

# Verify it's running
sudo launchctl list | grep voltguard
```

---

## Entitlements

### VoltGuard (Main App)
- `com.apple.security.app-sandbox`: NOT sandboxed (needs system access)
- `com.apple.security.device.usb`: Battery controller access

### VoltGuardHelper (Helper)
- `com.apple.private.iokit.IOServiceSetProperties`: Required for charge limiting via IOKit
- **Not sandboxed** (privileged tool)

---

## Launch at Login

The app uses `SMAppService` (macOS 13+) to register as a login item:

```swift
try SMAppService.mainApp.register()  // Enable
try SMAppService.mainApp.unregister() // Disable
```

On macOS 11-12, this falls back gracefully with a warning.

---

## Testing

### Running Tests
```bash
swift test
```

### Adding Tests
Add test files to `VoltGuardTests/`. Tests cover:
- Model initialization and calculations
- Settings persistence
- Formatting utilities
- Color mappings
- Analytics periods

---

## Notarization

Required for distribution outside the Mac App Store:

```bash
# Create installable DMG
hdiutil create -volname "VoltGuard" \
  -srcfolder build/VoltGuard.app \
  -ov -format UDZO \
  build/VoltGuard.dmg

# Submit for notarization
xcrun notarytool submit build/VoltGuard.dmg \
  --apple-id "your@apple.com" \
  --team-id "YOUR_TEAM_ID" \
  --password "@keychain:AC_PASSWORD" \
  --wait

# Staple the ticket
xcrun stapler staple build/VoltGuard.dmg

# Verify
spctl -a -t install -vv build/VoltGuard.dmg
```

---

## Performance Tuning

- **Sampling Interval**: 60s default, adjustable in Analytics settings
- **Charge Update Interval**: 10s between charging state checks
- **Memory**: Below 100 MB RSS when idle
- **CPU**: < 1% when idle (no active polling)

---

## Troubleshooting

### "Helper not connected"
1. Go to Settings → Advanced → "Install Helper"
2. Enter admin password
3. If still failing, manual install (see above)

### "Cannot set charge limit"
Some Mac models don't expose `ExternalChargeLimit` in IOKit. The app falls back gracefully by disabling sleep during charging. This is less precise but safe.

### App not appearing in menu bar
Check if it's running via Activity Monitor. The app uses `LSUIElement` (no dock icon, no menu bar process). If it crashed, relaunch it.

### Battery data not updating
- Verify the app has IOKit access
- Restart the app
- Check Console logs for "com.voltguard" messages
