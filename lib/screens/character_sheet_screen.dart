import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';
import '../models/character.dart';
import '../models/item.dart';
import '../models/ability.dart';
import '../widgets/ability_tree_tab.dart';
import '../widgets/dice_roller_tab.dart';
import '../widgets/journal_tab.dart';
import '../widgets/body_status_widget.dart';
import '../models/monster.dart';
import '../services/monster_service.dart';
import 'combat_screen.dart';
import '../models/character_class.dart';
import '../data/currency.dart';
import '../services/class_service.dart';
import 'content_assistant_screen.dart';
import '../models/synergy.dart';
import '../services/synergy_service.dart';
import 'synergy_screen.dart';

class CharacterSheetScreen extends StatefulWidget {
  final Character character;
  final VoidCallback onChanged;

  const CharacterSheetScreen(
      {super.key, required this.character, required this.onChanged});

  @override
  State<CharacterSheetScreen> createState() => _CharacterSheetScreenState();
}

class _CharacterSheetScreenState extends State<CharacterSheetScreen>
    with SingleTickerProviderStateMixin {
  final _uuid = const Uuid();
  late TabController _tabController;
  List<Synergy> _synergies = [];

  Character get c => widget.character;
  // Sinergias personalizadas/ejemplo actualmente activas para este personaje
  // (ver lib/models/synergy.dart). Distinto de hasMartialSynergy y similares,
  // que son fijas y no editables por el usuario.
  List<Synergy> get _activeCustomSynergies => activeSynergiesFor(c, _synergies);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _loadSynergies();
  }

  Future<void> _loadSynergies() async {
    final custom = await SynergyService().loadCustomSynergies();
    if (!mounted) return;
    setState(() => _synergies = [...kExampleSynergies, ...custom]);
  }

  void _save() {
    widget.onChanged();
    setState(() {});
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) {
      c.imagePath = picked.path;
      _save();
    }
  }

  Future<void> _editStat(String label, int currentValue, void Function(int) onSet) async {
    final controller = TextEditingController(text: currentValue.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Editar $label'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result != null) {
      onSet(result);
      _save();
    }
  }

  Future<void> _startCombat() async {
    final monsterService = MonsterService();
    final monsters = await monsterService.loadMonsters();
    if (!mounted) return;
    if (monsters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Crea un monstruo en el Bestiario antes de combatir.')),
      );
      return;
    }
    final chosen = await showModalBottomSheet<Monster>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(padding: const EdgeInsets.all(12), child: Text('Elegir rival', style: Theme.of(context).textTheme.titleMedium)),
            ...monsters.map((m) => ListTile(
                  leading: Icon(m.category.icon),
                  title: Text(m.name),
                  subtitle: Text('${m.category.label} • Nivel ${m.level} • ${m.rarity}'),
                  onTap: () => Navigator.pop(ctx, m),
                )),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CombatScreen(
          character: c,
          monster: chosen,
          onCharacterChanged: _save,
          onMonsterChanged: () => monsterService.saveMonsters(monsters),
        ),
      ),
    );
    _save();
  }

  Future<void> _openCostCalculator() async {
    final costCtrl = TextEditingController(text: '5');
    bool fromStaminaFirst = true;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Costo de la acción'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: costCtrl,
                keyboardType: TextInputType.number,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Costo (puntos)'),
              ),
              const SizedBox(height: 10),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Gastar de Energía primero'),
                subtitle: Text(fromStaminaFirst ? 'El resto se descuenta del HP' : 'El resto se descuenta de Energía'),
                value: fromStaminaFirst,
                onChanged: (v) => setDialogState(() => fromStaminaFirst = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Aplicar')),
          ],
        ),
      ),
    );
    if (result == true) {
      final cost = int.tryParse(costCtrl.text) ?? 0;
      final message = c.spendActionCost(cost, fromStaminaFirst: fromStaminaFirst);
      _save();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _addCustomStat() async {
    final nameCtrl = TextEditingController();
    final valueCtrl = TextEditingController(text: '10');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nueva estadística'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre (ej. Suerte, Percepción)')),
            TextField(controller: valueCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Valor inicial')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Añadir')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      c.stats.customStats[nameCtrl.text.trim()] = int.tryParse(valueCtrl.text) ?? 10;
      _save();
    }
  }

  Future<void> _pickSecondaryClass() async {
    final classService = ClassService();
    final customClasses = await classService.loadCustomClasses();
    final allClasses = [...kPredefinedClasses, ...customClasses];
    if (!mounted) return;

    // Sentinela para distinguir "elegí quitar la multiclase" de "cerré sin elegir".
    final noneOption = CharacterClass(id: '__none__', name: 'Ninguna');

    final chosen = await showModalBottomSheet<CharacterClass>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(padding: const EdgeInsets.all(12), child: Text('Elegir segunda clase', style: Theme.of(context).textTheme.titleMedium)),
            ListTile(
              leading: const Icon(Icons.close),
              title: const Text('Ninguna (quitar multiclase)'),
              onTap: () => Navigator.pop(ctx, noneOption),
            ),
            ...allClasses.where((cl) => cl.name != c.className).map((cl) => ListTile(
                  leading: Icon(cl.isCustom ? Icons.auto_awesome : Icons.shield_moon),
                  title: Text(cl.name),
                  subtitle: Text('+${cl.statPointsPerLevel} ptos. de atributo por nivel'),
                  onTap: () => Navigator.pop(ctx, cl),
                )),
          ],
        ),
      ),
    );

    if (chosen == null) return; // se cerró sin elegir nada
    setState(() {
      if (chosen.id == '__none__') {
        c.secondaryClassName = null;
        c.secondaryStatPointsPerLevel = 0;
      } else {
        c.secondaryClassName = chosen.name;
        c.secondaryStatPointsPerLevel = chosen.statPointsPerLevel;
      }
    });
    _save();
  }

  Future<void> _addXp() async {
    final controller = TextEditingController();
    final amount = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Añadir experiencia'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Cantidad de XP'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );
    if (amount != null && amount > 0) {
      final levelsGained = c.addXp(amount);
      _save();
      if (levelsGained > 0 && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('¡${c.name} subió $levelsGained nivel(es)! Ahora es nivel ${c.level}.')),
        );
      }
    }
  }

  // --- Moneda (Corona de Hierro) ---
  Future<void> _addCurrency() async {
    final controller = TextEditingController();
    final amountCI = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Añadir monedas'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Cantidad en CI (Corona de Hierro)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)), child: const Text('Añadir')),
        ],
      ),
    );
    if (amountCI != null && amountCI > 0) {
      c.addCopper(Currency.ciToCopper(amountCI));
      _save();
    }
  }

  Future<void> _spendCurrency() async {
    final controller = TextEditingController();
    final amountCI = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gastar monedas'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Cantidad en CI (Corona de Hierro)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)), child: const Text('Gastar')),
        ],
      ),
    );
    if (amountCI != null && amountCI > 0) {
      final ok = c.spendCopper(Currency.ciToCopper(amountCI));
      _save();
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No tienes suficientes monedas.')),
        );
      }
    }
  }

  Future<void> _addItem() async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final grantNameCtrl = TextEditingController();
    final grantDescCtrl = TextEditingController();
    final grantDmgCtrl = TextEditingController(text: '0');
    final grantManaCtrl = TextEditingController(text: '0');
    final levelReqCtrl = TextEditingController(text: '0');
    final durabilityCtrl = TextEditingController(text: '0');
    final damageCtrl = TextEditingController(text: '0');
    final statBonusStatCtrl = ValueNotifier<String>('strength');
    final statBonusAmountCtrl = TextEditingController(text: '0');
    final recoveryPercentCtrl = TextEditingController(text: '20');
    final recoveryFixedCtrl = TextEditingController(text: '0');
    final statusImmunityCtrl = TextEditingController();
    ItemCategory category = ItemCategory.misc;
    RecoveryStat recoveryStat = RecoveryStat.hp;
    bool isSingleUse = true;
    bool grantsAbilityToggle = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuevo objeto'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre')),
                TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Cantidad'),
                ),
                const SizedBox(height: 10),
                Text('Categoría', style: Theme.of(context).textTheme.labelLarge),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ItemCategory.values.map((cat) {
                    final selected = category == cat;
                    return ChoiceChip(
                      avatar: Icon(cat.icon, size: 16),
                      label: Text(cat.label),
                      selected: selected,
                      onSelected: (_) => setDialogState(() => category = cat),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // --- Campos de ARMA / ARMADURA ---
                if (category == ItemCategory.weapon || category == ItemCategory.armor) ...[
                  const Divider(),
                  Text(category == ItemCategory.weapon ? 'Detalles del arma' : 'Detalles de la armadura', style: Theme.of(context).textTheme.titleSmall),
                  TextField(
                    controller: damageCtrl,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: category == ItemCategory.weapon ? 'Daño que inflige' : 'Defensa que otorga'),
                  ),
                  TextField(controller: levelReqCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Nivel mínimo requerido')),
                  TextField(controller: durabilityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Durabilidad máxima (0 = indestructible, usos múltiples)')),
                  const SizedBox(height: 6),
                  Text('Estadística que aumenta al equiparla', style: Theme.of(context).textTheme.bodySmall),
                  ValueListenableBuilder<String>(
                    valueListenable: statBonusStatCtrl,
                    builder: (ctx, val, _) => Row(
                      children: [
                        Expanded(
                          child: DropdownButton<String>(
                            value: val,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(value: 'strength', child: Text('Fuerza')),
                              DropdownMenuItem(value: 'dexterity', child: Text('Destreza')),
                              DropdownMenuItem(value: 'constitution', child: Text('Constitución')),
                              DropdownMenuItem(value: 'intelligence', child: Text('Inteligencia')),
                              DropdownMenuItem(value: 'wisdom', child: Text('Sabiduría')),
                              DropdownMenuItem(value: 'charisma', child: Text('Carisma')),
                            ],
                            onChanged: (v) => statBonusStatCtrl.value = v ?? 'strength',
                          ),
                        ),
                        SizedBox(
                          width: 70,
                          child: TextField(
                            controller: statBonusAmountCtrl,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // --- Campos de CONSUMIBLE (poción / comida / pergamino) ---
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
                  TextField(
                    controller: recoveryPercentCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: '% que recupera (variedad "porcentual", ej. 20 = 20%)'),
                  ),
                  TextField(
                    controller: recoveryFixedCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Cantidad fija (variedad "fija", ej. Poción de vida cura 20 HP)'),
                  ),
                  Text(
                    'Si pones una cantidad fija, tiene prioridad sobre el %.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: statusImmunityCtrl,
                    decoration: const InputDecoration(labelText: 'Cura/da inmunidad a este efecto de estado (opcional, ej. Envenenado)'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('De un solo uso'),
                    subtitle: const Text('Se gasta 1 unidad cada vez que se usa'),
                    value: isSingleUse,
                    onChanged: (v) => setDialogState(() => isSingleUse = v),
                  ),
                ],

                // --- Otorga habilidad (típico de pergaminos, pero disponible para cualquiera) ---
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Otorga una habilidad al usarse'),
                  value: grantsAbilityToggle,
                  onChanged: (v) => setDialogState(() => grantsAbilityToggle = v),
                ),
                if (grantsAbilityToggle) ...[
                  TextField(controller: grantNameCtrl, decoration: const InputDecoration(labelText: 'Nombre de la habilidad otorgada')),
                  TextField(controller: grantDescCtrl, decoration: const InputDecoration(labelText: 'Descripción de la habilidad otorgada')),
                  TextField(controller: grantDmgCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Daño base (0 si es pasiva)')),
                  TextField(controller: grantManaCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Costo de Maná por uso')),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );

    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      final durability = int.tryParse(durabilityCtrl.text) ?? 0;
      final isGear = category == ItemCategory.weapon || category == ItemCategory.armor;
      c.addItemToInventory(GameItem(
        id: _uuid.v4(),
        name: nameCtrl.text.trim(),
        category: category,
        quantity: int.tryParse(qtyCtrl.text) ?? 1,
        damage: category == ItemCategory.weapon ? (int.tryParse(damageCtrl.text) ?? 0) : 0,
        defense: category == ItemCategory.armor ? (int.tryParse(damageCtrl.text) ?? 0) : 0,
        levelRequirement: isGear ? (int.tryParse(levelReqCtrl.text) ?? 0) : 0,
        durability: durability,
        maxDurability: durability,
        statBonuses: isGear && (int.tryParse(statBonusAmountCtrl.text) ?? 0) != 0
            ? {statBonusStatCtrl.value: int.tryParse(statBonusAmountCtrl.text) ?? 0}
            : {},
        recoveryStat: (category == ItemCategory.potion || category == ItemCategory.food) ? recoveryStat : RecoveryStat.none,
        recoveryPercent: (category == ItemCategory.potion || category == ItemCategory.food) ? (int.tryParse(recoveryPercentCtrl.text) ?? 0) : 0,
        recoveryFixedAmount: (category == ItemCategory.potion || category == ItemCategory.food) ? (int.tryParse(recoveryFixedCtrl.text) ?? 0) : 0,
        statusImmunity: (category == ItemCategory.potion || category == ItemCategory.food) && statusImmunityCtrl.text.trim().isNotEmpty
            ? statusImmunityCtrl.text.trim()
            : null,
        isSingleUse: isSingleUse,
        grantsAbility: (grantsAbilityToggle && grantNameCtrl.text.trim().isNotEmpty)
            ? Ability(
                id: _uuid.v4(),
                name: grantNameCtrl.text.trim(),
                description: grantDescCtrl.text.trim(),
                baseDamage: int.tryParse(grantDmgCtrl.text) ?? 0,
                manaCost: int.tryParse(grantManaCtrl.text) ?? 0,
              )
            : null,
      ));
      _save();
    }
  }

  void _useConsumable(GameItem item) async {
    int count = 1;
    if (item.quantity > 1) {
      final chosen = await showDialog<int>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text('Usar ${item.name}'),
            content: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: count > 1 ? () => setDialogState(() => count--) : null,
                ),
                Text('$count', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: count < item.quantity ? () => setDialogState(() => count++) : null,
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(ctx, count), child: const Text('Usar')),
            ],
          ),
        ),
      );
      if (chosen == null) return;
      count = chosen;
    }
    final message = c.useItem(item, count: count);
    _save();
    if (message != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  void _toggleEquip(GameItem item) {
    String? message;
    if (item.equipped) {
      c.unequipItem(item);
      message = '${item.name} desequipado.';
    } else {
      message = c.equipItem(item);
      message ??= '${item.name} equipado.';
    }
    _save();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message!)));
    }
  }

  void _useDurabilityItem(GameItem item) {
    final message = c.useDurabilityItem(item);
    _save();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final xpProgress = c.xpToNextLevel == 0 ? 0.0 : c.xp / c.xpToNextLevel;

    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [
          IconButton(
            tooltip: 'Asistente de Contenido (local)',
            icon: const Icon(Icons.smart_toy_outlined),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => ContentAssistantScreen(character: c)),
              );
              _save();
            },
          ),
          IconButton(
            tooltip: 'Combate',
            icon: const Icon(Icons.sports_martial_arts),
            onPressed: _startCombat,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Ficha'),
            Tab(text: 'Habilidades'),
            Tab(text: 'Inventario'),
            Tab(text: 'Dados'),
            Tab(text: 'Diario'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // --- TAB 1: FICHA ---
          ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: GestureDetector(
                  onTap: _pickImage,
                  child: CircleAvatar(
                    radius: 56,
                    backgroundImage:
                        c.imagePath != null ? FileImage(File(c.imagePath!)) : null,
                    child: c.imagePath == null
                        ? const Icon(Icons.add_a_photo, size: 32)
                        : null,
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
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Nivel ${c.level}', style: Theme.of(context).textTheme.titleMedium),
                          TextButton.icon(
                            onPressed: _addXp,
                            icon: const Icon(Icons.star),
                            label: const Text('Añadir XP'),
                          ),
                        ],
                      ),
                      LinearProgressIndicator(value: xpProgress.clamp(0, 1)),
                      const SizedBox(height: 4),
                      Text('${c.xp} / ${c.xpToNextLevel} XP'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.paid_outlined),
                          const SizedBox(width: 8),
                          Text(Currency.format(c.copperCoins), style: Theme.of(context).textTheme.titleMedium),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Añadir monedas',
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: _addCurrency,
                          ),
                          IconButton(
                            tooltip: 'Gastar monedas',
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: _spendCurrency,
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
                          Text('Segunda clase (multiclase)', style: Theme.of(context).textTheme.titleMedium),
                          TextButton(onPressed: _pickSecondaryClass, child: const Text('Elegir')),
                        ],
                      ),
                      Text(
                        c.secondaryClassName != null
                            ? '${c.secondaryClassName} · +${c.secondaryStatPointsPerLevel} ptos. de atributo extra por nivel'
                            : 'Sin segunda clase. Añade una para ganar puntos de atributo extra cada vez que subas de nivel.',
                        style: Theme.of(context).textTheme.bodySmall,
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
                      Text('Vitales', style: Theme.of(context).textTheme.titleMedium),
                      _statRow('HP', c.currentHp, c.maxHp, Colors.red,
                          (v) => c.currentHp = v.clamp(0, c.maxHp)),
                      _statRow('Maná', c.currentMana, c.maxMana, Colors.blue,
                          (v) => c.currentMana = v.clamp(0, c.maxMana)),
                      _statRow('Energía', c.currentStamina, c.maxStamina, Colors.orange,
                          (v) => c.currentStamina = v.clamp(0, c.maxStamina)),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Calculadora rápida de costo', style: Theme.of(context).textTheme.bodySmall),
                          TextButton(onPressed: _openCostCalculator, child: const Text('Aplicar costo')),
                        ],
                      ),
                      Text(
                        'Gasta primero de Energía; si no alcanza, el resto se descuenta del HP (y viceversa).',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic, fontSize: 10.5),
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
                          Chip(
                            label: Text('${c.availableStatPoints} pto(s) (2 = +1 attr.)'),
                            backgroundColor: c.availableStatPoints >= 2
                                ? Colors.amber.withValues(alpha: 0.25)
                                : null,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const SizedBox(height: 4),
                      Text(
                        'Constitución sube el HP máximo · Inteligencia sube el Maná máximo',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontStyle: FontStyle.italic),
                      ),
                      const SizedBox(height: 8),
                      _attrTile('Fuerza', 'strength', c.stats.strength, c.effectiveStats.strength, c.strengthModifier,
                          () => c.stats.strength++, () => c.stats.strength--),
                      _attrTile('Destreza', 'dexterity', c.stats.dexterity, c.effectiveStats.dexterity, c.dexterityModifier,
                          () => c.stats.dexterity++, () => c.stats.dexterity--),
                      _attrTile('Constitución', 'constitution', c.stats.constitution, c.effectiveStats.constitution, c.constitutionModifier,
                          () => c.stats.constitution++, () => c.stats.constitution--),
                      _attrTile('Inteligencia', 'intelligence', c.stats.intelligence, c.effectiveStats.intelligence, c.intelligenceModifier,
                          () => c.stats.intelligence++, () => c.stats.intelligence--),
                      _attrTile('Sabiduría', 'wisdom', c.stats.wisdom, c.effectiveStats.wisdom, c.wisdomModifier,
                          () => c.stats.wisdom++, () => c.stats.wisdom--),
                      _attrTile('Carisma', 'charisma', c.stats.charisma, c.effectiveStats.charisma, c.charismaModifier,
                          () => c.stats.charisma++, () => c.stats.charisma--),
                      _attrTile('Velocidad', 'speed', c.stats.speed, c.effectiveStats.speed, c.speedModifier,
                          () => c.stats.speed++, () => c.stats.speed--),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Estadísticas personalizadas', style: Theme.of(context).textTheme.bodySmall),
                          TextButton(onPressed: _addCustomStat, child: const Text('+ Agregar tipo')),
                        ],
                      ),
                      ...c.stats.customStats.entries.map((entry) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(entry.key),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline, size: 20),
                                  onPressed: () {
                                    c.stats.customStats[entry.key] = (entry.value - 1).clamp(0, 999);
                                    _save();
                                  },
                                ),
                                SizedBox(width: 26, child: Text('${entry.value}', textAlign: TextAlign.center)),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline, size: 20),
                                  onPressed: () {
                                    c.stats.customStats[entry.key] = entry.value + 1;
                                    _save();
                                  },
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 18),
                                  onPressed: () {
                                    c.stats.customStats.remove(entry.key);
                                    _save();
                                  },
                                ),
                              ],
                            ),
                          )),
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
                          Text('Sinergias activas', style: Theme.of(context).textTheme.titleMedium),
                          TextButton.icon(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SynergyScreen()),
                              );
                              _loadSynergies();
                            },
                            icon: const Icon(Icons.hub_outlined, size: 18),
                            label: const Text('Gestionar'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      // --- Sinergias fijas de atributos (siempre activas si se cumplen) ---
                      if (c.hasMartialSynergy)
                        const Text('⚔️ Marcial (FUE+CON): +1 daño físico, +1 resistencia'),
                      if (c.hasPrecisionSynergy)
                        const Text('🎯 Precisión (DES+INT): +1 iniciativa, +1 daño mágico'),
                      if (c.hasLeadershipSynergy)
                        const Text('👑 Liderazgo (SAB+CAR): +1 regen. de maná, +1 persuasión'),
                      // --- Sinergias personalizadas creadas por el usuario ---
                      ..._activeCustomSynergies.map((s) => Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '🔗 ${s.name} (${s.triggerA} + ${s.triggerB}): ${s.effectSummary}',
                            ),
                          )),
                      if (!c.hasMartialSynergy &&
                          !c.hasPrecisionSynergy &&
                          !c.hasLeadershipSynergy &&
                          _activeCustomSynergies.isEmpty)
                        Text(
                          'Ninguna activa todavía. Sube atributos combinados o define '
                          'las tuyas en "Gestionar".',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              BodyStatusWidget(character: c, onChanged: _save),
            ],
          ),

          // --- TAB 2: ÁRBOL DE HABILIDADES ---
          AbilityTreeTab(character: c, onChanged: _save),

          // --- TAB 3: INVENTARIO ---
          Column(
            children: [
              Expanded(
                child: c.inventory.isEmpty
                    ? const Center(child: Text('Inventario vacío.'))
                    : ListView.builder(
                        itemCount: c.inventory.length,
                        itemBuilder: (ctx, i) {
                          final it = c.inventory[i];
                          final subtitleParts = <String>[it.category.label, it.quality];
                          if (it.category == ItemCategory.weapon) {
                            if (it.damage > 0) subtitleParts.add('${it.damage} dmg');
                          }
                          if (it.category == ItemCategory.armor) {
                            if (it.defense > 0) subtitleParts.add('${it.defense} def');
                          }
                          if (it.isEquipable) {
                            if (it.levelRequirement > 0) subtitleParts.add('Nivel ${it.levelRequirement}+');
                            if (it.maxDurability > 0) subtitleParts.add('Usos ${it.durability}/${it.maxDurability}');
                            if (it.statBonuses.isNotEmpty) {
                              subtitleParts.add(it.statBonuses.entries.map((e) => '${e.key} +${e.value}').join(', '));
                            }
                            if (it.isBroken) subtitleParts.add('¡ROTO!');
                            if (it.equipped) subtitleParts.add('EQUIPADO');
                          }
                          if (it.recoveryPercent > 0 && it.recoveryStat != RecoveryStat.none) {
                            subtitleParts.add('+${it.recoveryPercent}% ${it.recoveryStat == RecoveryStat.hp ? "HP" : "Maná"}');
                          }
                          if (it.grantsAbility != null) subtitleParts.add('otorga: ${it.grantsAbility!.name}');

                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            color: it.equipped ? Colors.green.withValues(alpha: 0.12) : null,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(child: Icon(it.category.icon, size: 18)),
                                    title: Text('${it.name}${it.category.stacksByDefault ? " x${it.quantity}" : ""}'),
                                    subtitle: Text(subtitleParts.join(' • ')),
                                    isThreeLine: subtitleParts.join(' • ').length > 42,
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          TextButton(
                                            onPressed: () {
                                              setState(() => c.inventory.removeAt(i));
                                              _save();
                                            },
                                            child: const Text('Eliminar'),
                                          ),
                                          // Ajustar cantidad manualmente (ej. "encontré otra poción").
                                          if (it.category.stacksByDefault) ...[
                                            IconButton(
                                              icon: const Icon(Icons.remove_circle_outline, size: 20),
                                              onPressed: () {
                                                c.adjustItemQuantity(it, -1);
                                                _save();
                                              },
                                            ),
                                            IconButton(
                                              icon: const Icon(Icons.add_circle_outline, size: 20),
                                              onPressed: () {
                                                c.adjustItemQuantity(it, 1);
                                                _save();
                                              },
                                            ),
                                          ],
                                        ],
                                      ),
                                      Row(
                                        children: [
                                          if (it.isEquipable)
                                            OutlinedButton(
                                              onPressed: it.isBroken && !it.equipped ? null : () => _toggleEquip(it),
                                              child: Text(it.equipped ? 'Desequipar' : 'Equipar'),
                                            ),
                                          if (it.isEquipable && it.maxDurability > 0) ...[
                                            const SizedBox(width: 6),
                                            FilledButton(
                                              onPressed: it.isDurabilityUsable ? () => _useDurabilityItem(it) : null,
                                              child: const Text('Usar'),
                                            ),
                                          ],
                                          if (it.isUsable && !it.isEquipable) ...[
                                            const SizedBox(width: 6),
                                            FilledButton(
                                              onPressed: () => _useConsumable(it),
                                              child: const Text('Usar'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton.icon(
                  onPressed: _addItem,
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir objeto'),
                ),
              ),
            ],
          ),

          // --- TAB 4: DADOS ---
          const DiceRollerTab(),

          // --- TAB 5: DIARIO ---
          JournalTab(character: c, onChanged: _save),
        ],
      ),
    );
  }

  Widget _statRow(String label, int current, int max, Color color, void Function(int) onSet) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 60, child: Text(label)),
          Expanded(
            child: LinearProgressIndicator(
              value: max == 0 ? 0 : (current / max).clamp(0, 1),
              color: color,
            ),
          ),
          const SizedBox(width: 8),
          Text('$current/$max'),
          IconButton(
            icon: const Icon(Icons.edit, size: 18),
            onPressed: () => _editStat(label, current, onSet),
          ),
        ],
      ),
    );
  }

  Widget _attrTile(String label, String statKey, int value, int effectiveValue, int modifier, void Function() increment, void Function() decrement) {
    final modStr = modifier >= 0 ? '+$modifier' : '$modifier';
    final equipBonus = effectiveValue - value;
    final canRefund = (c.statPointsSpent[statKey] ?? 0) > 0;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(
        equipBonus != 0
            ? 'Modificador: $modStr  ·  equipo ${equipBonus >= 0 ? "+$equipBonus" : "$equipBonus"} ($effectiveValue efectivo)'
            : 'Modificador: $modStr',
        style: const TextStyle(fontSize: 11.5),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, size: 20),
            onPressed: canRefund
                ? () {
                    c.refundStatPoint(statKey, decrement);
                    _save();
                  }
                : null,
          ),
          SizedBox(
            width: 28,
            child: Text('$value',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, size: 20),
            onPressed: c.availableStatPoints >= 2
                ? () {
                    c.spendStatPoint(statKey, increment);
                    _save();
                  }
                : null,
          ),
        ],
      ),
    );
  }
}
