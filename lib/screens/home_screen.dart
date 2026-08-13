import 'dart:io';
import 'package:flutter/material.dart';
import '../models/character.dart';
import '../services/storage_service.dart';
import 'character_sheet_screen.dart';
import 'create_character_screen.dart';
import 'monster_list_screen.dart';
import 'compendium_screen.dart';
import 'synergy_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = StorageService();
  List<Character> _characters = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final chars = await _storage.loadCharacters();
    setState(() {
      _characters = chars;
      _loading = false;
    });
  }

  Future<void> _createCharacter() async {
    final newChar = await Navigator.push<Character>(
      context,
      MaterialPageRoute(builder: (_) => const CreateCharacterScreen()),
    );

    if (newChar == null) return;

    setState(() => _characters.add(newChar));
    await _storage.saveCharacters(_characters);

    if (!mounted) return;
    _openCharacter(newChar);
  }

  Future<void> _openCharacter(Character c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CharacterSheetScreen(
          character: c,
          onChanged: () => _storage.saveCharacters(_characters),
        ),
      ),
    );
    setState(() {});
  }

  Future<void> _deleteCharacter(Character c) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar personaje'),
        content: Text('¿Seguro que quieres eliminar a ${c.name}?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (confirm == true) {
      setState(() => _characters.remove(c));
      await _storage.saveCharacters(_characters);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Soporte de Rol - Personajes'),
        actions: [
          IconButton(
            tooltip: 'Sinergias',
            icon: const Icon(Icons.hub_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SynergyScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Compendio',
            icon: const Icon(Icons.menu_book),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CompendiumScreen()),
            ),
          ),
          IconButton(
            tooltip: 'Bestiario',
            icon: const Icon(Icons.pets),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MonsterListScreen()),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _characters.isEmpty
              ? const Center(
                  child: Text('Aún no has creado ningún personaje.\nToca + para empezar.',
                      textAlign: TextAlign.center),
                )
              : ListView.builder(
                  itemCount: _characters.length,
                  itemBuilder: (ctx, i) {
                    final c = _characters[i];
                    return ListTile(
                      leading: CircleAvatar(
                        radius: 24,
                        backgroundImage: c.imagePath != null
                            ? FileImage(File(c.imagePath!))
                            : null,
                        child: c.imagePath == null
                            ? const Icon(Icons.person)
                            : null,
                      ),
                      title: Text(c.name),
                      subtitle: Text(
                          'Nivel ${c.level}${c.className != null ? " • ${c.className}" : ""}  •  HP ${c.currentHp}/${c.maxHp}'),
                      onTap: () => _openCharacter(c),
                      onLongPress: () => _deleteCharacter(c),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        onPressed: _createCharacter,
        child: const Icon(Icons.add),
      ),
    );
  }
}
