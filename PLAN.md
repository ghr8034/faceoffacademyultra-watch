# Fix TestFlight install failure (App Group entitlement mismatch)

## Problem
Build 105 fails to install from TestFlight because the App Groups entitlement uses an identifier (`group.app.rork.faceoffacademy`) that doesn't match your app's bundle ID and likely isn't registered in your provisioning profile.

## Fix
Update the App Group identifier everywhere to match your actual bundle ID pattern:

- **Old:** `group.app.rork.faceoffacademy`
- **New:** `group.app.rork.faceoffacademyultra-clone2`

### Files updated:
- [x] **App entitlements file** — changed the App Group ID
- [x] **Widget entitlements file** — changed the App Group ID to match
- [x] **StorageService** — updated the shared UserDefaults suite name
- [x] **ReminderService** — updated the shared UserDefaults suite name
- [x] **Widget stats provider** — updated the shared UserDefaults suite name
- [x] **Widget reminder provider** — updated the shared UserDefaults suite name

This ensures the App Group matches your bundle ID and will be automatically provisioned correctly by Xcode's automatic signing, allowing the app to install from TestFlight.
