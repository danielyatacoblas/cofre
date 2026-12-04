# Device flow test

`app_flow_test.dart` runs on an Android phone or emulator (create vault → lock →
unlock → invalidated key → recovery).

`integration_test` is not in `dev_dependencies` on purpose: with Flutter
3.50.1 the generated plugin registrant then references
`IntegrationTestPlugin` in release builds and `flutter build apk --release`
fails. To run the test:

```bash
flutter pub add dev:integration_test --sdk=flutter
flutter test integration_test
flutter pub remove integration_test   # before building a release
```

## Real fingerprint (`biometric_test.dart`)

Needs a device or emulator with a PIN and an enrolled fingerprint. On an emulator:

```bash
adb -s emulator-5554 shell locksettings set-pin 1234
adb -s emulator-5554 shell am start -a android.settings.FINGERPRINT_ENROLL
# enter 1234, tap "More" until "Touch the sensor", then repeat ~10 times:
adb -s emulator-5554 emu finger touch 1 && adb -s emulator-5554 emu finger remove 1
```

Run the test while the host keeps touching the sensor:

```bash
while true; do adb -s emulator-5554 emu finger touch 1; sleep 1; adb -s emulator-5554 emu finger remove 1; sleep 1; done &
flutter test integration_test/biometric_test.dart -d emulator-5554
kill %1
adb -s emulator-5554 shell locksettings clear --old 1234   # remove PIN and fingerprints
```
