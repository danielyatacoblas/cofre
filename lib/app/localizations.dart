import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Spanish labels for the framework's own buttons and tooltips (back,
/// menus, date picker), so screen readers never switch to English. The
/// app ships one language and adds no localization packages.
class CofreMaterialLocalizations extends DefaultMaterialLocalizations {
  const CofreMaterialLocalizations();

  static const LocalizationsDelegate<MaterialLocalizations> delegate =
      _Delegate();

  @override
  String get backButtonTooltip => 'Atrás';
  @override
  String get closeButtonTooltip => 'Cerrar';
  @override
  String get clearButtonTooltip => 'Borrar texto';
  @override
  String get deleteButtonTooltip => 'Eliminar';
  @override
  String get moreButtonTooltip => 'Más';
  @override
  String get showMenuTooltip => 'Más opciones';
  @override
  String get openAppDrawerTooltip => 'Abrir menú';
  @override
  String get nextMonthTooltip => 'Mes siguiente';
  @override
  String get previousMonthTooltip => 'Mes anterior';
  @override
  String get popupMenuLabel => 'Menú';
  @override
  String get dialogLabel => 'Diálogo';
  @override
  String get alertDialogLabel => 'Alerta';
  @override
  String get cancelButtonLabel => 'Cancelar';
  @override
  String get okButtonLabel => 'Aceptar';
  @override
  String get modalBarrierDismissLabel => 'Cerrar';
}

class _Delegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _Delegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const CofreMaterialLocalizations());

  @override
  bool shouldReload(_Delegate old) => false;
}
