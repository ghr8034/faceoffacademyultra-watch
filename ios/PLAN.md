# Fix TestFlight install failure (App Group entitlement mismatch)

## Problem
Build 105+ fails to install from TestFlight because the App Groups entitlement references an App Group ID that isn't registered in the Apple Developer portal, causing a provisioning profile mismatch.

## Fix (v2) — Remove App Groups entirely
Previous fix (renaming the group ID) didn't resolve it because the group still isn't registered. New approach: remove App Groups from both entitlements files and switch all shared UserDefaults to standard UserDefaults.

### Files updated:
- [x] **App entitlements file** — removed App Groups capability
- [x] **Widget entitlements file** — removed App Groups capability
- [x] **StorageService** — switched from shared suite to UserDefaults.standard
- [x] **ReminderService** — switched from shared suite to UserDefaults.standard
- [x] **Widget stats provider** — switched from shared suite to UserDefaults.standard
- [x] **Widget reminder provider** — switched from shared suite to UserDefaults.standard

Note: Widgets won't receive live data from the app (they run in a separate process with a separate UserDefaults). They will show placeholder data. To restore live widget data in the future, register the App Group in Apple Developer portal and re-add the entitlement.
