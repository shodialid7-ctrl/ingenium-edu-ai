# Local development

Use Flutter 3.50.2 (Dart 3.14.2, verified in CI setup). Install Android SDK and JDK 17 for Android or Visual Studio with Desktop development with C++ for Windows.

From app:
- Generate missing platform scaffolding: flutter create --no-pub --platforms=android,windows --org uz.ingenium .
- For Android run python tool/configure_android.py from app. This adds microphone and Internet permissions, disables Android backups and sets a loopback-only cleartext network policy.
- Run flutter pub get, flutter analyze --no-fatal-infos --no-fatal-warnings, flutter test.
- Run flutter run on a selected target.
- Android development APK: flutter build apk --debug.
- Windows build: flutter build windows --release. Distribute the entire Release directory, not only the executable.

The app is local-first. No backend is required. Optional cloud AI uses the user's key; optional local AI uses a separately running loopback engine. Never commit credentials. The old backend is legacy.

GitHub Actions: Flutter checks runs on app pushes. Alpha build runs when its workflow is added or changed on main, or manually through workflow_dispatch. Both platform jobs require successful analysis and tests. Download the artifacts from the successful run. The Android artifact is a debug-signed testing build, not a production release. Windows is an unsigned portable bundle, not an installer. Native runtime and privacy checks on physical devices remain required.
