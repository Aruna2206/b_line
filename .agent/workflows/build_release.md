---
description: Build Release APK for deployment to devices
---
1. Clean the project to ensure no cache issues
// turbo
flutter clean

2. Install dependencies
// turbo
flutter pub get

3. Build the APK (Release mode)
// turbo
flutter build apk --release

4. (Optional) Build for Windows
// turbo
flutter build windows --release

5. Locate the APK
echo "Android APK: build/app/outputs/flutter-apk/app-release.apk"
echo "Windows Build: build/windows/runner/Release/"
