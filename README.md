# Echo Vision Control

Flutter companion app for the Echo Vision smart brooch + smart glasses.

## Run
```
flutter create . --platforms=android,ios,web   # generates the platform folders once
flutter pub get
flutter run
```
Requires Flutter >= 3.27.

## Screens (lib/screens)
dashboard, sign_to_speech, speech_to_sign, avatar_studio, history, settings.

## Where to plug in the real hardware
- `lib/state.dart` -> `AppState` holds devices, battery, history and TTS. Replace the simulated values with BLE/Wi-Fi data.
- `lib/screens/sign_to_speech.dart` -> `_tick()` simulates recognition; call your model output into `_recognize(index, confidence)`.
- `lib/data/signs.dart` -> sign dictionary and poses (illustrative, not real ArSL).

## Try it on an iPhone (free)
1. Push to GitHub (branch `main`), then repo Settings -> Pages -> Source: **GitHub Actions**.
2. The "Deploy web" workflow publishes `https://<user>.github.io/<repo>/`.
3. Open that link in Safari on the iPhone -> Share -> **Add to Home Screen**. It runs full-screen like an app.
Native iOS (optional): run the "Build iOS" workflow, download the .ipa, sideload with Sideloadly/AltStore (free Apple ID, 7-day expiry).

## Real devices (step 1: link layer)
- `lib/link/` — BLE (Nordic UART) and Wi-Fi (WebSocket) links, one JSON message per line. Spec: `docs/PROTOCOL.md`.
- Connect from Dashboard / Settings -> "اتصال". Without a device the app stays in simulation mode.
- `firmware/esp32_echo_link.ino` — test sketch for an ESP32 to verify the link before camera/mic code exists.
- Android APK: Actions -> "Build Android (APK)" -> Run workflow, then download `app-release.apk` from the repo's Releases.

## Sign Lab (step 3) — real camera sign recognition
`web/signlab/index.html` is published with the web app at `<site>/signlab/`.
Open it in the phone/PC browser: start camera -> record ~20 samples per sign -> "تجربة" tab recognises them live
(MediaPipe hand landmarks + k-NN on a 1.5 s landmark sequence). Data is stored in the browser (IndexedDB) and can be exported/imported as JSON.
Recognised signs are broadcast on `BroadcastChannel('echo-vision')` and via `postMessage` (for embedding in the app in the next step).
