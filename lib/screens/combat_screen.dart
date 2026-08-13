import 'dart:math';
import 'package:flutter/material.dart';
import '../models/character.dart';
import '../models/monster.dart';
import '../models/item.dart';
import '../models/ability.dart';
import '../widgets/combat_effects.dart';
import '../services/dice_roller.dart';
import '../models/synergy.dart';
import '../services/synergy_service.dart';

class CombatScreen extends StatefulWidget {
  final Character character;
  final Monster monster;
  final VoidCallback onCharacterChanged;
  final VoidCallback onMonsterChanged;

  const CombatScreen({
    super.key,
    required this.character,
    required this.monster,
    required this.onCharacterChanged,
    required this.onMonsterChanged,
  });

  @override
  State<CombatScreen> createState() => _CombatScreenState();
}

class _CombatScreenState extends State<CombatScreen> with SingleTickerProviderStateMixin {
  Character get c => widget.character;
  Monster get m => widget.monster;

  final List<String> _log = [];
  bool _combatOver = false;
  bool _victory = false;
  bool _busy = false;
  final Random _rand = Random();
  bool _lastPlayerUsedAbility = false;
  int? _lastPlayerAbilityRollTotal;
  // Sinergias (ejemplo + personalizadas) activas para este personaje, usadas
  // para dar bono real de daño elemental en combate (ver models/synergy.dart).
  List<Synergy> _synergies = [];

  late final AnimationController _hitAnim;
  late final AnimationController _flashAnim;
  String? _flashTarget; // 'player' | 'monster' | null
  EffectStyle? _activeEffect;
  String _activeEffectElement = 'Neutral';
  String? _activeEffectTarget;

  // Eventos aleatorios tipo D&D que pueden dispararse al inicio de un turno.
  static const List<String> _events = [
    'Una ráfaga de viento levanta polvo: la puntería de ambos se resiente.',
    'Encuentras un segundo aliento: recuperas algo de HP antes de continuar.',
    'El suelo es inestable bajo los pies de ambos combatientes.',
    'Un destello de determinación te recorre.',
  ];

  @override
  void initState() {
    super.initState();
    _hitAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
    _flashAnim = AnimationController(vsync: this, duration: const Duration(milliseconds: 450));
    // Cada combate empieza con el rival a HP/Maná completo, sin importar
    // cómo haya quedado en un enfrentamiento anterior (ahora que su estado sí
    // se guarda con onMonsterChanged, si no reseteáramos aquí un monstruo
    // derrotado quedaría "muerto" para siempre en el Bestiario).
    m.currentHp = m.maxHp;
    m.currentMana = m.maxMana;
    if (m.abilities.isEmpty) {
      _log.add('⚠️ ${m.name} no tiene habilidades configuradas: solo atacará de forma básica.');
    }
    _loadSynergies();
  }

  Future<void> _loadSynergies() async {
    final custom = await SynergyService().loadCustomSynergies();
    if (!mounted) return;
    setState(() => _synergies = [...kExampleSynergies, ...custom]);
  }

  @override
  void dispose() {
    _hitAnim.dispose();
    _flashAnim.dispose();
    super.dispose();
  }

  // --- Fórmulas de combate ---
  // La Clase de Armadura de cada quien depende de su Destreza (movilidad) y su defensa.
  int get _monsterAC => 10 + m.defense + attributeModifier(m.stats.dexterity) + _levelDiffBonus(m.level, c.level);
  int get _playerAC => 10 + c.totalDefense + c.dexterityModifier + _levelDiffBonus(c.level, m.level);

  // Por cada nivel de diferencia, quien va por delante es un poco más difícil
  // de acertar (representa mejor entrenamiento/reflejos), tope +/-5.
  int _levelDiffBonus(int selfLevel, int otherLevel) => (selfLevel - otherLevel).clamp(-5, 5);

