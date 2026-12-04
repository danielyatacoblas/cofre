import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

/// App preferences that are not sensitive and must be readable before the
/// vault is unlocked (the lock screen already uses the chosen theme).
@immutable
class Preferences {
  const Preferences({this.themeMode = ThemeMode.system, this.haptics = true});

  final ThemeMode themeMode;

  /// Vibration on key actions ("Vibración" in Ajustes).
  final bool haptics;

  Preferences copyWith({ThemeMode? themeMode, bool? haptics}) => Preferences(
    themeMode: themeMode ?? this.themeMode,
    haptics: haptics ?? this.haptics,
  );

  Map<String, Object?> toJson() => {
    'themeMode': themeMode.name,
    'haptics': haptics,
  };

  /// Unknown or missing values fall back to the defaults.
  factory Preferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const Preferences();
    final mode = json['themeMode'];
    final haptics = json['haptics'];
    return Preferences(
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == mode,
        orElse: () => ThemeMode.system,
      ),
      // Files written before 0.3.0 have no field: vibration stays on.
      haptics: haptics is bool ? haptics : true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Preferences &&
      other.themeMode == themeMode &&
      other.haptics == haptics;

  @override
  int get hashCode => Object.hash(themeMode, haptics);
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
