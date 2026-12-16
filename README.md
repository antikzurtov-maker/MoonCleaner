# MoonCleaner 🌕
A no-ads, offline-first 3D lunar cleaning simulator for Android, built with Godot 4.

## Current milestone
The repository is being developed in playable milestones. The first target is a polished, lightweight lunar outpost prototype with touch controls, a visible cleaning loop, local progress, and an Android APK workflow.

## Design pillars
- No ads, subscriptions, donations, energy timers, or online requirement.
- Low-poly 3D art direction with a dark lunar sky and warm industrial lighting.
- Touch-first controls and scalable graphics for Android devices.
- Cleaning visibly changes the terrain and rewards collected lunar dust.
- Progression, upgrades, exploration, secrets, and achievements are planned as real game systems.

## Build
Open the project in Godot 4.4.1 or later. The Android export preset and GitHub Actions workflow will produce a debug APK artifact when the project is ready to export.

The APK is a development build until it has been installed and tested on a physical Android device.


## Android build from a phone
1. Open the repository and select **Actions**.
2. Open **Build Android APK**.
3. Tap **Run workflow** and confirm the `main` branch.
4. When the run finishes, open it and download the `MoonCleaner-Android-debug` artifact.

The artifact is a ZIP containing the APK. Extract it on Android, then install the APK. The first export still needs a successful Actions run and a real-device smoke test before it can be called verified.

## Current implementation
- Procedural 3D lunar site, landing pad, habitat, solar panels, beacon, crater rims, rocks, and stars.
- Third-person astronaut prototype and on-screen directional controls.
- Toggleable cleaning mode, visible cleaned terrain tiles, dust/credit counters, sector progress.
- Local save/load of cleaned terrain and collected resources.
- Compatibility renderer selected for broad Android GPU support.