  // La probabilidad de crítico sube con la racha de golpes consecutivos:
  // empieza necesitando un 20 natural y baja hasta un 15 natural como mínimo.
  int get _critThreshold => (20 - c.critStreak).clamp(15, 20);

  void _addLog(String text) => setState(() => _log.insert(0, text));
  void _pulseHit() => _hitAnim.forward(from: 0);
  void _flashHit(String target) {
    _flashTarget = target;
    _flashAnim.forward(from: 0);
  }

  // Dispara la animación real (procedural, dibujada en vivo) que corresponda
  // al estilo y tipo elemental de la habilidad/arma usada.
  void _playEffect(String style, String element, String target) {
    setState(() {
      _activeEffect = effectStyleFromString(style);
      _activeEffectElement = element;
      _activeEffectTarget = target;
    });
  }

  void _clearEffect() {
    if (mounted) setState(() => _activeEffect = null);
  }

  Future<void> _maybeTriggerEvent() async {
    final roll = DiceRoller.rollD20();
    if (roll.total <= 3) {
      final event = _events[DateTime.now().microsecond % _events.length];
      _addLog('🎴 Evento: $event');
      if (event.contains('recuperas')) {
        final heal = DiceRoller.roll(sides: 6, count: 1).total;
        c.currentHp = (c.currentHp + heal).clamp(0, c.maxHp);
        _addLog('   +$heal HP para ti.');
      }
    }
  }

  String _effectivenessNote(double mult) {
    if (mult >= 2.0) return ' — ¡SÚPER EFECTIVO!';
    if (mult <= 0.5) return ' — poco efectivo...';
    return '';
  }

  Future<void> _playerAttack() async {
    if (_busy || _combatOver) return;
    setState(() => _busy = true);
    await _maybeTriggerEvent();
    _lastPlayerUsedAbility = false;

    final weapon = c.inventory.where((i) => i.category == ItemCategory.weapon && i.equipped && !i.isBroken);
    final weaponType = weapon.isNotEmpty ? weapon.first.elementType : 'Neutral';
    final effectiveness = elementEffectiveness(weaponType, m.elementType);

    // El acierto depende de la Destreza (movilidad) además de la Fuerza del golpe.
    final atkRoll = DiceRoller.rollD20(modifier: c.strengthModifier + (c.dexterityModifier ~/ 2));
    final isCrit = atkRoll.individualRolls.first >= _critThreshold;
    final hit = isCrit || atkRoll.total >= _monsterAC;

    _addLog('⚔️ Atacas: d20(${atkRoll.individualRolls.first}) + ${c.strengthModifier + (c.dexterityModifier ~/ 2)} = ${atkRoll.total} vs CA $_monsterAC');

    if (hit) {
      _pulseHit();
      _flashHit('monster');
      _playEffect('slash', weaponType, 'monster');
      final weaponDmg = weapon.isNotEmpty ? weapon.first.damage : 1;
      var dmg = max(1, weaponDmg + c.strengthModifier);
      final synergyMult = synergyDamageMultiplier(c, _synergies, weaponType);
      dmg = (dmg * effectiveness * synergyMult).round().clamp(1, 999999);
      if (synergyMult > 1.0) _addLog('🔗 ¡Sinergia elemental activa! Daño x${synergyMult.toStringAsFixed(2)}');
      if (isCrit) {
        dmg *= 2;
        c.critStreak = 0;
        _addLog('💥 ¡CRÍTICO! Daño x2: $dmg${_effectivenessNote(effectiveness)}');
      } else {
        c.critStreak += 1;
        _addLog('✅ Impacto. Daño: $dmg${_effectivenessNote(effectiveness)}');
      }
      m.currentHp = (m.currentHp - dmg).clamp(0, m.maxHp);

      if (weapon.isNotEmpty && weapon.first.maxDurability > 0) {
        final msg = c.useDurabilityItem(weapon.first);
        if (weapon.first.isBroken) _addLog('🔨 $msg');
      }
    } else {
      c.critStreak = 0;
      _addLog('❌ Fallas el ataque.');
    }

    await _afterPlayerAction();
  }

