import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/character.dart';
import '../models/item.dart';
import '../models/ability.dart';
import '../models/monster.dart';
import '../services/content_assistant.dart';
import '../widgets/combat_effects.dart';

// Si `character` no es null, el asistente puede crear Objetos o Habilidades
// para ese personaje. Si `onMonsterCreated` no es null, también puede crear
// Monstruos para el Bestiario. Se puede usar desde cualquiera de los dos
// contextos (o ambos).
class ContentAssistantScreen extends StatefulWidget {
  final Character? character;
  final void Function(Monster monster)? onMonsterCreated;

  const ContentAssistantScreen({super.key, this.character, this.onMonsterCreated});

  @override
  State<ContentAssistantScreen> createState() => _ContentAssistantScreenState();
}

class _ChatEntry {
  final bool fromUser;
  final String text;
  _ChatEntry(this.fromUser, this.text);
}

class _ContentAssistantScreenState extends State<ContentAssistantScreen> {
  final _uuid = const Uuid();
  final _inputCtrl = TextEditingController();
  final List<_ChatEntry> _chat = [];
  ParsedContent? _draft;
  // Controladores de los campos del borrador, reutilizados entre reconstrucciones
  // (en vez de crearse de nuevo en cada build) para no perder el cursor/foco
  // cada vez que otro campo del borrador dispara un setState. Se limpian al
  // empezar/cerrar un borrador (ver _resetDraftControllers).
  final Map<String, TextEditingController> _draftControllers = {};

  TextEditingController _draftCtrl(String key, String initialText) {
    return _draftControllers.putIfAbsent(key, () => TextEditingController(text: initialText));
  }

  void _resetDraftControllers() {
    for (final ctrl in _draftControllers.values) {
      ctrl.dispose();
    }
    _draftControllers.clear();
  }

  @override
  void initState() {
    super.initState();
    _chat.add(_ChatEntry(
      false,
      'Hola! Soy tu asistente local de contenido (funciona sin internet). '
      'Descríbeme lo que quieres agregar — un objeto, una habilidad o un monstruo — '
      'con el mayor detalle posible (nombre, daño, nivel, tipo elemental, animación...) '
      'y te armo un borrador para que lo revises antes de añadirlo. También puedes '
      'preguntarme cosas de mecánicas, como "¿qué hace la sabiduría?" o "¿qué es un tanque?".\n\n'
      'Ejemplo: "Espada de fuego llamada Ascua, hace 12 de daño, nivel 5, con animación de corte"',
    ));
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _resetDraftControllers();
    super.dispose();
  }

  void _analyze() {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _chat.add(_ChatEntry(true, text)));
    _inputCtrl.clear();

    // Primero probamos si es una pregunta de mecánicas/lore ("¿qué hace la
    // sabiduría?"). Si la base de conocimiento la reconoce, respondemos con
    // eso en vez de intentar crear contenido — el asistente también sirve
    // para explicar, no solo para "traducir" texto a objetos del juego.
    final answer = ContentAssistant.tryAnswerQuestion(text);
    if (answer != null) {
      setState(() => _chat.add(_ChatEntry(false, answer)));
      return;
    }

