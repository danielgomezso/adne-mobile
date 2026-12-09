import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/brand.dart';
import 'data/app_state.dart';
import 'data/local_store.dart';
import 'presentation/academic/courses.dart';
import 'presentation/academic/dashboard.dart';
import 'presentation/academic/studies.dart';
import 'presentation/entry.dart';
import 'presentation/profile.dart';
import 'presentation/schedule/schedule.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_CR');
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
  late final ThemeData theme = brandTheme();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ADNE',
    debugShowCheckedModeBanner: false,
    theme: theme,
    locale: const Locale('es', 'CR'),
    supportedLocales: const [Locale('es', 'CR'), Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: FutureBuilder<AppState>(
      future: startup,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('No se pudo abrir la base de datos local.'),
                    FilledButton(
                      onPressed: () => setState(() => startup = widget.start()),
                      child: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return _Session(state: snapshot.requireData);
      },
    ),
  );
}

class _Session extends StatefulWidget {
  const _Session({required this.state});
  final AppState state;

  @override
  State<_Session> createState() => _SessionState();
}

class _SessionState extends State<_Session> with WidgetsBindingObserver {
  int selected = 0;
  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    state.addListener(_refresh);
    unawaited(state.resumeDrive());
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
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) unawaited(state.resumeDrive());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    state.removeListener(_refresh);
    state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (state.profile == null) return WelcomeScreen(state);
    final pages = [
      DashboardScreen(state, onStudies: () => setState(() => selected = 2)),
      CoursesScreen(state),
      StudiesScreen(state),
      ScheduleScreen(state),
      ProfileScreen(state),
    ];
    const titles = ['Inicio', 'Cursos', 'Estudios', 'Horario', 'Mi perfil'];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[selected]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Image.asset(
              'assets/brand/adne-isotipo.png',
              width: 34,
              height: 34,
            ),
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
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book),
            label: 'Cursos',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Estudios',
          ),
          NavigationDestination(
            icon: Icon(Icons.view_week_outlined),
            selectedIcon: Icon(Icons.view_week),
            label: 'Horario',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Mi perfil',
          ),
        ],
      ),
    );
  }
}