  Future<void> _playerUseAbility(Ability ability) async {
    if (_busy || _combatOver) return;
    if (ability.manaCost > c.currentMana) {
      _addLog('✋ No tienes suficiente Maná para "${ability.name}".');
      return;
    }
    setState(() => _busy = true);
    await _maybeTriggerEvent();
    c.currentMana = (c.currentMana - ability.manaCost).clamp(0, c.maxMana);

    final effectiveness = elementEffectiveness(ability.elementType, m.elementType);
    final atkRoll = DiceRoller.rollD20(modifier: c.spellDamageBonus);
    final isCrit = atkRoll.individualRolls.first >= _critThreshold;
    final hit = isCrit || atkRoll.total >= _monsterAC;
    _lastPlayerUsedAbility = true;
    _lastPlayerAbilityRollTotal = atkRoll.total;
    _addLog('✨ Usas "${ability.name}" (${ability.elementType}): d20(${atkRoll.individualRolls.first}) + ${c.spellDamageBonus} = ${atkRoll.total} vs CA $_monsterAC');

    if (hit) {
      _pulseHit();
      _flashHit('monster');
      _playEffect(ability.animationStyle, ability.elementType, 'monster');
      var dmg = max(1, ability.baseDamage + c.spellDamageBonus);
      final synergyMult = synergyDamageMultiplier(c, _synergies, ability.elementType);
      dmg = (dmg * effectiveness * synergyMult).round().clamp(1, 999999);
      if (synergyMult > 1.0) _addLog('🔗 ¡Sinergia elemental activa! Daño x${synergyMult.toStringAsFixed(2)}');
      if (isCrit) {
        dmg *= 2;
        c.critStreak = 0;
        _addLog('💥 ¡CRÍTICO! Daño x2: $dmg${_effectivenessNote(effectiveness)}');
      } else {
        c.critStreak += 1;
        _addLog('✅ Impacto. Daño: $dmg${_effectivenessNote(effectiveness)}');
      }
      m.currentHp = (m.currentHp - dmg).clamp(0, m.maxHp);
    } else {
      c.critStreak = 0;
      _addLog('❌ El hechizo falla.');
    }

    await _afterPlayerAction();
  }

  Future<void> _useItemInCombat(GameItem item) async {
    if (_busy || _combatOver) return;
    setState(() => _busy = true);
    _lastPlayerUsedAbility = false;
    final message = c.useItem(item);
    _addLog('🎒 Usas ${item.name}. ${message ?? ""}');
    if (item.recoveryStat == RecoveryStat.hp) {
      _playEffect('heal', 'Neutral', 'player');
    } else if (item.recoveryStat == RecoveryStat.mana || item.recoveryStat == RecoveryStat.stamina) {
      _playEffect('shield', 'Neutral', 'player');
    }
    await _afterPlayerAction();
  }

  Future<void> _flee() async {
    if (_busy || _combatOver) return;
    setState(() => _busy = true);
    final roll = DiceRoller.rollD20(modifier: c.dexterityModifier);
    final monsterRoll = DiceRoller.rollD20(modifier: attributeModifier(m.stats.dexterity));
    _addLog('🏃 Intentas huir: ${roll.total} vs ${monsterRoll.total}');
    if (roll.total >= monsterRoll.total) {
      _addLog('Logras escapar del combate.');
      _endCombat(victory: false, fled: true);
    } else {
      _addLog('¡No logras escapar!');
      await _monsterTurn();
      setState(() => _busy = false);
    }
  }

  Future<void> _afterPlayerAction() async {
    widget.onCharacterChanged();
    widget.onMonsterChanged();
    if (m.currentHp <= 0) {
      await _handleVictory();
      return;
    }
    await _monsterTurn();
    setState(() => _busy = false);
  }

