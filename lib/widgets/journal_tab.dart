import 'package:flutter/material.dart';
import '../models/character.dart';
import '../models/journal_entry.dart';

class JournalTab extends StatefulWidget {
  final Character character;
  final VoidCallback onChanged;

  const JournalTab({super.key, required this.character, required this.onChanged});

  @override
  State<JournalTab> createState() => _JournalTabState();
}

class _JournalTabState extends State<JournalTab> {
  Character get c => widget.character;

  void _save() {
    widget.onChanged();
    setState(() {});
  }

  Future<void> _editEntry({JournalEntry? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final contentCtrl = TextEditingController(text: existing?.content ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Nueva entrada' : 'Editar entrada'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Título')),
              const SizedBox(height: 8),
              TextField(
                controller: contentCtrl,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Qué pasó...', alignLabelWithHint: true),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      if (existing != null) {
        existing.title = titleCtrl.text.trim();
        existing.content = contentCtrl.text.trim();
      } else {
        c.journal.insert(
          0,
          JournalEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: titleCtrl.text.trim(),
            content: contentCtrl.text.trim(),
          ),
        );
      }
      _save();
    }
  }

  String _formatDate(DateTime d) {
    final months = ['ene','feb','mar','abr','may','jun','jul','ago','sep','oct','nov','dic'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: c.journal.isEmpty
              ? const Center(
                  child: Text('El diario está vacío.\nToca + para escribir tu primera entrada.',
                      textAlign: TextAlign.center))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: c.journal.length,
                  itemBuilder: (ctx, i) {
                    final e = c.journal[i];
                    return Card(
                      child: ListTile(
                        title: Text(e.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${_formatDate(e.date)}\n${e.content}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        isThreeLine: true,
                        onTap: () => _editEntry(existing: e),
                        onLongPress: () {
                          setState(() => c.journal.removeAt(i));
                          _save();
                        },
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => _editEntry(),
            icon: const Icon(Icons.add),
            label: const Text('Nueva entrada'),
          ),
        ),
      ],
    );
  }
}
