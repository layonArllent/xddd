import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/character.dart';
import '../models/character_class.dart';
import '../models/race.dart';
import '../models/ability.dart';
import '../services/class_service.dart';
import '../services/race_service.dart';

const Map<String, String> kStatLabels = {
  'strength': 'Fuerza',
  'dexterity': 'Destreza',
  'constitution': 'Constitución',
  'intelligence': 'Inteligencia',
  'wisdom': 'Sabiduría',
  'charisma': 'Carisma',
  'speed': 'Velocidad',
};

class CreateCharacterScreen extends StatefulWidget {
  const CreateCharacterScreen({super.key});

  @override
  State<CreateCharacterScreen> createState() => _CreateCharacterScreenState();
}

class _CreateCharacterScreenState extends State<CreateCharacterScreen> {
  final _uuid = const Uuid();
  final _classService = ClassService();
  final _raceService = RaceService();
  final _nameCtrl = TextEditingController();
  List<CharacterClass> _customClasses = [];
  List<Race> _customRaces = [];
  CharacterClass? _selectedClass;
  Race? _selectedRace;
  Ability? _selectedTrait; // Rasgo racial elegido (sistema racial principal)
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final classes = await _classService.loadCustomClasses();
    final races = await _raceService.loadCustomRaces();
    setState(() {
      _customClasses = classes;
      _customRaces = races;
      _loading = false;
    });
  }

  // --- Crear clase personalizada (estadísticas iniciales + puntos libres) ---
  Future<void> _createCustomClass() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final freePointsCtrl = TextEditingController(text: '0');
    final perLevelCtrl = TextEditingController(text: '3');
    final statCtrls = {for (final k in kStatLabels.keys) k: TextEditingController(text: '10')};

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva clase'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre de la clase')),
              TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
              const SizedBox(height: 10),
              Text('Estadísticas iniciales', style: Theme.of(context).textTheme.labelLarge),
              ...kStatLabels.entries.map((e) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(child: Text(e.value)),
                        SizedBox(
                          width: 70,
                          child: TextField(controller: statCtrls[e.key], keyboardType: TextInputType.number, textAlign: TextAlign.center),
                        ),
                      ],
                    ),
                  )),
              const SizedBox(height: 10),
              TextField(
                controller: freePointsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Puntos de atributo libres al crear el personaje'),
              ),
              TextField(
                controller: perLevelCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Puntos de atributo que otorga por nivel'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Crear clase')),
        ],
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final newClass = CharacterClass(
        id: _uuid.v4(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        initialStats: {for (final e in statCtrls.entries) e.key: int.tryParse(e.value.text) ?? 10},
        freeStatPoints: int.tryParse(freePointsCtrl.text) ?? 0,
        statPointsPerLevel: int.tryParse(perLevelCtrl.text) ?? 3,
        isCustom: true,
      );
      _customClasses.add(newClass);
      await _classService.saveCustomClasses(_customClasses);
      setState(() => _selectedClass = newClass);
    }
  }

  // --- Crear raza personalizada (bonos, nivel inicial, HP/Maná, habilidades/talentos) ---
  Future<void> _createCustomRace() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final levelCtrl = TextEditingController(text: '1');
    final hpCtrl = TextEditingController(text: '0');
    final manaCtrl = TextEditingController(text: '0');
    final statCtrls = {for (final k in kStatLabels.keys) k: TextEditingController(text: '0')};
    final abilities = <Ability>[];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nueva raza'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre de la raza')),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
                const SizedBox(height: 10),
                Text('Bonos de atributo', style: Theme.of(context).textTheme.labelLarge),
                ...kStatLabels.entries.map((e) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(child: Text(e.value)),
                          SizedBox(
                            width: 70,
                            child: TextField(
                              controller: statCtrls[e.key],
                              keyboardType: const TextInputType.numberWithOptions(signed: true),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    )),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: TextField(controller: levelCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nivel inicial'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: hpCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bono HP'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: manaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Bono Maná'))),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Habilidades / talentos otorgados', style: Theme.of(context).textTheme.labelLarge),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () async {
                        final aNameCtrl = TextEditingController();
                        final aDescCtrl = TextEditingController();
                        bool isTalent = false;
                        final added = await showDialog<bool>(
                          context: context,
                          builder: (ctx2) => StatefulBuilder(
                            builder: (ctx2, setInner) => AlertDialog(
                              title: const Text('Nueva habilidad/talento de raza'),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TextField(controller: aNameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                                  TextField(controller: aDescCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
                                  SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text('Es un talento'),
                                    value: isTalent,
                                    onChanged: (v) => setInner(() => isTalent = v),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx2, false), child: const Text('Cancelar')),
                                FilledButton(onPressed: () => Navigator.pop(ctx2, true), child: const Text('Añadir')),
                              ],
                            ),
                          ),
                        );
                        if (added == true && aNameCtrl.text.trim().isNotEmpty) {
                          setDialogState(() => abilities.add(Ability(
                                id: _uuid.v4(),
                                name: aNameCtrl.text.trim(),
                                description: aDescCtrl.text.trim(),
                                unlocked: true,
                                isTalent: isTalent,
                              )));
                        }
                      },
                    ),
                  ],
                ),
                ...abilities.map((a) => ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(a.name),
                      subtitle: Text(a.isTalent ? 'Talento' : 'Habilidad'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setDialogState(() => abilities.remove(a)),
                      ),
                    )),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Crear raza')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final newRace = Race(
        id: _uuid.v4(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        statBonuses: {
          for (final e in statCtrls.entries)
            if ((int.tryParse(e.value.text) ?? 0) != 0) e.key: int.tryParse(e.value.text) ?? 0,
        },
        startingLevel: int.tryParse(levelCtrl.text) ?? 1,
        hpBonus: int.tryParse(hpCtrl.text) ?? 0,
        manaBonus: int.tryParse(manaCtrl.text) ?? 0,
        grantedAbilities: abilities,
        isCustom: true,
      );
      _customRaces.add(newRace);
      await _raceService.saveCustomRaces(_customRaces);
      setState(() => _selectedRace = newRace);
    }
  }

  Character _buildCharacter() {
    // 1. Base de atributos: usa los valores iniciales de la clase si están
    //    definidos, si no parte de 10 + su modificador simple.
    final stats = Stats();
    if (_selectedClass != null) {
      for (final key in kStatLabels.keys) {
        final initial = _selectedClass!.initialStats[key];
        final modifier = _selectedClass!.statModifiers[key] ?? 0;
        final value = initial ?? (10 + modifier);
        _setStat(stats, key, value);
      }
    }
    // 2. Bonos de raza se suman encima.
    if (_selectedRace != null) {
      _selectedRace!.statBonuses.forEach((key, value) {
        _setStat(stats, key, _getStat(stats, key) + value);
      });
    }

    final level = _selectedRace?.startingLevel ?? 1;
    final baseHp = 20 + (_selectedRace?.hpBonus ?? 0);
    final baseMana = 10 + (_selectedRace?.manaBonus ?? 0);
    var freePoints = _selectedClass?.freeStatPoints ?? 0;
    final abilities = (_selectedRace?.grantedAbilities ?? []).map((a) => a.copyWith(id: _uuid.v4())).toList();

    // 3. Rasgo racial elegido (sistema de 15 puntos raciales): se desbloquea
    //    directamente, y si costó menos que el presupuesto de la raza, el
    //    sobrante se suma como puntos libres de atributo.
    if (_selectedRace != null && _selectedTrait != null) {
      abilities.add(_selectedTrait!.copyWith(id: _uuid.v4(), unlocked: true));
      freePoints += (_selectedRace!.traitPointBudget - _selectedTrait!.pointCost).clamp(0, 999);
    }

    return Character(
      id: _uuid.v4(),
      name: _nameCtrl.text.trim(),
      className: _selectedClass?.name,
      level: level < 1 ? 1 : level,
      baseHp: baseHp,
      baseMana: baseMana,
      stats: stats,
      abilities: abilities,
      availableStatPoints: freePoints,
      statPointsPerLevel: _selectedClass?.statPointsPerLevel ?? 3,
    );
  }

  void _setStat(Stats s, String key, int value) {
    switch (key) {
      case 'strength': s.strength = value; break;
      case 'dexterity': s.dexterity = value; break;
      case 'constitution': s.constitution = value; break;
      case 'intelligence': s.intelligence = value; break;
      case 'wisdom': s.wisdom = value; break;
      case 'charisma': s.charisma = value; break;
      case 'speed': s.speed = value; break;
    }
  }

  int _getStat(Stats s, String key) {
    switch (key) {
      case 'strength': return s.strength;
      case 'dexterity': return s.dexterity;
      case 'constitution': return s.constitution;
      case 'intelligence': return s.intelligence;
      case 'wisdom': return s.wisdom;
      case 'charisma': return s.charisma;
      case 'speed': return s.speed;
    }
    return 10;
  }

  Widget _classCard(CharacterClass cls) {
    final selected = _selectedClass?.id == cls.id;
    final summary = cls.initialStats.isNotEmpty
        ? cls.initialStats.entries.map((e) => '${_shortLabel(e.key)} ${e.value}').join(' · ')
        : (cls.description.isEmpty ? 'Sin bonos definidos' : cls.description);
    return Card(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: Icon(cls.isCustom ? Icons.auto_awesome : Icons.shield_moon,
            color: selected ? Theme.of(context).colorScheme.onPrimaryContainer : null),
        title: Text(cls.name),
        subtitle: Text('$summary${cls.freeStatPoints > 0 ? " • +${cls.freeStatPoints} ptos. libres" : ""}'),
        trailing: selected ? const Icon(Icons.check_circle) : null,
        onTap: () => setState(() => _selectedClass = selected ? null : cls),
      ),
    );
  }

  Widget _raceCard(Race race) {
    final selected = _selectedRace?.id == race.id;
    final bonusSummary = race.statBonuses.entries.map((e) => '${_shortLabel(e.key)} ${e.value >= 0 ? "+" : ""}${e.value}').join(' · ');
    return Card(
      color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      child: ListTile(
        leading: Icon(race.isCustom ? Icons.auto_awesome : Icons.diversity_3,
            color: selected ? Theme.of(context).colorScheme.onPrimaryContainer : null),
        title: Text(race.name),
        subtitle: Text(bonusSummary.isEmpty ? (race.description.isEmpty ? 'Sin bonos' : race.description) : bonusSummary),
        trailing: selected ? const Icon(Icons.check_circle) : null,
        onTap: () => setState(() {
          _selectedRace = selected ? null : race;
          _selectedTrait = null; // cambiar de raza obliga a re-elegir el Rasgo
        }),
      ),
    );
  }

  String _shortLabel(String key) {
    const labels = {
      'strength': 'FUE', 'dexterity': 'DES', 'constitution': 'RES',
      'intelligence': 'INT', 'wisdom': 'SAB', 'charisma': 'CAR', 'speed': 'VEL',
    };
    return labels[key] ?? key;
  }

  // Selector del Rasgo racial (sistema de 15 puntos raciales: 12 ya están en
  // statBonuses, quedan 3 para elegir uno de los 3 Rasgos de la raza). Si el
  // Rasgo cuesta menos de 3, el sobrante se convierte en puntos libres.
  Widget _traitPicker(Race race) {
    if (race.traits.isEmpty) return const SizedBox.shrink();
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Elige un Rasgo de ${race.name} (${race.traitPointBudget} ptos. raciales)',
                style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            ...race.traits.map((t) {
              final selected = _selectedTrait?.id == t.id;
              final leftover = race.traitPointBudget - t.pointCost;
              return RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: t.id,
                groupValue: _selectedTrait?.id,
                title: Text('${t.name}  ·  ${t.pointCost} pto(s)${leftover > 0 ? " (+$leftover libre(s))" : ""}'),
                subtitle: Text(t.description, style: const TextStyle(fontSize: 12)),
                onChanged: (_) => setState(() => _selectedTrait = selected ? null : t),
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo personaje')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: _nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nombre del personaje'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 20),
                Text('Elige una raza (opcional)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ...kPredefinedRaces.map(_raceCard),
                if (_customRaces.isNotEmpty) ...[
                  const Divider(),
                  Text('Tus razas', style: Theme.of(context).textTheme.labelLarge),
                  ..._customRaces.map(_raceCard),
                ],
                if (_selectedRace != null) ...[
                  const SizedBox(height: 8),
                  _traitPicker(_selectedRace!),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _createCustomRace, icon: const Icon(Icons.add), label: const Text('Crear nueva raza')),

                const SizedBox(height: 24),
                Text('Elige una clase (opcional)', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ...kPredefinedClasses.map(_classCard),
                if (_customClasses.isNotEmpty) ...[
                  const Divider(),
                  Text('Tus clases', style: Theme.of(context).textTheme.labelLarge),
                  ..._customClasses.map(_classCard),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _createCustomClass, icon: const Icon(Icons.add), label: const Text('Crear nueva clase')),

                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _nameCtrl.text.trim().isEmpty ? null : () => Navigator.pop(context, _buildCharacter()),
                  child: const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Crear personaje')),
                ),
              ],
            ),
    );
  }
}
