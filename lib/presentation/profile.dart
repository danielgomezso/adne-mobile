import '../core/localization.dart';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../core/formatting.dart';
import '../data/app_state.dart';
import '../data/local_store.dart';
import 'common.dart';
import 'games/games.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen(this.state, {super.key});
  final AppState state;

  Future<void> _edit(BuildContext context, RowData profile) async {
    final name = TextEditingController(text: profile.string('full_name'));
    final studentNumber = TextEditingController(
      text: profile.string('student_number'),
    );
    final email = TextEditingController(text: profile.string('email'));
    final grade = TextEditingController(
      text: numeric(profile.number('passing_grade')),
    );
    await editForm(
      context,
      title: tr("Student details"),
      controllers: [name, studentNumber, email, grade],
      fields: (_) => [
        FormFieldText(name, tr("Full name"), required: true),
        FormFieldText(studentNumber, tr("Student ID / National ID")),
        FormFieldText(
          email,
          tr("Email"),
          keyboard: TextInputType.emailAddress,
          validator: (value) =>
              value.isEmpty ||
                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)
              ? null
              : tr("Enter a valid email address."),
        ),
        FormFieldText(
          grade,
          tr("Minimum passing grade"),
          keyboard: decimalKeyboard,
          validator: numberRange,
        ),
      ],
      save: () => state.save(
        () => state.store.write('student_profile', {
          'full_name': name.text.trim(),
          'student_number': studentNumber.text.trim(),
          'email': email.text.trim(),
          'passing_grade': parseNumber(grade.text)!,
        }, id: 1),
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    final share = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr("Export backup")),
        content: Text(
          tr("The JSON file contains your personal and academic data."),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr("Save file")),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr("Share")),
          ),
        ],
      ),
    );
    if (share == null) return;
    await state.run(() async {
      final bytes = utf8.encode(await state.store.exportBackup());
      final name = 'ADNE-backup-${dayKey(DateTime.now())}.json';
      if (share) {
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(bytes, mimeType: 'application/json', name: name),
            ],
            fileNameOverrides: [name],
          ),
        );
      } else {
        await FilePicker.platform.saveFile(
          fileName: name,
          bytes: bytes,
          type: FileType.custom,
          allowedExtensions: ['json'],
        );
      }
    });
  }

  Future<void> _import(BuildContext context) async {
    if (!await confirm(
      context,
      tr("Import backup"),
      tr("The backup will replace the data on this phone."),
      tr("Choose file"),
    )) {
      return;
    }
    await state.run(() async {
      final files = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );
      if (files == null) return;
      final bytes = files.files.single.bytes;
      if (bytes == null) {
        throw FormatException(tr("Could not read the file."));
      }
      await state.importFile(utf8.decode(bytes));
    });
  }

  @override
  Widget build(BuildContext context) {
    final profile = state.profile!;
    final enabled = !state.busy;
    return ScreenList(
      children: [
        Section(
          title: profile.string('full_name'),
          subtitle: tr("Student details"),
          children: [
            if (profile.string('student_number').isNotEmpty)
              Text(
                tr("Student ID / National ID · {0}", [
                  profile.string('student_number'),
                ]),
              ),
            if (profile.string('email').isNotEmpty)
              Text(profile.string('email')),
            Text(
              tr("Minimum passing grade · {0}/100", [
                numeric(profile.number('passing_grade')),
              ]),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: enabled ? () => _edit(context, profile) : null,
              icon: const Icon(Icons.edit_outlined),
              label: Text(tr("Edit profile")),
            ),
          ],
        ),
        Section(
          title: tr("Local backup"),
          children: [
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: enabled ? () => _export(context) : null,
                  icon: const Icon(Icons.upload_file),
                  label: Text(tr("Export backup")),
                ),
                OutlinedButton.icon(
                  onPressed: enabled ? () => _import(context) : null,
                  icon: const Icon(Icons.download),
                  label: Text(tr("Import backup")),
                ),
              ],
            ),
          ],
        ),
        Section(
          title: tr("Active break"),
          subtitle: tr("Stressed about evaluations? Take a breather."),
          children: [
            OutlinedButton.icon(
              onPressed: enabled
                  ? () => state.run(
                      () => state.store.setSetting(
                        'sound_muted',
                        state.muted ? '0' : '1',
                      ),
                    )
                  : null,
              icon: Icon(state.muted ? Icons.volume_off : Icons.volume_up),
              label: Text(state.muted ? tr("Unmute") : tr("Mute")),
            ),
            for (final game in GameKind.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(game.icon),
                title: Text(game.label),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(builder: (_) => GameScreen(game, state)),
                ),
              ),
          ],
        ),
        Section(
          title: tr("Local data"),
          children: [
            OutlinedButton.icon(
              onPressed: !enabled
                  ? null
                  : () async {
                      if (await confirm(
                        context,
                        tr("Reset data"),
                        tr(
                          "Your profile and all academic data on this phone will be erased. You will return to the welcome screen.",
                        ),
                        tr("Erase local data"),
                      )) {
                        await state.run(state.reset);
                      }
                    },
              icon: const Icon(Icons.delete_outline),
              label: Text(tr("Reset data")),
            ),
          ],
        ),
      ],
    );
  }
}
