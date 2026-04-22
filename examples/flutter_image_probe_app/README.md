# flutter_image_probe_app

Flutter example app for verifying that a Zig-backed package can be consumed by a
Flutter application and built for Android.

This app depends on `image_probe_example`, which in turn builds its native
library from Zig through `native_toolchain_zig`.

## What It Does

- builds the Zig native asset as part of the Flutter build
- generates PNG, JPEG, GIF, and WebP sample bytes in Dart
- probes those bytes through the Zig-backed `image_probe_example` API
- renders the detected metadata in a simple Material UI

## Useful Commands

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

The generated debug APK is written to:

```text
build/app/outputs/flutter-apk/app-debug.apk
```
