# Сохрани этот скрипт как resign.sh
#!/bin/bash
set -e
APP="build/Debug/VoltGuard.app"
codesign --force --sign - \
  --entitlements VoltGuardHelper/VoltGuardHelper.entitlements \
  --timestamp=none --generate-entitlement-der \
  "$APP/Contents/XPCServices/VoltGuardHelper.xpc"

codesign --force --sign - \
  --entitlements VoltGuard/VoltGuard.entitlements \
  --timestamp=none --generate-entitlement-der \
  "$APP"

echo "Helper:" && codesign -dvvv "$APP/Contents/XPCServices/VoltGuardHelper.xpc" 2>&1 | grep -E "executable|Identifier"
echo "App:"   && codesign -dvvv "$APP" 2>&1 | grep -E "executable|Identifier"