  // El monstruo elige entre atacar de forma básica o usar una habilidad
  // desbloqueada que pueda pagar con su Maná actual (si tiene alguna).
  // Si el jugador acaba de usar una habilidad mágica en esta misma ronda y el
  // monstruo también responde con una, y ambas tiradas de acierto EMPATAN,
  // el desempate se decide comparando (Inteligencia + Maná máximo) de cada
  // uno: quien tenga más, conecta su ataque; el otro es "contrarrestado".
  Future<void> _monsterTurn() async {
    if (c.currentHp <= 0) return;

    final usableAbilities = m.abilities.where((a) => a.baseDamage > 0 && a.manaCost <= m.currentMana).toList();
    final useAbility = usableAbilities.isNotEmpty && _rand.nextBool();

    if (useAbility) {
      final ability = usableAbilities[_rand.nextInt(usableAbilities.length)];
      m.currentMana = (m.currentMana - ability.manaCost).clamp(0, m.maxMana);
      final effectiveness = elementEffectiveness(ability.elementType, 'Neutral');
      final atkRoll = DiceRoller.rollD20(modifier: attributeModifier(m.stats.intelligence));
      bool hit = atkRoll.total >= _playerAC;
      _addLog('👹 ${m.name} usa "${ability.name}": d20(${atkRoll.individualRolls.first}) + ${attributeModifier(m.stats.intelligence)} = ${atkRoll.total} vs tu CA $_playerAC');

      // --- Choque mágico: ambos usaron habilidad esta ronda y hubo empate ---
      if (_lastPlayerUsedAbility && _lastPlayerAbilityRollTotal == atkRoll.total) {
        final playerPower = c.effectiveStats.intelligence + c.maxMana;
        final monsterPower = m.stats.intelligence + m.maxMana;
        if (playerPower >= monsterPower) {
          hit = false;
          _addLog('🌀 ¡Choque mágico! Tu Inteligencia+Maná ($playerPower) supera al rival ($monsterPower): contrarrestas su hechizo.');
        } else {
          hit = true;
          _addLog('🌀 ¡Choque mágico! El Inteligencia+Maná del rival ($monsterPower) supera al tuyo ($playerPower): su hechizo te alcanza.');
        }
      }

      if (hit) {
        _flashHit('player');
        _playEffect(ability.animationStyle, ability.elementType, 'player');
        var dmg = max(1, ability.baseDamage + attributeModifier(m.stats.intelligence) - c.totalDefense);
        dmg = (dmg * effectiveness).round().clamp(1, 999999);
        c.currentHp = (c.currentHp - dmg).clamp(0, c.maxHp);
        _addLog('🩸 Te golpea. Daño: $dmg (HP: ${c.currentHp}/${c.maxHp})');
      } else {
        _addLog('🛡️ Esquivas el ataque.');
      }
    } else {
      final roll = DiceRoller.rollD20(modifier: attributeModifier(m.stats.dexterity));
      final hit = roll.total >= _playerAC;
      _addLog('👹 ${m.name} ataca: d20(${roll.individualRolls.first}) + ${attributeModifier(m.stats.dexterity)} = ${roll.total} vs tu CA $_playerAC');
      if (hit) {
        _flashHit('player');
        _playEffect('slash', m.elementType, 'player');
        final effectiveness = elementEffectiveness(m.elementType, 'Neutral');
        var dmg = max(1, m.damage + attributeModifier(m.stats.strength) - c.totalDefense);
        dmg = (dmg * effectiveness).round().clamp(1, 999999);
        c.currentHp = (c.currentHp - dmg).clamp(0, c.maxHp);
        _addLog('🩸 Te golpea. Daño: $dmg (HP: ${c.currentHp}/${c.maxHp})');
      } else {
        _addLog('🛡️ Esquivas el ataque.');
      }
    }

    _lastPlayerUsedAbility = false;
    _lastPlayerAbilityRollTotal = null;
    widget.onCharacterChanged();
    widget.onMonsterChanged();
    if (c.currentHp <= 0) {
      _endCombat(victory: false, fled: false);
    }
  }

