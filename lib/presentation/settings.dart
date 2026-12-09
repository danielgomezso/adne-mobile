import 'package:flutter/material.dart';

import '../core/formatting.dart';
import '../core/localization.dart';
import '../data/app_state.dart';
import 'common.dart';

Future<void> openSettings(BuildContext context, AppState state) =>
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => SettingsScreen(state)),
    );

class SettingsScreen extends StatelessWidget {
  const SettingsScreen(this.state, {super.key});
  final AppState state;

  Future<void> _pickTime(BuildContext context, String key, int minute) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (time != null) {
      await state.updateSetting(key, (time.hour * 60 + time.minute).toString());
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final automatic = state.setting('automatic_theme') == '1';
      final darkStart = state.themeTime('dark_start', 1080);
      final lightStart = state.themeTime('light_start', 360);
      return Scaffold(
        appBar: AppBar(title: Text(tr('Settings'))),
        body: ScreenList(
          children: [
            Section(
              title: tr('Appearance'),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(state.setting('theme')),
                  initialValue: state.setting('theme') == 'dark'
                      ? 'dark'
                      : 'light',
                  decoration: InputDecoration(labelText: tr('Theme')),
                  items: [
                    DropdownMenuItem(
                      value: 'light',
                      child: Text(tr('Light theme')),
                    ),
                    DropdownMenuItem(
                      value: 'dark',
                      child: Text(tr('Dark theme')),
                    ),
                  ],
                  onChanged: state.busy
                      ? null
                      : (value) => state.updateSetting('theme', value!),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Switch theme on a schedule')),
                  value: automatic,
                  onChanged: state.busy
                      ? null
                      : (value) => state.updateSetting(
                          'automatic_theme',
                          value ? '1' : '0',
                        ),
                ),
                if (automatic)
                  for (final (key, label, minute) in [
                    ('dark_start', tr('Dark theme starts'), darkStart),
                    ('light_start', tr('Light theme starts'), lightStart),
                  ])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(label),
                      trailing: Text(minuteLabel(minute)),
                      onTap: state.busy
                          ? null
                          : () => _pickTime(context, key, minute),
                    ),
                if (automatic && darkStart == lightStart)
                  Text(tr('Choose different times to activate the schedule.')),
              ],
            ),
            Section(
              title: tr('Language'),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey(state.language),
                  initialValue: state.language,
                  decoration: InputDecoration(labelText: tr('App language')),
                  items: [
                    for (final entry in supportedLanguages.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: state.busy
                      ? null
                      : (value) => state.updateSetting('language', value!),
                ),
              ],
            ),
            Card(
              child: ExpansionTile(
                leading: const Icon(Icons.people_outline),
                title: Text(tr('Contributors')),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Daniel Gómez Solano'),
                    subtitle: Text(
                      tr(
                        'Owner and lead developer of the website and app. Business Informatics student at the University of Costa Rica.',
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: Text(tr('Portfolio')),
                    onTap: () => openLink(
                      context,
                      'https://danielgomezso.github.io/portafolio/',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: Text(tr('GitHub repository')),
                    onTap: () => openLink(
                      context,
                      'https://github.com/danielgomezso/adne-mobile',
                    ),
                  ),
                  Text(
                    tr(
                      'Thank you for supporting ADNE with a star ⭐ on GitHub!',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}
