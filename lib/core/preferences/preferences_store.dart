import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// App preferences that are not sensitive and must be readable before the
/// vault is unlocked (the lock screen already uses the chosen theme).
@immutable
class Preferences {
  const Preferences({this.themeMode = ThemeMode.system});

  final ThemeMode themeMode;

  Preferences copyWith({ThemeMode? themeMode}) =>
      Preferences(themeMode: themeMode ?? this.themeMode);

  Map<String, Object?> toJson() => {'themeMode': themeMode.name};

  /// Unknown or missing values fall back to the defaults.
  factory Preferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Preferences();
    final mode = json['themeMode'];
    return Preferences(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ThemeMode.system,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Preferences && other.themeMode == themeMode;

  @override
  int get hashCode => themeMode.hashCode;
}

abstract interface class PreferencesStore {
  /// Never throws: an unreadable store yields the defaults.
  Future<Preferences> load();

  Future<void> save(Preferences preferences);
}

/// Plain JSON file, kept outside the encrypted vault on purpose.
class FilePreferencesStore implements PreferencesStore {
  FilePreferencesStore(this.file);

  final File file;

  static const fileName = 'preferences.json';

  /// The store in the app support directory.
  static Future<FilePreferencesStore> open() async {
    final base = await getApplicationSupportDirectory();
    return FilePreferencesStore(
      File('${base.path}${Platform.pathSeparator}$fileName'),
    );
  }

  @override
  Future<Preferences> load() async {
    try {
      if (!await file.exists()) return const Preferences();
      return Preferences.fromJson(jsonDecode(await file.readAsString()));
    } on FormatException {
      return const Preferences();
    } on FileSystemException {
      return const Preferences();
    }
  }

  @override
  Future<void> save(Preferences preferences) async {
    await file.parent.create(recursive: true);
    // Write then rename so a crash never leaves a half-written file.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(preferences.toJson()), flush: true);
    await tmp.rename(file.path);
  }
}

/// In-memory store: the default until `main` provides the file store, and
/// the fake used by tests.
class MemoryPreferencesStore implements PreferencesStore {
  MemoryPreferencesStore([this.saved = const Preferences()]);

  Preferences saved;
  int saves = 0;

  @override
  Future<Preferences> load() async => saved;

  @override
  Future<void> save(Preferences preferences) async {
    saved = preferences;
    saves++;
  }
}
