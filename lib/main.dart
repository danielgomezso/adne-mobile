import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'core/brand.dart';
import 'core/localization.dart';
import 'domain/theme_schedule.dart';
import 'data/app_state.dart';
import 'data/local_store.dart';
import 'presentation/academic/courses.dart';
import 'presentation/academic/dashboard.dart';
import 'presentation/academic/studies.dart';
import 'presentation/entry.dart';
import 'presentation/profile.dart';
import 'presentation/schedule/schedule.dart';
import 'presentation/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting();
  runApp(AdneApp(start: _open));
}

Future<AppState> _open() async {
  final state = AppState(await LocalStore.open());
  await state.load();
  return state;
}

class AdneApp extends StatefulWidget {
  const AdneApp({super.key, required this.start});
  final Future<AppState> Function() start;

  @override
  State<AdneApp> createState() => _AdneAppState();
}

class _AdneAppState extends State<AdneApp> {
  late Future<AppState> startup = widget.start();
  final lightTheme = brandTheme();
  final darkTheme = brandTheme(dark: true);
  Timer? _clock;
  int _minute = DateTime.now().hour * 60 + DateTime.now().minute;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      final now = DateTime.now();
      final minute = now.hour * 60 + now.minute;
      if (minute != _minute) setState(() => _minute = minute);
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Widget _app(AppState? state, Widget home) {
    final language = state?.language ?? 'es';
    Intl.defaultLocale = language;
    final now = DateTime.now();
    final dark =
        state != null &&
        isDarkAt(
          minute: now.hour * 60 + now.minute,
          darkStart: state.themeTime('dark_start', 1080),
          lightStart: state.themeTime('light_start', 360),
          automatic: state.setting('automatic_theme') == '1',
          manualDark: state.setting('theme') == 'dark',
        );
    return MaterialApp(
      title: 'ADNE',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      locale: Locale(language),
      supportedLocales: supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<AppState>(
    future: startup,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return _app(
          null,
          Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr("Could not open the local database.")),
                    FilledButton(
                      onPressed: () => setState(() => startup = widget.start()),
                      child: Text(tr("Try again")),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      if (!snapshot.hasData) {
        return _app(
          null,
          const Scaffold(body: Center(child: CircularProgressIndicator())),
        );
      }
      final state = snapshot.requireData;
      return ListenableBuilder(
        listenable: state,
        child: _Session(state: state),
        builder: (_, child) => _app(state, child!),
      );
    },
  );
}

class _Session extends StatefulWidget {
  const _Session({required this.state});
  final AppState state;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> {
  int selected = 0;
  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    state.addListener(_refresh);
    unawaited(state.refreshReminders());
  }

  void _refresh() {
    final notice = state.notice;
    state.notice = null;
    if (notice != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notice)));
    }
    setState(() {
      if (state.profile == null) selected = 0;
    });
  }

  @override
  void dispose() {
    state.removeListener(_refresh);
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    if (state.profile == null) return WelcomeScreen(state);
    final pages = [
      DashboardScreen(
        state,
        onStudies: () => setState(() => selected = 2),
        onCourses: () => setState(() => selected = 1),
      ),
      CoursesScreen(state),
      StudiesScreen(state),
      ScheduleScreen(state),
      ProfileScreen(state),
    ];
    final titles = [
      tr("Home"),
      tr("Courses"),
      tr("Studies"),
      tr("Schedule"),
      tr("My profile"),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[selected]),
        actions: [
          IconButton(
            tooltip: tr('Settings'),
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => openSettings(context, state),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: IndexedStack(index: selected, children: pages),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (index) => setState(() => selected = index),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: tr("Home"),
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: tr("Courses"),
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: tr("Studies"),
          ),
          NavigationDestination(
            icon: Icon(Icons.view_week_outlined),
            selectedIcon: Icon(Icons.view_week),
            label: tr("Schedule"),
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: tr("My profile"),
          ),
        ],
      ),
    );
  }
}
