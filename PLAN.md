# Fix TestFlight install failure (App Group entitlement mismatch)

## Problem
Build 105 fails to install from TestFlight because the App Groups entitlement uses an identifier (`group.app.rork.faceoffacademy`) that doesn't match your app's bundle ID and likely isn't registered in your provisioning profile.

## Fix
Update the App Group identifier everywhere to match your actual bundle ID pattern:

- **Old:** `group.app.rork.faceoffacademy`
- **New:** `group.app.rork.faceoffacademyultra-clone2`

### Files to update:
1. **App entitlements file** — change the App Group ID
2. **Widget entitlements file** — change the App Group ID to match
3. **StorageService** — update the shared UserDefaults suite name
4. **ReminderService** — update the shared UserDefaults suite name
5. **Widget stats provider** — update the shared UserDefaults suite name
6. **Widget reminder provider** — update the shared UserDefaults suite name

This ensures the App Group matches your bundle ID and will be automatically provisioned correctly by Xcode's automatic signing, allowing the app to install from TestFlight.