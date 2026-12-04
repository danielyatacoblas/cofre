# LinkedIn post: Cofre v0.1.0

Daniel publishes this post by hand. Attach `docs/demo.mp4` (or `docs/showcase.png`) and put the links in the first comment if LinkedIn reduces reach for posts with links.

## Español

¿Y si tu app de gastos no supiera nada de ti?

Publiqué **Cofre**, una libreta de gastos para Android que nunca sale de tu teléfono:

🔒 Base de datos cifrada completa; la llave vive en el Keystore y solo la libera tu huella, tu rostro o tu PIN.
🧾 Escaneas un recibo y el gasto se llena solo. El OCR corre en el equipo; la foto no va a ninguna nube.
📲 Una etiqueta NFC propia registra tu café de cada día con un toque.
🚫 Sin cuenta, sin banco conectado y sin permiso de Internet.

Lo construí en Flutter con arquitectura por capas: cada pieza de hardware detrás de una interfaz, pruebas unitarias, de widget y golden, CI en GitHub Actions y pruebas de integración en emulador, incluida una huella real.

Lo que más me enseñó: las pruebas en el build de release encontraron un fallo que solo aparecía ahí (R8 eliminaba clases de ML Kit). Sin esa prueba, el OCR habría fallado en el teléfono de los usuarios.

Código, video y APK: https://github.com/danielyatacoblas/cofre

¿Usarías una app de finanzas que no tiene acceso a Internet? Te leo.

#Flutter #Dart #Privacidad #Fintech #DesarrolloMovil #OpenSource

## English

What if your expense app knew nothing about you?

I just released **Cofre**, an Android expense notebook that never leaves your phone:

🔒 The whole database is encrypted; the key lives in the Keystore and only your fingerprint, face or PIN releases it.
🧾 Snap a receipt and the expense fills itself in. OCR runs on the device; the photo never goes to a cloud.
📲 Your own NFC tag logs your daily coffee with one tap.
🚫 No account, no bank connection and no internet permission.

Built with Flutter and a layered architecture: every piece of hardware behind an interface, unit, widget and golden tests, CI on GitHub Actions and integration tests on an emulator, including a real fingerprint.

The biggest lesson: testing the release build caught a bug that only existed there (R8 stripped ML Kit classes). Without that test, OCR would have crashed on users' phones.

Code, video and APK: https://github.com/danielyatacoblas/cofre

Would you use a finance app with no internet access? I'd like to hear why or why not.

#Flutter #Dart #Privacy #Fintech #MobileDev #OpenSource