  Future<void> _handleVictory() async {
    final xp = m.level * 20;
    final levelsGained = c.addXp(xp);
    _addLog('🏆 ¡Derrotaste a ${m.name}! +$xp XP.');
    if (levelsGained > 0) {
      _addLog('⭐ ¡Subiste $levelsGained nivel(es)! Ahora eres nivel ${c.level}.');
    }

    for (final drop in m.drops) {
      final roll = DiceRoller.rollD20();
      if (roll.total >= 11) {
        final quality = QualityTable.qualityFromRoll(roll.total);
        final isGear = drop.category == ItemCategory.weapon || drop.category == ItemCategory.armor;
        final shouldRandomize = isGear && drop.description == 'RANDOMIZE_ON_LOOT';
        final qualityMultiplier = QualityTable.tiers.indexOf(quality) + 1; // 1..5
        final randomDamage = shouldRandomize ? drop.damage + _rand.nextInt(qualityMultiplier * 2 + 1) : drop.damage;
        final randomDefense = shouldRandomize ? drop.defense + _rand.nextInt(qualityMultiplier * 2 + 1) : drop.defense;
        Map<String, int> randomBonuses = Map.of(drop.statBonuses);
        if (shouldRandomize && randomBonuses.isNotEmpty) {
          randomBonuses = randomBonuses.map((k, v) => MapEntry(k, v + _rand.nextInt(qualityMultiplier)));
        }
        final looted = GameItem(
          id: '${drop.id}_${DateTime.now().microsecondsSinceEpoch}',
          name: drop.name,
          category: drop.category,
          quality: quality,
          quantity: 1,
          recoveryStat: drop.recoveryStat,
          recoveryPercent: drop.recoveryPercent,
          recoveryFixedAmount: drop.recoveryFixedAmount,
          damage: randomDamage,
          defense: randomDefense,
          levelRequirement: drop.levelRequirement,
          durability: drop.maxDurability,
          maxDurability: drop.maxDurability,
          statBonuses: randomBonuses,
        );
        c.addItemToInventory(looted);
        final bonusText = randomBonuses.isNotEmpty ? ' (${randomBonuses.entries.map((e) => "${e.key} +${e.value}").join(", ")})' : '';
        _addLog('🎁 Obtienes: ${looted.name} ($quality)$bonusText — tirada ${roll.total}');
      }
    }
    widget.onCharacterChanged();
    widget.onMonsterChanged();
    _endCombat(victory: true, fled: false);
  }

  void _endCombat({required bool victory, required bool fled}) {
    setState(() {
      _combatOver = true;
      _victory = victory;
      _busy = false;
    });
  }