    setState(() {
      _resetDraftControllers();
      _draft = ContentAssistant.analyze(text);
      final typeLabel = switch (_draft!.type) {
        AssistantContentType.item => 'un objeto',
        AssistantContentType.ability => 'una habilidad',
        AssistantContentType.monster => 'un monstruo',
        AssistantContentType.unknown => 'algo que no reconocí bien',
      };
      _chat.add(_ChatEntry(
        false,
        'Creo que quieres agregar $typeLabel. Arme un borrador abajo — revísalo, '
        'corrige lo que haga falta, y confirma para añadirlo al juego.',
      ));
    });
  }

  void _confirmDraft() {
    final d = _draft;
    if (d == null || d.name.trim().isEmpty) return;

    if (d.type == AssistantContentType.item && widget.character != null) {
      widget.character!.addItemToInventory(GameItem(
        id: _uuid.v4(),
        name: d.name.trim(),
        category: d.category,
        quality: d.quality,
        damage: d.damage,
        defense: d.defense,
        levelRequirement: d.levelRequirement,
        durability: d.maxDurability,
        maxDurability: d.maxDurability,
        elementType: d.elementType,
        statBonuses: (d.bonusStat != null && d.bonusAmount != 0) ? {d.bonusStat!: d.bonusAmount} : {},
        recoveryStat: d.recoveryStat,
        recoveryPercent: d.recoveryPercent,
        recoveryFixedAmount: d.recoveryFixedAmount,
        isSingleUse: d.isSingleUse,
      ));
      _finishWith('¡"${d.name}" se agregó al inventario!');
    } else if (d.type == AssistantContentType.ability && widget.character != null) {
      widget.character!.abilities.add(Ability(
        id: _uuid.v4(),
        name: d.name.trim(),
        description: d.description,
        baseDamage: d.abilityDamage,
        manaCost: d.manaCost,
        unlocked: true,
        isTalent: d.isTalent,
        elementType: d.elementType,
        animationStyle: d.animationStyle,
      ));
      _finishWith('¡"${d.name}" se agregó a tus habilidades!');
    } else if (d.type == AssistantContentType.monster && widget.onMonsterCreated != null) {
      final monster = Monster(
        id: _uuid.v4(),
        name: d.name.trim(),
        category: d.monsterCategory,
        level: d.level,
        maxHp: d.maxHp,
        damage: d.monsterDamage,
        defense: d.monsterDefense,
        elementType: d.elementType,
        description: d.description,
      );
      widget.onMonsterCreated!(monster);
      _finishWith('¡"${d.name}" se agregó al Bestiario!');
    } else {
      setState(() {
        _chat.add(_ChatEntry(false, 'No puedo crear ese tipo de contenido desde aquí. Prueba abriendo el asistente desde la ficha del personaje o desde el Bestiario.'));
      });
    }
  }

  // Importa un "paquete de contenido" en formato JSON que el jugador pegue
  // (por ejemplo, compartido por otra persona online). No hace ninguna
  // llamada de red — el jugador es quien trae el texto — así que sigue
  // siendo 100% local y no requiere permisos de internet en la app.
  Future<void> _importContentPack() async {
    final textCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Importar paquete de contenido'),
        content: SizedBox(
          width: 320,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Pega aquí un paquete JSON con habilidades, objetos y/o monstruos (compartido por ti o por otra persona). No se conecta a ningún servidor: solo procesa el texto que pegues.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: textCtrl,
                maxLines: 8,
                decoration: const InputDecoration(hintText: '{"abilities":[...], "items":[...], "monsters":[...]}'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Importar')),
        ],
      ),
    );
    if (ok != true || textCtrl.text.trim().isEmpty) return;

    int added = 0;
    try {
      final data = jsonDecode(textCtrl.text) as Map<String, dynamic>;
      if (widget.character != null) {
        for (final a in (data['abilities'] as List? ?? [])) {
          widget.character!.abilities.add(Ability.fromJson(Map<String, dynamic>.from(a))..unlocked = true);
          added++;
        }
        for (final i in (data['items'] as List? ?? [])) {
          widget.character!.addItemToInventory(GameItem.fromJson(Map<String, dynamic>.from(i)));
          added++;
        }
      }
      if (widget.onMonsterCreated != null) {
        for (final m in (data['monsters'] as List? ?? [])) {
          widget.onMonsterCreated!(Monster.fromJson(Map<String, dynamic>.from(m)));
          added++;
        }
      }
      setState(() => _chat.add(_ChatEntry(false, added > 0 ? 'Importados $added elemento(s) del paquete.' : 'El paquete no tenía nada que este asistente pueda importar aquí.')));
    } catch (e) {
      setState(() => _chat.add(_ChatEntry(false, 'No pude leer ese paquete — revisa que sea JSON válido con el formato esperado.')));
    }
  }

  void _finishWith(String message) {
    setState(() {
      _chat.add(_ChatEntry(false, message));
      _resetDraftControllers();
      _draft = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Asistente de Contenido'),
        actions: [
          IconButton(
            tooltip: 'Importar paquete de contenido',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _importContentPack,
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(22),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('100% local · sin internet', style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ..._chat.map((e) => Align(
                      alignment: e.fromUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.all(12),
                        constraints: const BoxConstraints(maxWidth: 320),
                        decoration: BoxDecoration(
                          color: e.fromUser
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(e.text),
                      ),
                    )),
                if (_draft != null) _draftCard(_draft!),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    minLines: 1,
                    maxLines: 4,
                    decoration: const InputDecoration(hintText: 'Describe qué quieres agregar...'),
                    onSubmitted: (_) => _analyze(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: _analyze, icon: const Icon(Icons.send)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _draftCard(ParsedContent d) {
    final nameCtrl = _draftCtrl('name', d.name);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(_iconForType(d.type)),
                const SizedBox(width: 8),
                Text('Borrador · confianza ${(d.confidence * 100).round()}%', style: Theme.of(context).textTheme.titleSmall),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nombre'),
              onChanged: (v) => d.name = v,
            ),
            const SizedBox(height: 8),
            ..._fieldsForType(d),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _resetDraftControllers();
                      _draft = null;
                    }),
                    child: const Text('Descartar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _confirmDraft,
                    child: const Text('Confirmar y agregar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _previewAnimation(String style, String elementType) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        content: SizedBox(
          width: 180,
          height: 180,
          child: Center(
            child: CombatEffectView(
              key: UniqueKey(),
              style: effectStyleFromString(style),
              elementType: elementType,
              size: 150,
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  IconData _iconForType(AssistantContentType t) => switch (t) {
        AssistantContentType.item => Icons.inventory_2,
        AssistantContentType.ability => Icons.auto_fix_high,
        AssistantContentType.monster => Icons.pets,
        AssistantContentType.unknown => Icons.help_outline,
      };

  List<Widget> _fieldsForType(ParsedContent d) {
    Widget numberField(String label, int value, void Function(int) onSet) {
      final ctrl = _draftCtrl(label, value.toString());
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label, isDense: true),
          onChanged: (v) => onSet(int.tryParse(v) ?? 0),
        ),
      );
    }

    switch (d.type) {
      case AssistantContentType.item:
        return [
          DropdownButtonFormField<ItemCategory>(
            initialValue: d.category,
            decoration: const InputDecoration(labelText: 'Categoría'),
            items: ItemCategory.values.map((c) => DropdownMenuItem(value: c, child: Text(c.label))).toList(),
            onChanged: (v) => setState(() => d.category = v ?? d.category),
          ),
          const SizedBox(height: 8),
          if (d.category == ItemCategory.weapon) numberField('Daño', d.damage, (v) => d.damage = v),
          if (d.category == ItemCategory.armor) numberField('Defensa', d.defense, (v) => d.defense = v),
          if (d.category == ItemCategory.weapon || d.category == ItemCategory.armor) ...[
            numberField('Nivel requerido', d.levelRequirement, (v) => d.levelRequirement = v),
            numberField('Durabilidad máxima', d.maxDurability, (v) => d.maxDurability = v),
          ],
          if (d.category == ItemCategory.potion || d.category == ItemCategory.food) ...[
            numberField('% de recuperación', d.recoveryPercent, (v) => d.recoveryPercent = v),
            numberField('Cantidad fija de recuperación', d.recoveryFixedAmount, (v) => d.recoveryFixedAmount = v),
          ],
          Text('Tipo elemental: ${d.elementType} · Rareza: ${d.quality}', style: Theme.of(context).textTheme.bodySmall),
        ];
      case AssistantContentType.ability:
        return [
          numberField('Daño base', d.abilityDamage, (v) => d.abilityDamage = v),
          numberField('Costo de Maná', d.manaCost, (v) => d.manaCost = v),
          DropdownButtonFormField<String>(
            initialValue: d.animationStyle,
            decoration: const InputDecoration(labelText: 'Animación de combate'),
            items: const [
              DropdownMenuItem(value: 'slash', child: Text('Corte')),
              DropdownMenuItem(value: 'burst', child: Text('Explosión')),
              DropdownMenuItem(value: 'beam', child: Text('Haz / rayo')),
              DropdownMenuItem(value: 'heal', child: Text('Curación')),
              DropdownMenuItem(value: 'shield', child: Text('Escudo')),
              DropdownMenuItem(value: 'buff', child: Text('Mejora (buff)')),
              DropdownMenuItem(value: 'debuff', child: Text('Debilitar (debuff)')),
              DropdownMenuItem(value: 'projectile', child: Text('Proyectil')),
            ],
            onChanged: (v) => setState(() => d.animationStyle = v ?? d.animationStyle),
          ),
          const SizedBox(height: 6),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => _previewAnimation(d.animationStyle, d.elementType),
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Vista previa de la animación'),
            ),
          ),
          Text('Tipo elemental: ${d.elementType} · ${d.isTalent ? "Talento" : "Habilidad"}', style: Theme.of(context).textTheme.bodySmall),
        ];
      case AssistantContentType.monster:
        return [
          DropdownButtonFormField<MonsterCategory>(
            initialValue: d.monsterCategory,
            decoration: const InputDecoration(labelText: 'Categoría'),
            items: MonsterCategory.values.map((c) => DropdownMenuItem(value: c, child: Text(c.label))).toList(),
            onChanged: (v) => setState(() => d.monsterCategory = v ?? d.monsterCategory),
          ),
          const SizedBox(height: 8),
          numberField('Nivel', d.level, (v) => d.level = v),
          numberField('HP máximo', d.maxHp, (v) => d.maxHp = v),
          numberField('Daño', d.monsterDamage, (v) => d.monsterDamage = v),
          numberField('Defensa', d.monsterDefense, (v) => d.monsterDefense = v),
          Text('Tipo elemental: ${d.elementType}', style: Theme.of(context).textTheme.bodySmall),
        ];
      case AssistantContentType.unknown:
        return [const Text('No pude identificar bien el tipo de contenido. Prueba con más detalle.')];
    }
  }
}
