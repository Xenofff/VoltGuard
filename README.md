# VoltGuard

A modern native macOS application for intelligent battery management. Think of it as an open, native alternative to AlDente Pro, built entirely with Swift and SwiftUI.

## Features

### Core
- **Menu Bar App** — SF Symbols-based adaptive icon, dynamic updates, native popover
- **Battery Status** — percentage, health, cycle count, temperature, power source, watts input, time remaining
- **Charge Limiting** — configurable 50–100% limit with hysteresis (stop at 80%, resume at 75%)
- **Charge to Full** — temporary bypass mode (until unplugged, 1 hour, or until fully charged)
- **Low Power Mode** — toggle directly from menu bar
- **Heat Protection** — automatic pause when temperature exceeds threshold, resume when cooled
- **Sail Mode** — oscillate between two values to reduce micro-cycling
- **Battery Analytics** — Swift Charts graphs with daily/weekly/monthly views
- **Calibration Assistant** — guided battery calibration
- **Smart Scheduling** — nighttime limits and pre-wake full charge (coming soon)

### Technical
- Fully native, no Electron or web views
- Supports Intel and Apple Silicon (macOS 11.0+)
- MVVM architecture with SwiftUI + AppKit
- IOKit power management integration
- XPC privileged helper for advanced charging control
- Low memory footprint (< 100 MB idle)
- Efficient observers, no polling

## Architecture

```
VoltGuard/
├── VoltGuard/              # Main app target
│   ├── App/                # Entry point, AppDelegate
│   ├── MenuBar/            # NSStatusBar controller + popover
│   ├── Battery/            # BatteryManager, models
│   ├── Charging/           # ChargingController, limit logic
│   ├── Analytics/          # Analytics, charts, data store
│   ├── Settings/           # 6-tab settings window
│   ├── Helper/             # XPC helper protocol + manager
│   ├── Notifications/      # UNNotification manager
│   ├── Services/           # Power source + sleep/wake observers
│   ├── Utilities/          # Logger, extensions, UserDefaults
│   ├── Onboarding/         # First-launch flow
│   └── Resources/          # Assets, Info.plist, entitlements
├── VoltGuardHelper/        # Privileged helper tool (XPC)
├── VoltGuardTests/         # Unit tests
└── VoltGuardLaunchAgent/   # Launch daemon plists
```

## Building

### Prerequisites
- macOS 11 Big Sur or later
- Xcode 14+ or Swift 5.7+ toolchain
- Apple Developer account (for code signing and notarization)

### Using Xcode
1. Open `Package.swift` in Xcode (File → Open)
2. Select the "VoltGuard" scheme
3. Build (⌘B) and Run (⌘R)

### Using SwiftPM
```bash
# Build the app
swift build

# Run the app
swift run

# Run tests
swift test
```

### Creating a standalone .app bundle
```bash
swift build -c release
mkdir -p build/VoltGuard.app/Contents/MacOS
cp .build/release/VoltGuard build/VoltGuard.app/Contents/MacOS/
cp VoltGuard/Info.plist build/VoltGuard.app/Contents/
cp -r VoltGuard/Resources/* build/VoltGuard.app/Contents/Resources/
```

## Code Signing

The app must be signed with a valid Apple Developer ID to install the privileged helper tool.

### Main App
```bash
codesign --force --options runtime \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  --entitlements VoltGuard/VoltGuard.entitlements \
  build/VoltGuard.app
```

### Helper Tool
```bash
codesign --force --options runtime \
  --sign "Developer ID Application: Your Name (TEAMID)" \
  --entitlements VoltGuardHelper/VoltGuardHelper.entitlements \
  --identifier com.voltguard.helper \
  build/VoltGuardHelper
```

### Install Helper
```bash
sudo cp build/VoltGuardHelper /Library/PrivilegedHelperTools/com.voltguard.helper
sudo chmod 755 /Library/PrivilegedHelperTools/com.voltguard.helper
sudo cp VoltGuardLaunchAgent/com.voltguard.helper.plist /Library/LaunchDaemons/
sudo launchctl load /Library/LaunchDaemons/com.voltguard.helper.plist
```

## Notarization

```bash
# Create a DMG for distribution
hdiutil create -volname VoltGuard -srcfolder build/VoltGuard.app \
  -ov -format UDZO build/VoltGuard.dmg

# Notarize
xcrun notarytool submit build/VoltGuard.dmg \
  --apple-id "your@email.com" \
  --team-id "TEAMID" \
  --password "@keychain:AC_PASSWORD" \
  --wait

# Staple the ticket
xcrun stapler staple build/VoltGuard.dmg
```

## Compatibility

| macOS Version | Intel | Apple Silicon |
|---|---|---|
| 11 Big Sur | Full | Full |
| 12 Monterey | Full | Full |
| 13 Ventura | Full | Full |
| 14 Sonoma | Full | Full |
| 15 Sequoia | Full | Full |
| 16+ | Full | Full |

### Known Limitations
- Charge limiting via IOKit's `ExternalChargeLimit` may not work on all Mac models.
- Apple Silicon Macs have tighter hardware charge management; the app falls back gracefully.
- Temperature reporting accuracy varies by hardware generation.
- Low Power Mode toggle requires macOS 12+.

## Permissions Required
- **Battery/Power**: IOKit access for reading battery stats
- **Notifications**: For charge limit, temperature, and health alerts
- **System Events**: For Low Power Mode control (via pmset)

## Tech Stack
- Swift 5.9+
- SwiftUI
- AppKit (NSStatusBar, NSVisualEffectView, NSPopover)
- IOKit / IOPowerSources
- ServiceManagement / SMJobBless
- UserNotifications
- OSLog (unified logging)
- Combine (publisher pattern)
- Swift Charts

## License
MIT

## Credits
Built with ❤️ as a native macOS alternative to proprietary battery management tools.
