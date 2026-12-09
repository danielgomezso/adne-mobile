# ADNE Mobile

ADNE (Administrador de Notas de Estudiantes) is an offline Android app for tracking grades, organizing academic terms and planning a weekly schedule. Open the app, select **Let’s get started!**, and go straight to Home. Your profile and academic records live in SQLite on your device.

## Install on Android

1. Open [GitHub Releases](https://github.com/danielgomezso/adne-mobile/releases/latest) and download the `ADNE-v…-android.apk` release asset.
2. Open the APK on an Android 7.0 (API 24) or newer device. If Android prompts you, allow installation from the app that opened the file and continue.
3. Open ADNE, choose your language and appearance in **Settings**, and add your degree and academic term in **Studies**.

To transfer your data, choose **My profile → Export backup** on the original device. Save or share the JSON file, then use **Import backup** on the new device. Import replaces the current local dataset in a single transaction. Version 3 includes evaluation reminder times and notes. Version 1 and 2 backups remain supported. Older evaluations keep the 08:00 reminder default and start with blank notes. For older profiles, ADNE keeps the student ID when present and otherwise uses the national ID.

## What you can do

| Area | Features |
| --- | --- |
| Welcome and settings | Animated ADNE dinosaur and one onboarding action. Choose Spanish, English, Simplified Chinese or Portuguese. Select a light or dark theme, or schedule the dark interval across midnight. Settings also links to the developer’s portfolio and repository. |
| Home | Navigate the academic calendar, see Costa Rican holidays (including calculated Holy Thursday and Good Friday), term boundaries, today and scheduled evaluations. The legend and day details explain overlapping marks. The focus timer includes 25/5, 50/10 and 90/15 minute presets plus a custom plan with rounds. Start, pause, reset, take a break or extend it. A generated sound signals block completion. |
| Courses | Track weighted categories, evaluations, scores and passing requirements. Add optional notes and instructions and choose a local reminder time on the evaluation date. Android can delay delivery if exact alarm permission is disabled. The collapsible course history links to archived courses. |
| Studies | Manage degrees, study plans and academic terms. Save notes and links in the searchable, collapsible **Important documents** section. Open links, copy content, edit or delete individual records. Open an archived term here to review grades and save or share its PDF report. |
| Term closure | At the end of the term, Home offers a report and archiving. Archiving requires category weights totaling 100% for each course, at least one evaluation per category or the specified fixed count, and grades for every registered evaluation. The validation dialog lists outstanding work. |
| Schedule | Build a six-day schedule using UCR’s 50-minute class blocks. Share or save a PNG or share a PDF with the ADNE logo, student details, degree and grid. |
| My profile | Edit your name, combined student or national ID, email and passing grade. Import or export a portable JSON backup. Play Dino Runner, Tic-tac-toe or Connect Four in **Active break**. The sound control also applies to the focus timer. |

## Architecture

- `lib/presentation/` contains the Flutter screens, forms, calendar, timer, games and reports. The interface uses the ADNE palette, bundled Rubik and tabular figures.
- `lib/core/` holds the theme, local audio, formatting and four-language catalog.
- `lib/domain/` implements grading, Costa Rican holiday calculation, scheduled theme rules and board games.
- `lib/data/` coordinates app state, SQLite transactions, schema migrations, JSON backup and local evaluation notifications.

`database/schema.sql` is the SQLite v3 schema loaded by Flutter. Evaluations store the reminder time as minutes after local midnight in `reminder_minute` and optional instructions in `notes`. See the [ERD and data model](database/erd.md), [SVG diagram](database/erd.svg) and [PNG diagram](database/erd.png). The bilingual technical reports cover the architecture and feature workflows.

- [Technical documentation in English](docs/ADNE_Technical_Documentation_EN.pdf)
- [Technical documentation in Spanish](docs/ADNE_Documentacion_Tecnica_ES.pdf)

## Build from source

Use Flutter stable with Dart 3.10 or newer, an Android SDK configured for Flutter and JDK 17. Check your setup with `flutter doctor`.

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The APK is generated at `build/app/outputs/flutter-apk/app-release.apk`. Local builds use debug signing when production signing variables are absent. The release workflow runs for `v*` tags. It verifies the APK version and signing certificate before publishing. If the runner lacks the release signing key, attach the locally signed `ADNE-<tag>-android.apk` to a draft for that tag before pushing it.

## Author

Daniel Gómez Solano, owner and lead developer of ADNE and Business Informatics student at the University of Costa Rica. [Portfolio](https://danielgomezso.github.io/portafolio/)

If ADNE helps you, thank you for giving the repository a star ⭐. [ADNE Mobile on GitHub](https://github.com/danielgomezso/adne-mobile)
