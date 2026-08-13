import 'package:flutter/material.dart';
import '../models/ability.dart';
import '../models/character.dart';
import '../models/item.dart' show kElementTypes;

class AbilityTreeTab extends StatefulWidget {
  final Character character;
  final VoidCallback onChanged;

  const AbilityTreeTab({super.key, required this.character, required this.onChanged});

  @override
  State<AbilityTreeTab> createState() => _AbilityTreeTabState();
}

class _AbilityTreeTabState extends State<AbilityTreeTab> {
  Character get c => widget.character;
  bool _showTalents = false;

  void _save() {
    widget.onChanged();
    setState(() {});
  }

  Future<void> _addNode() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final dmgCtrl = TextEditingController(text: '0');
    final costCtrl = TextEditingController(text: '1');
    final manaCostCtrl = TextEditingController(text: '0');
    int tier = 1;
    String? prereqId;
    bool isTalent = _showTalents;
    String elementType = 'Neutral';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuevo nodo del árbol'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
                TextField(controller: dmgCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Daño base (0 si es pasiva)')),
                TextField(controller: manaCostCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Costo de Maná por uso en combate')),
                TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Costo en puntos de habilidad (para desbloquearla)')),
                DropdownButton<String>(
                  value: elementType,
                  isExpanded: true,
                  items: kElementTypes.map((t) => DropdownMenuItem(value: t, child: Text('Tipo: $t'))).toList(),
                  onChanged: (v) => setDialogState(() => elementType = v ?? 'Neutral'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Es un talento (zona de Talentos)'),
                  value: isTalent,
                  onChanged: (v) => setDialogState(() => isTalent = v),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Text('Nivel del árbol: '),
                    DropdownButton<int>(
                      value: tier,
                      items: [1, 2, 3, 4, 5].map((t) => DropdownMenuItem(value: t, child: Text('$t'))).toList(),
                      onChanged: (v) => setDialogState(() => tier = v ?? 1),
                    ),
                  ],
                ),
                if (c.abilities.isNotEmpty)
                  DropdownButton<String?>(
                    value: prereqId,
                    hint: const Text('Prerrequisito (opcional)'),
                    isExpanded: true,
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Ninguno (nodo raíz)')),
                      ...c.abilities.map((a) => DropdownMenuItem<String?>(value: a.id, child: Text(a.name))),
                    ],
                    onChanged: (v) => setDialogState(() => prereqId = v),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Crear')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      c.abilities.add(Ability(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        baseDamage: int.tryParse(dmgCtrl.text) ?? 0,
        manaCost: int.tryParse(manaCostCtrl.text) ?? 0,
        elementType: elementType,
        pointCost: int.tryParse(costCtrl.text) ?? 1,
        tier: tier,
        prerequisiteId: prereqId,
        unlocked: false,
        isTalent: isTalent,
      ));
      _save();
    }
  }

  bool _isAvailable(Ability a) {
    if (a.unlocked) return false;
    if (a.prerequisiteId == null) return true;
    final prereq = c.abilities.where((x) => x.id == a.prerequisiteId);
    return prereq.isNotEmpty && prereq.first.unlocked;
  }

  void _tryUnlock(Ability a) {
    if (!_isAvailable(a)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Primero debes desbloquear su prerrequisito.')),
      );
      return;
    }
    final unlocked = c.unlockAbility(a);
    if (!unlocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No tienes suficientes puntos de habilidad.')),
      );
      return;
    }
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final visibleAbilities = c.abilities.where((a) => a.isTalent == _showTalents).toList();
    final tiers = <int, List<Ability>>{};
    for (final a in visibleAbilities) {
      tiers.putIfAbsent(a.tier, () => []).add(a);
    }
    final sortedTiers = tiers.keys.toList()..sort();

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Text(
            'Puntos de habilidad disponibles: ${c.availableAbilityPoints}',
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Habilidades'), icon: Icon(Icons.auto_fix_high)),
              ButtonSegment(value: true, label: Text('Talentos'), icon: Icon(Icons.star_outline)),
            ],
            selected: {_showTalents},
            onSelectionChanged: (s) => setState(() => _showTalents = s.first),
          ),
        ),
        Expanded(
          child: visibleAbilities.isEmpty
              ? Center(
                  child: Text(
                    _showTalents
                        ? 'Aún no hay talentos.\nToca + para crear el primero.'
                        : 'Aún no hay nodos en el árbol.\nToca + para crear el primero.',
                    textAlign: TextAlign.center,
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: sortedTiers.map((tier) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Nivel $tier', style: Theme.of(context).textTheme.labelLarge),
                          const Divider(),
                          ...tiers[tier]!.map((a) {
                            final available = _isAvailable(a);
                            final locked = !a.unlocked && !available;
                            return Card(
                              color: a.unlocked
                                  ? Colors.green.withValues(alpha: 0.15)
                                  : (locked ? null : Colors.amber.withValues(alpha: 0.1)),
                              child: ListTile(
                                leading: Icon(
                                  a.unlocked ? Icons.check_circle : (locked ? Icons.lock : Icons.lock_open),
                                  color: a.unlocked ? Colors.green : (locked ? Colors.grey : Colors.amber),
                                ),
                                title: Text(a.name),
                                subtitle: Text('${a.description}\nCosto: ${a.pointCost} pto(s)${a.baseDamage > 0 ? " • ${a.baseDamage} dmg" : ""}'),
                                isThreeLine: true,
                                trailing: a.unlocked
                                    ? null
                                    : FilledButton(
                                        onPressed: locked ? null : () => _tryUnlock(a),
                                        child: const Text('Desbloquear'),
                                      ),
                                onLongPress: () {
                                  setState(() => c.abilities.remove(a));
                                  _save();
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: _addNode,
            icon: const Icon(Icons.add),
            label: const Text('Añadir nodo al árbol'),
          ),
        ),
      ],
    );
  }
}
