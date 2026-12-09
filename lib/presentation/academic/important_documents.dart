import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatting.dart';
import '../../core/localization.dart';
import '../../data/app_state.dart';
import '../../data/local_store.dart';
import '../common.dart';

String _typeLabel(String type) => tr(switch (type) {
  'web' => 'Web link',
  'note' => 'Text / Note',
  'study_plan' => 'Study plan',
  'regulation' => 'Procedure / Regulation',
  _ => 'Other',
});

const _types = ['web', 'note', 'study_plan', 'regulation', 'other'];

class ImportantDocuments extends StatefulWidget {
  const ImportantDocuments(this.state, {super.key});
  final AppState state;

  @override
  State<ImportantDocuments> createState() => _ImportantDocumentsState();
}

class _ImportantDocumentsState extends State<ImportantDocuments> {
  String query = '';

  Future<void> _edit([RowData? document]) async {
    final title = TextEditingController(text: document?.string('title'));
    final content = TextEditingController(text: document?.string('content'));
    var type = document?.string('type') ?? 'web';
    await editForm(
      context,
      title: document == null ? tr('New document') : tr('Edit document'),
      controllers: [title, content],
      fields: (_) => [
        Text(
          tr(
            'Add texts or links you consider important for your degree or enrollment.',
          ),
        ),
        const SizedBox(height: 16),
        FormFieldText(title, tr('Title'), required: true),
        DropdownButtonFormField<String>(
          initialValue: type,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('Document type')),
          items: [
            for (final value in _types)
              DropdownMenuItem(
                value: value,
                child: Text(_typeLabel(value), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => type = value!,
        ),
        const SizedBox(height: 12),
        FormFieldText(content, tr('Content'), minLines: 2, maxLines: 4),
      ],
      save: () => widget.state.save(
        () => widget.state.store.write('important_documents', {
          'title': title.text.trim(),
          'content': content.text.trim(),
          'type': type,
        }, id: document?.id),
      ),
    );
  }

  Future<void> _remove(RowData document) async {
    if (await confirm(
      context,
      tr('Delete document'),
      document.string('title'),
      tr('Delete'),
    )) {
      await widget.state.run(
        () => widget.state.store.remove('important_documents', document.id),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final documents = widget.state
        .rows('important_documents')
        .where(
          (row) => [
            row.string('title'),
            row.string('content'),
            _typeLabel(row.string('type')),
          ].any((value) => value.toLowerCase().contains(query)),
        );
    return Card(
      child: ExpansionTile(
        maintainState: true,
        title: Text(
          tr('Important documents'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        leading: const Icon(Icons.folder_outlined),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilledButton.icon(
            onPressed: widget.state.busy ? null : () => _edit(),
            icon: const Icon(Icons.add),
            label: Text(tr('New document')),
          ),
          const SizedBox(height: 12),
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: tr('Search documents'),
            ),
            onChanged: (value) =>
                setState(() => query = value.trim().toLowerCase()),
          ),
          if (documents.isEmpty)
            EmptyMessage(
              Icons.description_outlined,
              tr('No matching documents.'),
            ),
          for (final row in documents) _documentCard(row),
        ],
      ),
    );
  }

  Widget _documentCard(RowData row) {
    final content = row.string('content');
    final links = RegExp(r'https?://[^\s<>]+', caseSensitive: false)
        .allMatches(content)
        .map((match) => match[0]!.replaceFirst(RegExp(r'[.,;!?]+$'), ''))
        .where(isWebUrl)
        .toSet();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row.string('title'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(_typeLabel(row.string('type'))),
            if (content.isNotEmpty) SelectableText(content),
            Wrap(
              children: [
                for (final link in links)
                  IconButton(
                    tooltip: tr('Open link: {0}', [link]),
                    onPressed: () => openLink(context, link),
                    icon: const Icon(Icons.open_in_new),
                  ),
                if (content.isNotEmpty)
                  IconButton(
                    tooltip: tr('Copy text'),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: content));
                      if (mounted) widget.state.show(tr('Text copied.'));
                    },
                    icon: const Icon(Icons.copy),
                  ),
                IconButton(
                  tooltip: tr('Edit document'),
                  onPressed: widget.state.busy ? null : () => _edit(row),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: tr('Delete document'),
                  onPressed: widget.state.busy ? null : () => _remove(row),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
