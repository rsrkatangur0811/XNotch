# XNotch

XNotch is a powerful macOS utility that transforms your Mac's notch (or menu bar area) into an interactive, dynamic hub. Inspired by the "Dynamic Island" experience, XNotch brings contextual information, quick actions, and vital system tools directly to the top of your screen.

## ✨ Core Modules & Features

XNotch integrates seamlessly with your macOS environment using various specialized modules. Each module is designed to expand dynamically to give you more control when you need it.

- **Now Playing:** Stay in control of your media. View beautiful album art, see the currently playing track, and control playback. Includes a real-time audio spectrogram.
- **Teleprompter:** Read scripts directly from your notch area. Perfect for video calls or presentations, keeping your eyes near the camera.
- **AirDrop / Shelf:** A convenient drop zone right in your notch. Quickly drag and drop files to share via AirDrop or store them temporarily on the shelf.
- **Calendar:** Keep track of your day. View upcoming events and meetings at a glance without opening the Calendar app.
- **Weather:** Get real-time weather conditions and temperatures for your current location directly in the notch.
- **System HUD:** Quickly manage system settings including display brightness, volume, and keyboard backlighting.
- **Battery:** Keep track of your Mac's battery life with visual indicators and percentage displays.
- **Connectivity:** Monitor your Wi-Fi and Bluetooth status, and see connected devices.
- **Focus & Notifications:** Manage your focus modes and view incoming notifications dynamically as they arrive.
- **Gestures:** Interact with XNotch naturally using intuitive swipe gestures (e.g., swipe down to expand, swipe up to collapse).

## 🔒 Permissions

To provide its deep system integration, XNotch requires several macOS permissions. The app includes a dedicated permissions manager that will prompt you for these as needed. You can also manage them in System Settings > Privacy & Security.

- **Accessibility (Required):** Needed for gesture detection and system event monitoring.
- **Screen Recording (Required):** Allows XNotch to render properly over other windows and in screen recordings.
- **Calendar (Optional):** Required to show your upcoming events in the Calendar module.
- **Notifications (Optional):** Required to mirror system notifications in the notch.
- **Microphone (Optional):** Required for the audio visualization (spectrogram) in the Now Playing module.
- **Location (Optional):** Required to fetch and display local weather information.
- **Bluetooth (Optional):** Required to show connected device statuses.

## 🛠️ Built With

XNotch is a native macOS application built using modern Apple frameworks:
- **Language:** Swift
- **UI Framework:** SwiftUI for declarative, animated views
- **System Integration:** AppKit for advanced window management, global event monitoring, and gestures
- **Hardware/System Hooks:** AVFoundation, CoreLocation, and EventKit for deep system integration

## 🚀 Getting Started

### Prerequisites
- macOS 12.0 or later (macOS 13+ recommended for full SwiftUI compatibility)
- Xcode 14.0 or later

### Installation
1. Clone this repository to your local machine:
   ```bash
   git clone https://github.com/rsrkatangur0811/XNotch.git
   ```
2. Open the project folder in Xcode.
3. Select your Mac as the build destination.
4. Click **Run** (Command + R) to build and launch the application.

When you first launch XNotch, it will securely request Accessibility and Screen Recording permissions to function correctly. Once granted, hover over the notch or use gestures to expand it and interact with the modules!

## 📸 Screenshots

XNotch features beautifully designed expandable views:
- **Teleprompter:** Keeps your script right near your webcam.
- **Now Playing:** Full media controls with album art and live audio spectrogram.
- **Calendar & Weather:** Your day at a glance.
- **Shelf:** A quick drop zone for AirDrop and file management.

<p align="center">
  <img src="Screenshots/screenshot1.png" width="400">
  <img src="Screenshots/screenshot2.png" width="400">
  <img src="Screenshots/screenshot3.png" width="400">
  <img src="Screenshots/screenshot4.png" width="400">
</p>

---
*Created by rsrkatangur0811*
