# Still

A Flutter starter for Android that keeps study and work hours on one device. The dashboard and the Android launcher widget share the same SQLite log. No account, server or API key is required.

## Run on Windows, macOS or Linux

Use a recent stable Flutter SDK (3.32 or later with Dart 3.8 or later), Android SDK and a connected Android phone or emulator. Confirm that Flutter reports a working Android toolchain. Extract the ZIP and open a terminal in the Still directory containing setup.dart.

```sh
flutter doctor
dart setup.dart
cd stilltime
flutter run
```

The setup script asks your installed Flutter SDK to generate its matching Android Gradle project. It copies the app, Kotlin code, widget resources and tests into that new project, resolves dependencies, formats Dart and runs the tests. It refuses to overwrite an existing stilltime directory. Open the generated **stilltime** directory in Android Studio or VS Code for further development. The **source** directory is the original template. Changes to one directory do not sync to the other.

If dependency resolution or tests fail after the source has been copied, work from inside stilltime. Run `flutter pub get`, `flutter analyze` and `flutter test` there. To build a local debug APK, use `flutter build apk --debug`. This archive contains source only.

## First session

1. Choose Study or Work. Optionally name the session, for example “SQL joins” or “OneHRMS testing”. Press Start.
2. Long-press an empty space on the Android launcher, choose Widgets and drag **Still timer** onto the home screen. Allow roughly four columns by two rows. Increase the widget size if your launcher uses larger fonts.
3. Stop and save from either screen. The widget shows the running session separately from the day's saved totals. While idle, either start button begins an unnamed session. Tap the header to return to the app.
4. Tap a bar in the chart for a day's breakdown. The app includes active time in today's totals. A session crossing midnight counts on both dates, with each date receiving only its own minutes.
5. Tap + to log missed time. Tap a completed session in History to rename it, change its type, adjust dates and times or delete it. Stop an active session before editing. Overlapping intervals are rejected.

## Design and implementation

- The [Liquid Glass UI reference](https://liquidglass.onemorethink.dev/) targets React and WebGL2. This project uses Flutter's own clipped backdrop blur, gradients and animated selection controls. It does not import that website's code or simulate optical refraction. High contrast removes blur and reduced motion shortens transitions.
- The landscape is a Flutter CustomPainter in a RepaintBoundary. The seven bars show the last seven local dates. Blue means study and orange means work. The tallest bar is the longest day.
- Flutter uses the **still/log** method channel. The native Android activity and AppWidgetProvider share a serial executor and SQLite store. The widget uses RemoteViews and Chronometer. No always-running service is needed.
- A running timer has a saved start time and an empty end time. Timers count time away from the app, including sleep and power-off. Manual clock changes can affect durations. Dates use the device's current time zone. Check History after travel or a clock change.
- Saved totals refresh on actions and widget updates. Android may defer background refresh after midnight. The date on the widget identifies the displayed totals. Opening the app requests a refresh.
- Data is local. Clearing app storage or uninstalling can erase it. There is no export, cloud sync, pause function or iOS implementation yet.

## Verification

The included Flutter tests cover time calculations, midnight, clock display and the main start/stop flow with a simulated platform channel. They still need to be run with the SDK. The native integration needs a physical Android test.

1. Start Study on the widget. Open the app, confirm the same timer, then send the app to the background and lock the phone for one minute.
2. Unlock, stop from the widget and verify one saved entry in History. Repeat with Work and stop from Flutter. Try a double tap and confirm there are no duplicate active sessions.
3. Enter 23:45 yesterday to 00:20 today on a free interval. Confirm 15 minutes yesterday and 20 minutes today. Try an overlapping entry.
4. Run `flutter run --profile` on the target phone. In DevTools Performance, test repeated tab changes and scrolling while timing. Check UI and raster times against 16.7 ms at 60 Hz or 8.3 ms at 120 Hz. Compare with blur disabled before considering a more expensive refraction shader.
