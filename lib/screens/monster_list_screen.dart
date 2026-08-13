import 'dart:io';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/monster.dart';
import '../services/monster_service.dart';
import 'monster_edit_screen.dart';
import 'content_assistant_screen.dart';

class MonsterListScreen extends StatefulWidget {
  const MonsterListScreen({super.key});

  @override
  State<MonsterListScreen> createState() => _MonsterListScreenState();
}

class _MonsterListScreenState extends State<MonsterListScreen> {
  final _storage = MonsterService();
  final _uuid = const Uuid();
  List<Monster> _monsters = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await _storage.loadMonsters();
    setState(() {
      _monsters = list;
      _loading = false;
    });
  }

  Future<void> _openAssistant() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ContentAssistantScreen(
          onMonsterCreated: (monster) {
            setState(() => _monsters.add(monster));
            _storage.saveMonsters(_monsters);
          },
        ),
      ),
    );
    setState(() {});
  }

  Future<void> _createMonster() async {
    final nameCtrl = TextEditingController();
    MonsterCategory category = MonsterCategory.beast;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuevo monstruo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, autofocus: true, decoration: const InputDecoration(labelText: 'Nombre')),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: MonsterCategory.values.map((cat) {
                  final selected = category == cat;
                  return ChoiceChip(
                    avatar: Icon(cat.icon, size: 16),
                    label: Text(cat.label),
                    selected: selected,
                    onSelected: (_) => setDialogState(() => category = cat),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Crear')),
          ],
        ),
      ),
    );

    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final monster = Monster(id: _uuid.v4(), name: nameCtrl.text.trim(), category: category);
    setState(() => _monsters.add(monster));
    await _storage.saveMonsters(_monsters);

    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MonsterEditScreen(monster: monster, onChanged: () => _storage.saveMonsters(_monsters)),
      ),
    );
    setState(() {});
  }

  Future<void> _deleteMonster(Monster m) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar monstruo'),
        content: Text('¿Seguro que quieres eliminar a ${m.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirm == true) {
      setState(() => _monsters.remove(m));
      await _storage.saveMonsters(_monsters);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bestiario'),
        actions: [
          IconButton(
            tooltip: 'Asistente de Contenido (local)',
            icon: const Icon(Icons.smart_toy_outlined),
            onPressed: _openAssistant,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _monsters.isEmpty
              ? const Center(child: Text('Aún no has creado ningún monstruo.\nToca + para empezar.', textAlign: TextAlign.center))
              : ListView.builder(
                  itemCount: _monsters.length,
                  itemBuilder: (ctx, i) {
                    final m = _monsters[i];
                    return ListTile(
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundImage: m.imagePath != null ? FileImage(File(m.imagePath!)) : null,
                        child: m.imagePath == null ? Icon(m.category.icon) : null,
                      ),
                      title: Text(m.name),
                      subtitle: Text('${m.category.label} • Nivel ${m.level} • HP ${m.currentHp}/${m.maxHp}'),
                      onTap: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MonsterEditScreen(monster: m, onChanged: () => _storage.saveMonsters(_monsters)),
                          ),
                        );
                        setState(() {});
                      },
                      onLongPress: () => _deleteMonster(m),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(onPressed: _createMonster, child: const Icon(Icons.add)),
    );
  }
}
