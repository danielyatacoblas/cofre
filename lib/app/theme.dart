import 'package:material_ui/material_ui.dart';

import '../core/design/theme.dart';

/// Kept for existing callers: Cofre is dark-only (see `core/design`).
ThemeData buildTheme(Brightness brightness) => buildCofreTheme(brightness);
