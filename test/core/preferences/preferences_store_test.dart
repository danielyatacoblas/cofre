import 'dart:io';

import 'package:cofre/core/preferences/preferences_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cofre_prefs');
    file = File('${dir.path}${Platform.pathSeparator}preferences.json');
  });
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  test('missing file loads the system default', () async {
    expect(await FilePreferencesStore(file).load(), const Preferences());
    expect(const Preferences().themeMode, ThemeMode.system);
  });

  test('file round trip keeps the theme mode across instances', () async {
    for (final mode in [ThemeMode.dark, ThemeMode.light, ThemeMode.system]) {
      await FilePreferencesStore(file).save(Preferences(themeMode: mode));
      final loaded = await FilePreferencesStore(file).load();
      expect(loaded.themeMode, mode);
    }
    expect(await file.readAsString(), '{"themeMode":"system","haptics":true}');
    expect(File('${file.path}.tmp').existsSync(), isFalse);
  });

  test('vibration round trips and defaults to on', () async {
    expect(const Preferences().haptics, isTrue);
    await FilePreferencesStore(file)
        .save(const Preferences(themeMode: ThemeMode.dark, haptics: false));
    final loaded = await FilePreferencesStore(file).load();
    expect(
      loaded,
      const Preferences(themeMode: ThemeMode.dark, haptics: false),
    );
    expect(loaded.copyWith(haptics: true).haptics, isTrue);
  });

  test(
    'files from older versions without the field keep vibration on',
    () async {
      await file.writeAsString('{"themeMode":"light"}');
      final loaded = await FilePreferencesStore(file).load();
      expect(loaded.themeMode, ThemeMode.light);
      expect(loaded.haptics, isTrue);
      // A wrong type falls back to the default too.
      await file.writeAsString('{"themeMode":"dark","haptics":"no"}');
      expect((await FilePreferencesStore(file).load()).haptics, isTrue);
    },
  );

  test('creates the parent directory on save', () async {
    final nested = File(
      '${dir.path}${Platform.pathSeparator}a${Platform.pathSeparator}p.json',
    );
    await FilePreferencesStore(nested)
        .save(const Preferences(themeMode: ThemeMode.light));
    expect(
      (await FilePreferencesStore(nested).load()).themeMode,
      ThemeMode.light,
    );
  });

  test('corrupt or unexpected content falls back to system', () async {
    for (final content in [
      '{not json',
      '',
      '[1, 2]',
      '{"themeMode": 3}',
      '{"themeMode": "sepia"}',
    ]) {
      await file.writeAsString(content);
      expect(
        (await FilePreferencesStore(file).load()).themeMode,
        ThemeMode.system,
        reason: content,
      );
    }
  });

  test('memory store records saves', () async {
    final store = MemoryPreferencesStore();
    await store.save(const Preferences(themeMode: ThemeMode.dark));
    expect((await store.load()).themeMode, ThemeMode.dark);
    expect(store.saves, 1);
  });
}
