# Android APK Build Instructions (Render + Firebase)

## Prerequisites
- Flutter SDK (3.38+)
- Android SDK (API 34–36) & Java 17+ (`JAVA_HOME` pointing to Android Studio JBR or JDK 17)

## Build Release APK for Render Server
Replace `https://your-service.onrender.com` with your deployed Render Web Service URL:
```bash
cd frontend
flutter pub get
flutter build apk --release --dart-define=API_BASE_URL=https://your-service.onrender.com
```
Output APK:
`frontend/build/app/outputs/flutter-apk/app-release.apk`

## Changing Render URL at Runtime
Inside the installed Android app, tap the **Server icon** (top-right of the Sign In card) or go to **Settings -> Backend Server URL**, enter your `https://your-service.onrender.com` URL, and tap **Test** to verify `/health` before signing in.
