# HerSafeWalk — Women's Safety Mobile Application (Flutter, Android, IoT)

**HerSafeWalk** is an offline-first women's safety Android application built with **Flutter** and **ESP32 Bluetooth Low Energy (BLE)** wearable integration. It combines one-tap & hardware-triggered SOS emergency alerts, real-time GPS location tracking, Safe Walk check-in timers, and trusted-contact SMS/Call notifications.

## Key Features

- **One-Tap & Long-Press SOS Alerts**: Tap for a configurable countdown (cancelable) or long-press for instant SOS dispatch.
- **Native Android Direct SMS + Fallback Composer**: Sends GPS coordinates, Google Maps link, and street address directly via Android `SmsManager` (`MainActivity.kt` MethodChannel), with automatic fallback to the SMS composer if `SEND_SMS` is not granted.
- **Real-Time Location Tracking & Live Map**: Continuous GPS route tracking rendered on an OpenStreetMap (`flutter_map`) with route polyline and one-tap link copy.
- **Safe Walk Check-In & Inactivity Monitor**: Set a 5, 10, 15, or 30-minute walk timer; additionally, an inactivity check prompts *"Are you okay?"* if you stop moving for too long and triggers SOS if unanswered.
- **Fake Incoming Call**: Trigger an instant or delayed (5s/15s/30s) realistic incoming call with system ringtone and vibration to safely exit uncomfortable situations.
- **Smarter Live Map & Hybrid Cloud Sync**: Displays nearby **Police Stations & Hospitals** (via OpenStreetMap Overpass API with offline caching) with one-tap directions, plus optional **Firebase Realtime Database** live location sharing viewed via `docs/live_tracker.html` alongside automatic offline SMS fallback.
- **Trusted Contacts (SQLite + Phonebook Import)**: Store emergency contacts locally with primary contact designation and quick-call support.
- **IoT Wearable Integration (ESP32 BLE + Built-In Simulator)**:
  - Connects to an ESP32 BLE wearable (`HerSafeWalk Band`) for hardware panic button (`SOS_BTN`) and fall/impact (`SOS_FALL`) triggers.
  - Supports two-way commands (`BUZZ_ON`, `BUZZ_OFF`, `ACK`) to sound the wearable buzzer or confirm SOS dispatch.
  - Includes an in-app **IoT Hardware Simulator** to test hardware triggers without physical components.

## Project Structure

```text
HerSafeWalk/
├── android/app/src/main/
│   ├── AndroidManifest.xml
│   └── kotlin/com/hersafewalk/app/MainActivity.kt
├── docs/
│   └── live_tracker.html
├── iot_firmware/hersafewalk_ble_sos/
│   └── hersafewalk_ble_sos.ino
├── lib/
│   ├── main.dart
│   ├── models/
│   │   ├── location_point.dart
│   │   ├── sos_event.dart
│   │   └── trusted_contact.dart
│   ├── providers/
│   │   └── safety_provider.dart
│   ├── services/
│   │   ├── database_service.dart
│   │   ├── iot_ble_service.dart
│   │   ├── location_service.dart
│   │   ├── notification_service.dart
│   │   ├── permission_service.dart
│   │   ├── preferences_service.dart
│   │   └── sos_service.dart
│   └── views/
│       ├── contacts_screen.dart
│       ├── home_screen.dart
│       ├── iot_device_screen.dart
│       ├── live_map_screen.dart
│       ├── main_shell.dart
│       └── settings_screen.dart
├── test/
│   ├── models_test.dart
│   └── widget_test.dart
└── pubspec.yaml
```

## BLE GATT Protocol (App ↔ ESP32)

| Characteristic | UUID | Direction | Payload |
| --- | --- | --- | --- |
| Service | `4fafc201-1fb5-459e-8fcc-c5c9c331914b` | — | Primary HerSafeWalk Service |
| SOS Trigger | `beb5483e-36e1-4688-b7f5-ea07361b26a8` | Notify / Read | `SOS_BTN`, `SOS_FALL`, `SOS_SHAKE` |
| Battery Level | `beb5483e-36e1-4688-b7f5-ea07361b26a9` | Notify / Read | `0–100` (1 byte `uint8`) |
| Device Command | `beb5483e-36e1-4688-b7f5-ea07361b26aa` | Write | `BUZZ_ON`, `BUZZ_OFF`, `ACK` |

## ESP32 Wiring

| Component | ESP32 Pin | Notes |
| --- | --- | --- |
| Panic Push Button | `GPIO 14` → `GND` | Uses internal `INPUT_PULLUP` |
| Tilt / Vibration Sensor | `GPIO 27` → `GND` | Optional fall/impact trigger |
| Active Buzzer | `GPIO 25` → `GND` | Controlled by app or SOS trigger |
| Status LED | `GPIO 2` | Onboard LED (ON when BLE connected) |

## Getting Started (Flutter)

1. Install **Flutter SDK** (>= 3.2.0) and **Android Studio / Android SDK**.
2. Fetch dependencies, verify tests, and run on an Android device:
   ```bash
   flutter pub get
   flutter test
   flutter run
   ```
3. Flash `iot_firmware/hersafewalk_ble_sos/hersafewalk_ble_sos.ino` onto an ESP32 via Arduino IDE (or use the **IoT Hardware Simulator** tab in the app).
