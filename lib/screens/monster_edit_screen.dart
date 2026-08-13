import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../models/monster.dart';
import '../models/ability.dart';
import '../models/item.dart';
import '../models/character.dart' show attributeModifier;

class MonsterEditScreen extends StatefulWidget {
  final Monster monster;
  final VoidCallback onChanged;

  const MonsterEditScreen({super.key, required this.monster, required this.onChanged});

  @override
  State<MonsterEditScreen> createState() => _MonsterEditScreenState();
}

class _MonsterEditScreenState extends State<MonsterEditScreen> with SingleTickerProviderStateMixin {
  final _uuid = const Uuid();
  late TabController _tabController;
  // Se crea una sola vez (no en build) para no perder el cursor/foco ni el
  // texto sin confirmar cada vez que otra edición en esta pantalla llama a
  // _save() y reconstruye el widget.
  late final TextEditingController _descriptionCtrl;
  Monster get m => widget.monster;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _descriptionCtrl = TextEditingController(text: m.description);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  void _save() {
    widget.onChanged();
    setState(() {});
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      m.imagePath = picked.path;
      _save();
    }
  }

  Future<void> _editNumberField(String label, int current, void Function(int) onSet) async {
    final controller = TextEditingController(text: current.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Editar $label'),
        content: TextField(controller: controller, keyboardType: TextInputType.number, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)), child: const Text('Guardar')),
        ],
      ),
    );
    if (result != null) {
      onSet(result);
      _save();
    }
  }

  Future<void> _addAbility() async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final dmgCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva habilidad'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
            TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Descripción')),
            TextField(controller: dmgCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Daño (0 si es pasiva)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      m.abilities.add(Ability(
        id: _uuid.v4(),
        name: nameCtrl.text.trim(),
        description: descCtrl.text.trim(),
        baseDamage: int.tryParse(dmgCtrl.text) ?? 0,
        unlocked: true,
      ));
      _save();
    }
  }

  Future<void> _addDrop() async {
    final nameCtrl = TextEditingController();
    final damageCtrl = TextEditingController(text: '0');
    final levelReqCtrl = TextEditingController(text: '0');
    final durabilityCtrl = TextEditingController(text: '0');
    final statBonusAmountCtrl = TextEditingController(text: '0');
    final recoveryPercentCtrl = TextEditingController(text: '20');
    final recoveryFixedCtrl = TextEditingController(text: '0');
    String statBonusStat = 'strength';
    ItemCategory category = ItemCategory.misc;
    String quality = 'Común';
    RecoveryStat recoveryStat = RecoveryStat.hp;
    bool randomizeOnLoot = true;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuevo drop posible'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre del objeto')),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ItemCategory.values.map((cat) {
                    return ChoiceChip(
                      avatar: Icon(cat.icon, size: 16),
                      label: Text(cat.label),
                      selected: category == cat,
                      onSelected: (_) => setDialogState(() => category = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                DropdownButton<String>(
                  value: quality,
                  isExpanded: true,
                  items: QualityTable.tiers.map((q) => DropdownMenuItem(value: q, child: Text(q))).toList(),
                  onChanged: (v) => setDialogState(() => quality = v ?? 'Común'),
                ),
                if (category == ItemCategory.weapon || category == ItemCategory.armor) ...[
                  const Divider(),
                  Text(category == ItemCategory.weapon ? 'Detalles del arma' : 'Detalles de la armadura', style: Theme.of(context).textTheme.titleSmall),
                  TextField(
                    controller: damageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: category == ItemCategory.weapon ? 'Daño base' : 'Defensa base'),
                  ),
                  TextField(controller: levelReqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nivel mínimo requerido')),
                  TextField(controller: durabilityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durabilidad máxima')),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButton<String>(
                          value: statBonusStat,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(value: 'strength', child: Text('Fuerza')),
                            DropdownMenuItem(value: 'dexterity', child: Text('Destreza')),
                            DropdownMenuItem(value: 'constitution', child: Text('Constitución')),
                            DropdownMenuItem(value: 'intelligence', child: Text('Inteligencia')),
                            DropdownMenuItem(value: 'wisdom', child: Text('Sabiduría')),
                            DropdownMenuItem(value: 'charisma', child: Text('Carisma')),
                          ],
                          onChanged: (v) => setDialogState(() => statBonusStat = v ?? 'strength'),
                        ),
                      ),
                      SizedBox(width: 70, child: TextField(controller: statBonusAmountCtrl, keyboardType: TextInputType.number, textAlign: TextAlign.center)),
                    ],
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Aumentar estadísticas al azar al conseguirlo'),
                    subtitle: const Text('Cada vez que un jugador lo obtenga, sus bonos varían según la calidad'),
                    value: randomizeOnLoot,
                    onChanged: (v) => setDialogState(() => randomizeOnLoot = v),
                  ),
                ],
                if (category == ItemCategory.potion || category == ItemCategory.food) ...[
                  const Divider(),
                  Text('Efecto del consumible', style: Theme.of(context).textTheme.titleSmall),
                  Row(
                    children: [
                      const Text('Recupera: '),
                      DropdownButton<RecoveryStat>(
                        value: recoveryStat,
                        items: const [
                          DropdownMenuItem(value: RecoveryStat.hp, child: Text('HP')),
                          DropdownMenuItem(value: RecoveryStat.mana, child: Text('Maná')),
                          DropdownMenuItem(value: RecoveryStat.stamina, child: Text('Energía')),
                        ],
                        onChanged: (v) => setDialogState(() => recoveryStat = v ?? RecoveryStat.hp),
                      ),
                    ],
                  ),
                  TextField(controller: recoveryPercentCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '% que recupera (0 si usas cantidad fija)')),
                  TextField(controller: recoveryFixedCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cantidad fija que recupera (0 si usas %)')),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Añadir')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final isGear = category == ItemCategory.weapon || category == ItemCategory.armor;
      final durability = int.tryParse(durabilityCtrl.text) ?? 0;
      m.drops.add(GameItem(
        id: _uuid.v4(),
        name: nameCtrl.text.trim(),
        category: category,
        quality: quality,
        damage: category == ItemCategory.weapon ? (int.tryParse(damageCtrl.text) ?? 0) : 0,
        defense: category == ItemCategory.armor ? (int.tryParse(damageCtrl.text) ?? 0) : 0,
        levelRequirement: isGear ? (int.tryParse(levelReqCtrl.text) ?? 0) : 0,
        durability: durability,
        maxDurability: durability,
        statBonuses: isGear && (int.tryParse(statBonusAmountCtrl.text) ?? 0) != 0
            ? {statBonusStat: int.tryParse(statBonusAmountCtrl.text) ?? 0}
            : {},
        // Usamos un campo de descripción como bandera simple para saber si este
        // drop debe aleatorizarse al momento de darlo como botín (ver combat_screen.dart).
        description: isGear && randomizeOnLoot ? 'RANDOMIZE_ON_LOOT' : '',
        recoveryStat: (category == ItemCategory.potion || category == ItemCategory.food) ? recoveryStat : RecoveryStat.none,
        recoveryPercent: (category == ItemCategory.potion || category == ItemCategory.food) ? (int.tryParse(recoveryPercentCtrl.text) ?? 0) : 0,
        recoveryFixedAmount: (category == ItemCategory.potion || category == ItemCategory.food) ? (int.tryParse(recoveryFixedCtrl.text) ?? 0) : 0,
      ));
      _save();
    }
  }

  Widget _statTile(String label, String key, int value) {
    final modifier = attributeModifier(value);
    final modStr = modifier >= 0 ? '+$modifier' : '$modifier';
    final statKey = {'str': 'strength', 'dex': 'dexterity', 'con': 'constitution', 'int': 'intelligence', 'wis': 'wisdom', 'cha': 'charisma'}[key]!;
    final isBoosted = m.boostedStats.contains(statKey);
    final locked = value <= 10 && !isBoosted && m.boostedStats.length >= m.statSlots;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Row(
        children: [
          Text(label),
          if (isBoosted) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.star, size: 14, color: Colors.amber)),
        ],
      ),
      subtitle: Text(
        locked ? 'Modificador: $modStr  ·  sin slots de rareza libres' : 'Modificador: $modStr',
        style: TextStyle(fontSize: 11.5, color: locked ? Colors.orange : null),
      ),
      trailing: SizedBox(
        width: 40,
        child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      onTap: () => _editNumberField(label, value, (v) {
        final applied = m.trySetStat(statKey, v, (newVal) {
          switch (key) {
            case 'str': m.stats.strength = newVal; break;
            case 'dex': m.stats.dexterity = newVal; break;
            case 'con': m.stats.constitution = newVal; break;
            case 'int': m.stats.intelligence = newVal; break;
            case 'wis': m.stats.wisdom = newVal; break;
            case 'cha': m.stats.charisma = newVal; break;
          }
        });
        if (!applied && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('${m.rarity} solo permite potenciar ${m.statSlots} atributo(s) por encima de 10.')),
          );
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hpPct = m.maxHp == 0 ? 0.0 : m.currentHp / m.maxHp;

    return Scaffold(
      appBar: AppBar(
        title: Text(m.name),
        bottom: TabBar(controller: _tabController, tabs: const [Tab(text: 'Datos'), Tab(text: 'Habilidades'), Tab(text: 'Drops')]),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // --- TAB 1: DATOS (modo edición: foto, categoría, nivel, combate, atributos) ---
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 48,
                    backgroundImage: m.imagePath != null ? FileImage(File(m.imagePath!)) : null,
                    child: m.imagePath == null ? Icon(m.category.icon, size: 32) : null,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(child: Text('Toca la imagen para cambiarla', style: Theme.of(context).textTheme.bodySmall)),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Categoría', style: Theme.of(context).textTheme.titleSmall),
                          DropdownButton<MonsterCategory>(
                            value: m.category,
                            items: MonsterCategory.values
                                .map((c) => DropdownMenuItem(value: c, child: Row(children: [Icon(c.icon, size: 16), const SizedBox(width: 6), Text(c.label)])))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                m.category = v;
                                _save();
                              }
                            },
                          ),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Rareza', style: Theme.of(context).textTheme.titleSmall),
                          DropdownButton<String>(
                            value: m.rarity,
                            items: Monster.rarityStatSlots.keys
                                .map((r) => DropdownMenuItem(value: r, child: Text('$r (${Monster.rarityStatSlots[r]} slot${Monster.rarityStatSlots[r] == 1 ? "" : "s"})')))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                m.rarity = v;
                                _save();
                              }
                            },
                          ),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Nivel de dificultad', style: Theme.of(context).textTheme.titleSmall),
                          TextButton(
                            onPressed: () => _editNumberField('Nivel', m.level, (v) => m.level = v),
                            child: Text('${m.level}'),
                          ),
                        ],
                      ),
                      TextField(
                        maxLines: 3,
                        decoration: const InputDecoration(labelText: 'Descripción'),
                        controller: _descriptionCtrl,
                        onChanged: (v) => m.description = v,
                        onSubmitted: (_) => _save(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Combate', style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const SizedBox(width: 40, child: Text('HP')),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(value: hpPct.clamp(0, 1), minHeight: 8),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${m.currentHp}/${m.maxHp}'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const SizedBox(width: 40, child: Text('Maná')),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: m.maxMana == 0 ? 0 : (m.currentMana / m.maxMana).clamp(0, 1),
                                minHeight: 8,
                                color: Colors.indigo,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text('${m.currentMana}/${m.maxMana}'),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('HP máximo'),
                              trailing: Text('${m.maxHp}'),
                              onTap: () => _editNumberField('HP máximo', m.maxHp, (v) {
                                m.maxHp = v;
                                if (m.currentHp > v) m.currentHp = v;
                              }),
                            ),
                          ),
                          Expanded(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Maná máximo'),
                              trailing: Text('${m.maxMana}'),
                              onTap: () => _editNumberField('Maná máximo', m.maxMana, (v) {
                                m.maxMana = v;
                                if (m.currentMana > v) m.currentMana = v;
                              }),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tipo elemental'),
                          DropdownButton<String>(
                            value: m.elementType,
                            items: kElementTypes.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (v) {
                              if (v != null) {
                                m.elementType = v;
                                _save();
                              }
                            },
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Daño'),
                              trailing: Text('${m.damage}'),
                              onTap: () => _editNumberField('Daño', m.damage, (v) => m.damage = v),
                            ),
                          ),
                          Expanded(
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Defensa'),
                              trailing: Text('${m.defense}'),
                              onTap: () => _editNumberField('Defensa', m.defense, (v) => m.defense = v),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Atributos', style: Theme.of(context).textTheme.titleMedium),
                          Chip(label: Text('${m.boostedStats.length}/${m.statSlots} slots usados')),
                        ],
                      ),
                      Text(
                        'Solo se puede subir un atributo por encima de 10 si tiene un slot libre (según la rareza).',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 6),
                      _statTile('Fuerza', 'str', m.stats.strength),
                      _statTile('Destreza', 'dex', m.stats.dexterity),
                      _statTile('Constitución', 'con', m.stats.constitution),
                      _statTile('Inteligencia', 'int', m.stats.intelligence),
                      _statTile('Sabiduría', 'wis', m.stats.wisdom),
                      _statTile('Carisma', 'cha', m.stats.charisma),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // --- TAB 2: HABILIDADES ---
          Column(
            children: [
              Expanded(
                child: m.abilities.isEmpty
                    ? const Center(child: Text('Sin habilidades aún.'))
                    : ListView.builder(
                        itemCount: m.abilities.length,
                        itemBuilder: (ctx, i) {
                          final a = m.abilities[i];
                          return ListTile(
                            title: Text(a.name),
                            subtitle: Text(a.description),
                            trailing: a.baseDamage > 0 ? Chip(label: Text('${a.baseDamage} dmg')) : const Chip(label: Text('Pasiva')),
                            onLongPress: () {
                              setState(() => m.abilities.removeAt(i));
                              _save();
                            },
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(onPressed: _addAbility, icon: const Icon(Icons.add), label: const Text('Añadir habilidad')),
              ),
            ],
          ),

          // --- TAB 3: DROPS (posibles objetos que suelta al ser derrotado) ---
          Column(
            children: [
              Expanded(
                child: m.drops.isEmpty
                    ? const Center(child: Text('Sin drops configurados aún.'))
                    : ListView.builder(
                        itemCount: m.drops.length,
                        itemBuilder: (ctx, i) {
                          final d = m.drops[i];
                          return ListTile(
                            leading: CircleAvatar(child: Icon(d.category.icon, size: 18)),
                            title: Text(d.name),
                            subtitle: Text('${d.category.label} • ${d.quality}'),
                            onLongPress: () {
                              setState(() => m.drops.removeAt(i));
                              _save();
                            },
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(onPressed: _addDrop, icon: const Icon(Icons.add), label: const Text('Añadir drop posible')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
