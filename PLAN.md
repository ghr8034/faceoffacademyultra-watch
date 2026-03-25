# Volume boost, rep slider to 1000, rotate sound, and profile fixes

## Changes

### 1. Volume 20% Louder
- Boost all audio playback volume from 1.0 to max system volume
- Since AVAudioPlayer volume is already at 1.0 (max), the fix is to remove the `.mixWithOthers` audio session option — this currently ducks the volume. Switching to `.duckOthers` or removing the option entirely will make the app's audio significantly louder
- Also ensure the audio session category uses `.playback` with no volume-reducing options

### 2. Rep Count Slider Up to 1,000
- Increase the maximum rep count from 500 to 1,000
- Update the stepper buttons, text field validation, and range label to reflect the new 1–1,000 range

### 3. Audible "ROTATE" After Each Cycle Completes
- Add a `playRotate()` method to the audio service that plays a "rotate" audio file (once you re-upload it)
- Falls back to TTS saying "Rotate" if the file isn't found
- Play the rotate sound at the end of each rep (after the rep completes, before the next rep begins)
- Add a preloaded rotate player just like down/set/whistle

### 4. Profile Save & Navigation Fixes
- **Keyboard dismiss**: Add a toolbar "Done" button above the keyboard so it can be dismissed
- **Save confirmation**: After saving, show a brief "Saved!" banner so the user knows it worked
- **Home button**: Add a "Home" toolbar button (top-left) that switches back to the Home tab, so the user doesn't have to force-quit the app