  void _showTypeChart() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tabla de tipos'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Cada tipo es fuerte contra el siguiente (x2 daño) y débil contra el anterior (x0.5):', style: TextStyle(fontSize: 12.5)),
              const SizedBox(height: 10),
              const Text('🔥 Fuego → 🌿 Planta → 💧 Agua → 🔥 Fuego', style: TextStyle(fontSize: 13)),
              const Text('🪨 Tierra → 💨 Aire → ✨ Luz → 🌑 Oscuridad → 🪨 Tierra', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              const Text('⚪ Neutral no tiene ventajas ni desventajas.', style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final usableItems = c.inventory.where((i) => i.isUsable && !i.isEquipable).toList();
    final combatAbilities = c.abilities.where((a) => a.unlocked && a.baseDamage > 0).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Combate: ${c.name} vs ${m.name}'),
        actions: [
          IconButton(icon: const Icon(Icons.grid_view), tooltip: 'Tabla de tipos', onPressed: _showTypeChart),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(child: _combatantBars('player', c.name, c.currentHp, c.maxHp, c.currentMana, c.maxMana, Colors.blue)),
                    const SizedBox(width: 12),
                    Expanded(child: _combatantBars('monster', m.name, m.currentHp, m.maxHp, m.currentMana, m.maxMana, Colors.red)),
                  ],
                ),
                if (_activeEffect != null)
                  Align(
                    alignment: _activeEffectTarget == 'player' ? Alignment.centerLeft : Alignment.centerRight,
                    child: CombatEffectView(
                      key: UniqueKey(),
                      style: _activeEffect!,
                      elementType: _activeEffectElement,
                      size: 120,
                      onDone: _clearEffect,
                    ),
                  ),
              ],
            ),
          ),
          if (!_combatOver)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'Crítico: ${_critThreshold}+ natural (racha ${c.critStreak}) · Tu CA $_playerAC · CA rival $_monsterAC',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const Divider(),
          Expanded(
            child: AnimatedBuilder(
              animation: _hitAnim,
              builder: (context, child) {
                final shake = sin(_hitAnim.value * pi * 6) * (1 - _hitAnim.value) * 6;
                return Transform.translate(offset: Offset(shake, 0), child: child);
              },
              child: ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _log.length,
                itemBuilder: (ctx, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(_log[i], style: const TextStyle(fontSize: 13)),
                ),
              ),
            ),
          ),
          if (_combatOver)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(
                    _victory ? '¡Victoria!' : 'Combate terminado',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Volver')),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _playerAttack,
                          icon: const Icon(Icons.gavel),
                          label: const Text('Atacar'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _flee,
                          icon: const Icon(Icons.directions_run),
                          label: const Text('Huir'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_busy || combatAbilities.isEmpty)
                              ? null
                              : () => _showPicker(
                                    'Elegir habilidad',
                                    combatAbilities
                                        .map((a) => ListTile(
                                              title: Text(a.name),
                                              subtitle: Text('${a.elementType} • ${a.baseDamage} dmg • ${a.manaCost} maná'),
                                              onTap: () {
                                                Navigator.pop(context);
                                                _playerUseAbility(a);
                                              },
                                            ))
                                        .toList(),
                                  ),
                          icon: const Icon(Icons.auto_fix_high),
                          label: const Text('Habilidad'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_busy || usableItems.isEmpty)
                              ? null
                              : () => _showPicker(
                                    'Elegir objeto',
                                    usableItems
                                        .map((it) => ListTile(
                                              title: Text('${it.name} x${it.quantity}'),
                                              onTap: () {
                                                Navigator.pop(context);
                                                _useItemInCombat(it);
                                              },
                                            ))
                                        .toList(),
                                  ),
                          icon: const Icon(Icons.inventory_2),
                          label: const Text('Objeto'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _showPicker(String title, List<Widget> tiles) {
    return showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(padding: const EdgeInsets.all(12), child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            if (tiles.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No hay opciones disponibles.')),
            ...tiles,
          ],
        ),
      ),
    );
  }

  Widget _combatantBars(String targetKey, String name, int hp, int maxHp, int mana, int maxMana, Color color) {
    final hpPct = maxHp == 0 ? 0.0 : hp / maxHp;
    final manaPct = maxMana == 0 ? 0.0 : mana / maxMana;
    return AnimatedBuilder(
      animation: _flashAnim,
      builder: (context, child) {
        final active = _flashTarget == targetKey;
        final intensity = active ? (1 - _flashAnim.value) : 0.0;
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: intensity * 0.35),
            borderRadius: BorderRadius.circular(10),
          ),
          child: child,
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(value: hpPct.clamp(0, 1), color: color, minHeight: 7),
          ),
          const SizedBox(height: 2),
          Text('$hp/$maxHp HP', style: const TextStyle(fontSize: 11)),
          if (maxMana > 0) ...[
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(value: manaPct.clamp(0, 1), color: Colors.indigo, minHeight: 6),
            ),
            const SizedBox(height: 2),
            Text('$mana/$maxMana Maná', style: const TextStyle(fontSize: 10.5)),
          ],
        ],
      ),
    );
  }
}
