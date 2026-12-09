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
    final identity = TextEditingController(
      text: profile.string('identity_number'),
    );
    final grade = TextEditingController(
      text: numeric(profile.number('passing_grade')),
    );
    await editForm(
      context,
      title: 'Datos del estudiante',
      controllers: [name, studentNumber, email, identity, grade],
      fields: (_) => [
        FormFieldText(name, 'Nombre completo', required: true),
        FormFieldText(studentNumber, 'Carné universitario'),
        FormFieldText(
          email,
          'Correo electrónico',
          keyboard: TextInputType.emailAddress,
          validator: (value) =>
              value.isEmpty ||
                  RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value)
              ? null
              : 'Ingresa un correo válido.',
        ),
        FormFieldText(identity, 'Cédula (opcional)'),
        FormFieldText(
          grade,
          'Nota mínima de aprobación',
          keyboard: decimalKeyboard,
          validator: numberRange,
        ),
      ],
      save: () => state.save(
        () => state.store.write('student_profile', {
          'full_name': name.text.trim(),
          'student_number': studentNumber.text.trim(),
          'email': email.text.trim(),
          'identity_number': identity.text.trim(),
          'passing_grade': parseNumber(grade.text)!,
        }, id: 1),
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    final share = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exportar respaldo'),
        content: const Text(
          'El archivo JSON contiene tus datos personales y académicos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Guardar archivo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Compartir'),
          ),
        ],
      ),
    );
    if (share == null) return;
    await state.run(() async {
      final bytes = utf8.encode(await state.store.exportBackup());
      final name = 'ADNE-respaldo-${dayKey(DateTime.now())}.json';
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
    }, changed: false);
  }

  Future<void> _import(BuildContext context) async {
    if (!await confirm(
      context,
      'Importar respaldo',
      'El respaldo reemplazará los datos de este teléfono.',
      'Elegir archivo',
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
        throw const FormatException('No se pudo leer el archivo.');
      }
      await state.importFile(utf8.decode(bytes));
    }, changed: false);
  }

  @override
  Widget build(BuildContext context) {
    final profile = state.profile!;
    final enabled = !state.busy;
    final linkedEmail = state.setting('drive_email');
    return ScreenList(
      children: [
        Section(
          title: profile.string('full_name'),
          subtitle: 'Datos del estudiante',
          children: [
            if (profile.string('student_number').isNotEmpty)
              Text('Carné · ${profile.string('student_number')}'),
            if (profile.string('email').isNotEmpty)
              Text(profile.string('email')),
            if (profile.string('identity_number').isNotEmpty)
              Text('Cédula · ${profile.string('identity_number')}'),
            Text(
              'Nota mínima de aprobación · ${numeric(profile.number('passing_grade'))}/100',
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: enabled ? () => _edit(context, profile) : null,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar perfil'),
            ),
          ],
        ),
        Section(
          title: 'Respaldo y sincronización',
          subtitle: state.linked
              ? linkedEmail
              : 'Modo invitado · datos guardados en el teléfono',
          children: [
            if (!state.linked)
              FilledButton.icon(
                onPressed: enabled ? state.connect : null,
                icon: const Icon(Icons.cloud_outlined),
                label: const Text('Conectar cuenta de Google'),
              ),
            if (state.linked) ...[
              Text('Último respaldo · ${state.lastBackupLabel}'),
              if (state.setting('drive_conflict') == '1')
                const Text(
                  'Elige qué copia conservar antes de reanudar el respaldo automático.',
                ),
              if (state.drive.account == null)
                TextButton(
                  onPressed: enabled ? state.connect : null,
                  child: const Text('Volver a conectar Google'),
                ),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: !enabled
                        ? null
                        : () async {
                            if (state.setting('drive_conflict') == '1' &&
                                !await confirm(
                                  context,
                                  'Reemplazar respaldo de Drive',
                                  'Se subirá la copia de este teléfono.',
                                  'Sincronizar',
                                )) {
                              return;
                            }
                            await state.sync();
                          },
                    child: const Text('Sincronizar ahora'),
                  ),
                  OutlinedButton(
                    onPressed: !enabled
                        ? null
                        : () async {
                            if (await confirm(
                              context,
                              'Restaurar desde Drive',
                              'Se reemplazarán los datos de este teléfono.',
                              'Restaurar',
                            )) {
                              await state.restoreDrive();
                            }
                          },
                    child: const Text('Restaurar desde Drive'),
                  ),
                  TextButton(
                    onPressed: enabled
                        ? () => state.run(state.disconnect, changed: false)
                        : null,
                    child: const Text('Desvincular cuenta'),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: enabled ? () => _export(context) : null,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Exportar respaldo'),
                ),
                OutlinedButton.icon(
                  onPressed: enabled ? () => _import(context) : null,
                  icon: const Icon(Icons.download),
                  label: const Text('Importar respaldo'),
                ),
              ],
            ),
          ],
        ),
        Section(
          title: 'Pausa Activa',
          subtitle: '¿Estresado por las evaluaciones? Tómate un respiro',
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
              label: Text(state.muted ? 'Activar sonido' : 'Silenciar sonido'),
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
          title: 'Datos de la cuenta',
          children: [
            OutlinedButton.icon(
              onPressed: !enabled
                  ? null
                  : () async {
                      if (await confirm(
                        context,
                        'Reiniciar datos',
                        'Se borrarán el perfil y todos los datos académicos de este teléfono. Volverás a la bienvenida.',
                        'Borrar datos locales',
                      )) {
                        await state.run(state.reset, changed: false);
                      }
                    },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Reiniciar datos'),
            ),
          ],
        ),
      ],
    );
  }
}
