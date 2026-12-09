# ADNE para Android

ADNE (Administrador de Notas de Estudiantes) organiza carreras, ciclos lectivos, cursos, notas y horarios. Funciona sin conexión con SQLite. Puedes entrar como invitado, explorar una demostración o vincular Google Drive para respaldar los datos en tu propia cuenta.

- [Descargar ADNE v1.0.0 para Android](https://github.com/danielgomezso/adne-mobile/releases/download/v1.0.0/ADNE-v1.0.0-android.apk)
- [Versiones en GitHub Releases](https://github.com/danielgomezso/adne-mobile/releases)
- [Proyecto hermano para la web](https://github.com/danielgomezso/adne)
- [Documentación técnica en español](docs/ADNE_Documentacion_Tecnica_ES.pdf) · [Technical documentation in English](docs/ADNE_Technical_Documentation_EN.pdf)

## Instalar en Android

1. Descarga el APK de GitHub Releases en un dispositivo con Android 7.0 (API 24) o superior.
2. Abre el archivo descargado y autoriza la instalación desde esa fuente si Android te lo solicita.
3. Abre ADNE y elige **Entrar como invitado**, **Cargar Datos Demo** o **Continuar con Google** en una compilación que incluya la configuración OAuth.

Android requiere la misma firma para actualizar una instalación existente. Exporta el respaldo JSON antes de cambiar de un APK firmado para depuración a otro firmado con una llave distinta.

## Funcionalidades

- Bienvenida sin contraseña y perfil con nota mínima de aprobación configurable.
- Calendario por ciclo, recordatorios locales opcionales, reporte semestral e historial de solo lectura.
- Rubros con cantidad fija o abierta, conversiones de escalas y avance calculado en tiempo real.
- Carreras con enlace externo al plan de estudios y horario UCR exportable en PNG y PDF.
- Respaldo JSON portátil y copia privada en Google Drive con el permiso `drive.appdata`.
- Dino Runner, Gato y 4 en Raya con sonido sintetizado en el teléfono.

## Tecnología y arquitectura

Flutter 3.47.7, Dart, Material 3 y Rubik embebida. SQLite con `sqflite`, gráficos con `fl_chart`, reportes con `pdf` y `printing`, y notificaciones con `flutter_local_notifications`. Google Sign-In y Drive API v3 se usan al vincular Google. No se requiere servidor de ADNE.

| Ruta | Responsabilidad |
| --- | --- |
| `lib/core` | Tema y formato regional |
| `lib/domain` | Fórmulas de calificación y reglas de juego |
| `lib/data` | SQLite, estado, respaldo y recordatorios |
| `lib/presentation` | Dashboard, módulos académicos, perfil, horario y juegos |
| `database` | [Esquema SQL](database/schema.sql) y [diagrama ER](database/erd.md) |

## Ejecutar en local

Instala Flutter 3.47.7 y el SDK Android 36 con el NDK 28.2.13676358. Usa JDK 17 o un JDK compatible con el Gradle incluido. Conecta un dispositivo Android o abre un emulador.

```sh
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter run
flutter build apk --release
```

El APK se genera en `build/app/outputs/flutter-apk/app-release.apk`. Para regenerar el lanzador ejecuta `dart run flutter_launcher_icons`.

## Activar el respaldo en Google Drive

1. Crea un proyecto en Google Cloud, habilita Google Drive API y configura la pantalla de consentimiento. Agrega los correos de prueba si la aplicación OAuth está en modo de prueba.
2. Obtén la huella SHA-1 del certificado que **firma el APK que vas a instalar**. Ejecuta `./gradlew signingReport` desde `android` si el wrapper está disponible, o usa `apksigner verify --print-certs <apk>` del SDK Android. Registra cada certificado que vayas a usar.
3. Crea un cliente OAuth Android con paquete `com.danielgomezso.adne` y su SHA-1. Crea también un cliente OAuth de tipo web para el mismo proyecto.
4. Compila con `--dart-define=GOOGLE_SERVER_CLIENT_ID=CLIENT_ID_WEB`, o coloca un `google-services.json` con un cliente web válido en `android/app/`. El archivo está excluido de Git.
5. Prueba **Continuar con Google** o **Conectar cuenta de Google** en un teléfono autorizado. La sincronización usa el permiso `https://www.googleapis.com/auth/drive.appdata`.

Si al vincular desde Mi perfil ya existe un respaldo, el usuario puede restaurarlo o confirmar que quiere conservar la copia local en Drive. El respaldo automático se ejecuta tras cambios cuando Drive está disponible. **Importar respaldo** reemplaza los datos locales y solicita confirmación antes de elegir el archivo.

Referencias: [Configuración de Google Sign-In en Android](https://pub.dev/packages/google_sign_in_android) · [Carpeta privada de Drive](https://developers.google.com/workspace/drive/api/guides/appdata).

## Publicación

El workflow de GitHub Actions valida, compila y publica el APK al subir una etiqueta `v*`. También puede ejecutarse manualmente para una etiqueta existente. La firma de producción toma los secretos `KEYSTORE_BASE64`, `KEY_ALIAS`, `KEY_PASSWORD` y `STORE_PASSWORD`. Si `KEYSTORE_BASE64` está ausente, se usa la firma de depuración. Para OAuth en CI configura el secreto `GOOGLE_SERVICES_JSON` o la variable `GOOGLE_SERVER_CLIENT_ID`.

## Autoría

Daniel Gómez Solano, dueño y desarrollador principal. Estudiante de Informática Empresarial en la Universidad de Costa Rica. [Portafolio](https://danielgomezso.github.io/portafolio/).

¡Gracias por apoyar ADNE con una estrella ⭐ en GitHub!
