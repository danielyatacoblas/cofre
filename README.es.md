# Cofre (resumen en español)

Libreta de gastos para Android e iOS que vive solo en tu teléfono, en una bóveda cifrada que abre tu huella, tu rostro o tu PIN. Escaneas un recibo y el OCR lo lee en el equipo; tocas una etiqueta NFC propia y el gasto queda registrado. Proyecto de portafolio con datos de demo: sin cuentas, sin nube, sin analítica, y nunca lee tarjetas bancarias.

**Qué demuestra**
- Flutter con hardware real: biometría, Keystore/Keychain, cámara + ML Kit (OCR y escáner de documentos), NFC NDEF y deep links.
- Seguridad: BD cifrada completa (SQLite3MultipleCiphers), llave en hardware + frase de recuperación de 16 palabras (Argon2id + AES-256-GCM), recuperación si cambia la huella, backups del sistema excluidos, capturas bloqueadas.
- Privacidad: el OCR corre en el teléfono, la foto pierde el EXIF y solo se guarda (cifrada) si el usuario quiere. Android sin permiso de Internet.
- Arquitectura por capas con cada hardware tras una interfaz y su fake: pruebas unitarias, de widget y golden sin teléfono.

**Probarlo**: descarga el APK `arm64-v8a` de la [última versión](https://github.com/danielyatacoblas/cofre/releases/latest/download/cofre-arm64-v8a.apk) (Android 9+ con bloqueo de pantalla). Para compilar: `flutter pub get`, `dart run build_runner build`, `flutter run`. Pruebas: `flutter test`.

**Estado (v0.1.0)**: Android compilado y probado en emulador (pruebas de integración 4/4, incluida una huella real). Pendientes: métricas en teléfono físico, build de iOS (requiere Mac) y publicación en Google Play. Detalle completo, diagrama, modelo de amenazas y checklist de tiendas en [README.md](README.md).
