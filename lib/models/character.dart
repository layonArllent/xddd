import 'ability.dart';
import 'item.dart';
import 'journal_entry.dart';
import 'body_status.dart';

class Stats {
  int strength;
  int dexterity;
  int constitution;
  int intelligence;
  int wisdom;
  int charisma;
  // Velocidad (VEL): 7ma estadística base, sumada a partir del sistema racial
  // "principal" (ver kPredefinedRaces en race.dart). Se guarda por defecto en
  // 10 igual que el resto, así que no rompe personajes/monstruos guardados
  // antes de que existiera este campo.
  int speed;
  // Estadísticas adicionales definidas libremente por el usuario (ej. "Suerte",
  // "Percepción"): se pueden agregar o quitar tipos en cualquier momento sin
  // afectar las 6 estadísticas base que mueven las fórmulas del juego.
  Map<String, int> customStats;

  Stats({
    this.strength = 10,
    this.dexterity = 10,
    this.constitution = 10,
    this.intelligence = 10,
    this.wisdom = 10,
    this.charisma = 10,
    this.speed = 10,
    Map<String, int>? customStats,
  }) : customStats = customStats ?? {};

  Map<String, dynamic> toJson() => {
        'strength': strength,
        'dexterity': dexterity,
        'constitution': constitution,
        'intelligence': intelligence,
        'wisdom': wisdom,
        'charisma': charisma,
        'speed': speed,
        'customStats': customStats,
      };

  factory Stats.fromJson(Map<String, dynamic> json) => Stats(
        strength: json['strength'] ?? 10,
        dexterity: json['dexterity'] ?? 10,
        constitution: json['constitution'] ?? 10,
        intelligence: json['intelligence'] ?? 10,
        wisdom: json['wisdom'] ?? 10,
        charisma: json['charisma'] ?? 10,
        speed: json['speed'] ?? 10,
        customStats: (json['customStats'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
      );
}

// Convierte un valor de atributo en su modificador, con la fórmula estándar
// usada en la mayoría de juegos de rol de mesa (D&D y similares):
// modificador = floor((valor - 10) / 2). Con 10 de atributo el modificador es 0.
int attributeModifier(int score) => ((score - 10) / 2).floor();

class Character {
  String id;
  String name;
  String? imagePath;
  String? className;
  // Segunda clase (multiclase): aporta puntos de atributo extra cada nivel,
  // además de los de la clase principal. Totalmente personalizable.
  String? secondaryClassName;
  int secondaryStatPointsPerLevel;
  // Cuántos puntos de atributo otorga la clase principal por nivel (por
  // defecto 3; se copia desde CharacterClass.statPointsPerLevel al crear).
  int statPointsPerLevel;
  int level;
  int xp;
  int xpToNextLevel;

  // HP y Maná "base": lo que se gana de forma fija al subir de nivel,
  // sin contar el bono de atributos. El máximo real (maxHp / maxMana)
  // se calcula sumando el modificador de Constitución/Inteligencia.
  int baseHp;
  int currentHp;
  int baseMana;
  int currentMana;
  // Barra de energía/estamina: comparte el mismo motor que el HP (ambas
  // escalan con Constitución) por eso están "emparejadas". Se gasta con
  // acciones físicas y, si no alcanza, el sobrante se descuenta del HP.
  int baseStamina;
  int currentStamina;

  Stats stats;
  List<Ability> abilities;
  List<GameItem> inventory;
  // Racha de aciertos críticos consecutivos: sube la probabilidad de crítico
  // (usado por el sistema de combate en la fase 2).
  int critStreak;

  // Puntos sin asignar que el jugador reparte manualmente entre atributos.
  int availableStatPoints;
  // Puntos sin gastar para desbloquear nodos del árbol de habilidades.
  int availableAbilityPoints;
  // Cuántos "incrementos" de 2 puntos se compraron con spendStatPoint por
  // cada atributo (ej. {"strength": 2}). Se usa para que refundStatPoint solo
  // pueda devolver puntos realmente comprados por el jugador, y no puntos
  // base de la raza/clase (evita el exploit de bajar-y-subir para farmear
  // puntos infinitos).
  Map<String, int> statPointsSpent;

  List<JournalEntry> journal;
  BodyStatus bodyStatus;

  // --- Economía (sistema de Moneda: Corona de Hierro) ---
  // Guardado siempre en Monedas de Cobre (la unidad más pequeña) para evitar
  // errores de redondeo entre denominaciones. Ver lib/data/currency.dart para
  // las equivalencias (100 cobre = 1 CI, 100 CI = 1 CP, 100 CP = 1 CO) y para
  // formatear este valor como texto legible.
  int copperCoins;

  Character({
    required this.id,
    required this.name,
    this.imagePath,
    this.className,
    this.secondaryClassName,
    this.secondaryStatPointsPerLevel = 0,
    this.statPointsPerLevel = 3,
    this.level = 1,
    this.xp = 0,
    this.xpToNextLevel = 100,
    this.baseHp = 20,
    int? currentHp,
    this.baseMana = 10,
    int? currentMana,
    this.baseStamina = 15,
    int? currentStamina,
    Stats? stats,
    List<Ability>? abilities,
    List<GameItem>? inventory,
    this.critStreak = 0,
    this.availableStatPoints = 0,
    this.availableAbilityPoints = 0,
    Map<String, int>? statPointsSpent,
    List<JournalEntry>? journal,
    BodyStatus? bodyStatus,
    this.copperCoins = 0,
  })  : stats = stats ?? Stats(),
        abilities = abilities ?? [],
        inventory = inventory ?? [],
        journal = journal ?? [],
        bodyStatus = bodyStatus ?? BodyStatus(),
        statPointsSpent = statPointsSpent ?? {},
        currentHp = currentHp ?? (baseHp + attributeModifier((stats ?? Stats()).constitution) * level),
        currentMana = currentMana ?? (baseMana + attributeModifier((stats ?? Stats()).intelligence) * level),
        currentStamina = currentStamina ?? (baseStamina + attributeModifier((stats ?? Stats()).constitution) * level);

  // --- Modificadores de atributo (norma estándar de juegos de rol) ---
  // Usan las estadísticas EFECTIVAS: base + bonos de armas/armaduras equipadas,
  // así que equipar objeto realmente cambia los modificadores del personaje.
  int get strengthModifier => attributeModifier(effectiveStats.strength);
  int get dexterityModifier => attributeModifier(effectiveStats.dexterity);
  int get constitutionModifier => attributeModifier(effectiveStats.constitution);
  int get intelligenceModifier => attributeModifier(effectiveStats.intelligence);
  int get wisdomModifier => attributeModifier(effectiveStats.wisdom);
  int get charismaModifier => attributeModifier(effectiveStats.charisma);
  int get speedModifier => attributeModifier(effectiveStats.speed);

  // Estadísticas base + la suma de bonos de todo el equipo actualmente equipado.
  Stats get effectiveStats {
    final s = Stats(
      strength: stats.strength,
      dexterity: stats.dexterity,
      constitution: stats.constitution,
      intelligence: stats.intelligence,
      wisdom: stats.wisdom,
      charisma: stats.charisma,
      speed: stats.speed,
    );
    for (final item in inventory) {
      if (!item.equipped || item.isBroken) continue;
      item.statBonuses.forEach((key, value) {
        switch (key) {
          case 'strength': s.strength += value; break;
          case 'dexterity': s.dexterity += value; break;
          case 'constitution': s.constitution += value; break;
          case 'intelligence': s.intelligence += value; break;
          case 'wisdom': s.wisdom += value; break;
          case 'charisma': s.charisma += value; break;
          case 'speed': s.speed += value; break;
        }
      });
    }
    return s;
  }

  // --- Economía ---
  // Añade monedas (en Monedas de Cobre) a la bolsa del personaje, p.ej. al
  // vender un material en el mercado.
  void addCopper(int amount) {
    if (amount <= 0) return;
    copperCoins += amount;
  }

  // Intenta gastar monedas (en Monedas de Cobre). Devuelve false y no
  // modifica nada si no alcanza el saldo.
  bool spendCopper(int amount) {
    if (amount <= 0 || copperCoins < amount) return false;
    copperCoins -= amount;
    return true;
  }

  // Vende un material del inventario al Precio de Venta al Mercado indicado
  // (en CI, Corona de Hierro) y acredita el equivalente en cobre. Elimina o
  // reduce la cantidad según corresponda.
  int sellMaterial(GameItem item, int unitPriceCI, {int count = 1}) {
    count = count.clamp(1, item.quantity <= 0 ? 1 : item.quantity);
    final earnedCopper = unitPriceCI * 100 * count;
    addCopper(earnedCopper);
    adjustItemQuantity(item, -count);
    return earnedCopper;
  }

  // Daño extra del arma equipada (0 si no hay ninguna, o si se rompió).
  int get equippedWeaponDamage {
    final w = inventory.where((i) => i.category == ItemCategory.weapon && i.equipped && !i.isBroken);
    return w.isEmpty ? 0 : w.first.damage;
  }

  // Defensa extra de la armadura equipada (0 si no hay ninguna, o si se rompió).
  int get equippedArmorDefense {
    final a = inventory.where((i) => i.category == ItemCategory.armor && i.equipped && !i.isBroken);
    return a.isEmpty ? 0 : a.first.defense;
  }

  // Equipa un arma o armadura: desequipa cualquier otra de la misma categoría
  // (un arma y una armadura a la vez, como en la mayoría de juegos de rol) y
  // respeta el requisito de nivel.
  String? equipItem(GameItem item) {
    if (!item.isEquipable) return 'Ese objeto no se puede equipar.';
    if (item.isBroken) return '${item.name} está roto y no se puede equipar.';
    if (item.levelRequirement > level) return 'Necesitas nivel ${item.levelRequirement} para equipar ${item.name}.';
    for (final other in inventory) {
      if (other.category == item.category && other.equipped) other.equipped = false;
    }
    item.equipped = true;
    _clampCurrentToMax();
    return null;
  }

  void unequipItem(GameItem item) {
    item.equipped = false;
    _clampCurrentToMax();
  }

  // "Usa" un arma o armadura en combate: gasta 1 punto de durabilidad en vez
  // de una unidad del inventario (son de "uso múltiple"). Si llega a 0 se
  // rompe y se desequipa automáticamente. Devuelve un mensaje de resultado.
  String useDurabilityItem(GameItem item) {
    if (!item.isDurabilityUsable) return '${item.name} no tiene más usos.';
    item.durability -= 1;
    if (item.durability <= 0) {
      item.equipped = false;
      _clampCurrentToMax();
      return '¡${item.name} se ha roto tras su último uso!';
    }
    return '${item.name}: ${item.durability}/${item.maxDurability} usos restantes.';
  }

  // --- Estadísticas derivadas ---
  // Constitución aumenta el HP máximo real: cada punto de modificador de CON
  // suma esa cantidad de HP por nivel (igual que en D&D 5e).
  int get maxHp => (baseHp + constitutionModifier * level).clamp(1, 999999);
  // Inteligencia aumenta el Maná máximo, siguiendo la misma lógica.
  int get maxMana => (baseMana + intelligenceModifier * level).clamp(0, 999999);
  // La estamina está "emparejada" al HP: usa el mismo modificador (Constitución).
  int get maxStamina => (baseStamina + constitutionModifier * level).clamp(0, 999999);

  // --- Sinergias de atributos ---
  // Al estilo de la "sinergia de habilidades" de D&D 3.5 / bonos combinados de
  // otros RPGs: cuando dos atributos relacionados son ambos altos (modificador
  // +2 o más, es decir 14+), se otorga un pequeño bono extra a una estadística
  // de apoyo. Esto premia builds combinadas en vez de un solo atributo puro.
  static const int _synergyThreshold = 2;
  bool get hasMartialSynergy => strengthModifier >= _synergyThreshold && constitutionModifier >= _synergyThreshold; // Fuerza + Constitución
  bool get hasPrecisionSynergy => dexterityModifier >= _synergyThreshold && intelligenceModifier >= _synergyThreshold; // Destreza + Inteligencia
  bool get hasLeadershipSynergy => wisdomModifier >= _synergyThreshold && charismaModifier >= _synergyThreshold; // Sabiduría + Carisma

  // Estadísticas de apoyo, listas para el sistema de combate (fase 3),
  // ya incluyendo el bono de sinergia y el equipo actualmente equipado:
  int get initiativeBonus => dexterityModifier + (hasPrecisionSynergy ? 1 : 0); // orden de turno / esquiva
  int get physicalDamageBonus => strengthModifier + (hasMartialSynergy ? 1 : 0) + equippedWeaponDamage; // daño cuerpo a cuerpo
  int get spellDamageBonus => intelligenceModifier + (hasPrecisionSynergy ? 1 : 0); // daño de hechizos
  int get manaRegenBonus => wisdomModifier + (hasLeadershipSynergy ? 1 : 0); // regeneración de maná por turno
  int get persuasionBonus => charismaModifier + (hasLeadershipSynergy ? 1 : 0); // tiradas sociales / precios
  // Bono directo de "resistencia" de la sinergia marcial (aguante extra en combate).
  int get resilienceBonus => hasMartialSynergy ? 1 : 0;
  // Defensa total: la armadura equipada más el bono de Constitución.
  int get totalDefense => equippedArmorDefense + constitutionModifier.clamp(0, 999);

  void _clampCurrentToMax() {
    currentHp = currentHp.clamp(0, maxHp);
    currentMana = currentMana.clamp(0, maxMana);
    currentStamina = currentStamina.clamp(0, maxStamina);
  }

  // --- Calculadora rápida de costo de acción ---
  // El usuario solo indica el costo (un número) y esta función lo resta de
  // la barra de estamina; si la estamina no alcanza, el sobrante se
  // descuenta directamente del HP (y viceversa si se pide gastar del HP
  // primero) — así quedan "emparejadas": una sostiene a la otra.
  // Devuelve un resumen de qué se gastó de dónde.
  String spendActionCost(int cost, {bool fromStaminaFirst = true}) {
    if (cost <= 0) return 'Costo inválido.';
    int remaining = cost;
    int staminaSpent = 0;
    int hpSpent = 0;

    if (fromStaminaFirst) {
      staminaSpent = remaining.clamp(0, currentStamina);
      currentStamina -= staminaSpent;
      remaining -= staminaSpent;
      if (remaining > 0) {
        hpSpent = remaining.clamp(0, currentHp);
        currentHp -= hpSpent;
        remaining -= hpSpent;
      }
    } else {
      hpSpent = remaining.clamp(0, currentHp);
      currentHp -= hpSpent;
      remaining -= hpSpent;
      if (remaining > 0) {
        staminaSpent = remaining.clamp(0, currentStamina);
        currentStamina -= staminaSpent;
        remaining -= staminaSpent;
      }
    }

    _clampCurrentToMax();

    if (remaining > 0) {
      return 'Costo $cost: solo se pudo cubrir ${cost - remaining} (energía y HP agotados). $remaining sin cubrir.';
    }
    final parts = <String>[];
    if (staminaSpent > 0) parts.add('$staminaSpent de energía');
    if (hpSpent > 0) parts.add('$hpSpent de HP');
    return 'Costo $cost cubierto: ${parts.join(' + ')}.';
  }

  // Añade experiencia y sube de nivel las veces que haga falta.
  // Devuelve cuántos niveles subió (útil para mostrar una animación/aviso).
  int addXp(int amount) {
    xp += amount;
    int levelsGained = 0;
    while (xp >= xpToNextLevel) {
      xp -= xpToNextLevel;
      level++;
      levelsGained++;
      _applyLevelUpBonus();
      xpToNextLevel = (xpToNextLevel * 1.25).round();
    }
    return levelsGained;
  }

  void _applyLevelUpBonus() {
    // Al subir de nivel: sube el HP/Maná base fijo y se otorgan puntos para
    // que el jugador decida en qué invertirlos (atributos y árbol de habilidades).
    // El HP/Maná real ya sube también según el modificador de CON/INT vigente.
    baseHp += 2;
    baseMana += 1;
    baseStamina += 2;
    availableStatPoints += statPointsPerLevel + secondaryStatPointsPerLevel;
    availableAbilityPoints += 1;
    currentHp = maxHp;
    currentMana = maxMana;
    currentStamina = maxStamina;
  }

  // Gasta puntos disponibles para subir un atributo. Sigue la norma de "cada
  // 2 puntos de atributo suben 1 la estadística" (como el sistema de compra
  // por puntos de muchos RPG). Devuelve false si no hay puntos suficientes.
  static const int costPerStatIncrease = 2;

  bool spendStatPoint(String statKey, void Function() applyIncrement) {
    if (availableStatPoints < costPerStatIncrease) return false;
    availableStatPoints -= costPerStatIncrease;
    statPointsSpent[statKey] = (statPointsSpent[statKey] ?? 0) + 1;
    applyIncrement();
    _clampCurrentToMax();
    return true;
  }

  // Retira un punto ya invertido en un atributo y devuelve sus 2 puntos al
  // pool. Solo se puede hacer sobre puntos que el jugador realmente compró
  // con spendStatPoint para ese mismo atributo (nunca sobre el valor base de
  // la raza/clase): si no, se podría bajar un atributo y volver a subirlo
  // para farmear puntos infinitos. Devuelve false si no hay nada que reembolsar.
  bool refundStatPoint(String statKey, void Function() applyDecrement) {
    final spent = statPointsSpent[statKey] ?? 0;
    if (spent <= 0) return false;
    statPointsSpent[statKey] = spent - 1;
    applyDecrement();
    availableStatPoints += costPerStatIncrease;
    _clampCurrentToMax();
    return true;
  }

  // Añade un objeto al inventario. Si la categoría se apila (pociones, comida,
  // materiales) y ya existe un objeto idéntico (mismo nombre+categoría+calidad),
  // suma la cantidad en vez de crear una entrada nueva.
  void addItemToInventory(GameItem item) {
    if (item.category.stacksByDefault) {
      final existing = inventory.where(
        (i) => i.name == item.name && i.category == item.category && i.quality == item.quality,
      );
      if (existing.isNotEmpty) {
        existing.first.quantity += item.quantity;
        return;
      }
    }
    inventory.add(item);
  }

  // Ajusta manualmente la cantidad de un objeto apilable (ej. "encontré otra
  // poción"): delta positivo la aumenta, negativo la reduce. Si llega a 0 se
  // elimina del inventario.
  void adjustItemQuantity(GameItem item, int delta) {
    item.quantity += delta;
    if (item.quantity <= 0) inventory.remove(item);
  }

  // Usa un objeto del inventario `count` veces de una sola vez (por ejemplo,
  // beber 3 pociones seguidas). Aplica su efecto (recuperar HP/Maná u otorgar
  // una habilidad) y lo consume según corresponda. Devuelve un mensaje
  // describiendo el resultado, o null si el objeto no es usable.
  String? useItem(GameItem item, {int count = 1}) {
    if (!item.isUsable) return null;
    count = count.clamp(1, item.quantity <= 0 ? 1 : item.quantity);

    String? message;

    if (item.grantsAbility != null) {
      final added = useAbilityGrantingItem(item);
      return added
          ? '¡Se añadió "${item.grantsAbility?.name}" al árbol de habilidades!'
          : 'Ya tienes "${item.grantsAbility?.name}" — el objeto se consumió sin duplicarla.';
    }

    if (item.statusImmunity != null) {
      final removed = bodyStatus.effects.where((e) => e.name.toLowerCase() == item.statusImmunity!.toLowerCase()).toList();
      bodyStatus.effects.removeWhere((e) => e.name.toLowerCase() == item.statusImmunity!.toLowerCase());
      message = removed.isNotEmpty
          ? '${item.name}: cura "${item.statusImmunity}"'
          : '${item.name}: inmune a "${item.statusImmunity}" (no tenías ese efecto activo)';
    }

    if (item.recoveryStat != RecoveryStat.none && (item.recoveryPercent > 0 || item.recoveryFixedAmount > 0)) {
      if (item.recoveryStat == RecoveryStat.hp) {
        final amount = (item.recoveryFixedAmount > 0
                ? item.recoveryFixedAmount
                : (maxHp * item.recoveryPercent / 100).round()) *
            count;
        currentHp = (currentHp + amount).clamp(0, maxHp);
        message = '${item.name} x$count: +$amount HP';
      } else if (item.recoveryStat == RecoveryStat.mana) {
        final amount = (item.recoveryFixedAmount > 0
                ? item.recoveryFixedAmount
                : (maxMana * item.recoveryPercent / 100).round()) *
            count;
        currentMana = (currentMana + amount).clamp(0, maxMana);
        message = '${item.name} x$count: +$amount Maná';
      } else if (item.recoveryStat == RecoveryStat.stamina) {
        final amount = (item.recoveryFixedAmount > 0
                ? item.recoveryFixedAmount
                : (maxStamina * item.recoveryPercent / 100).round()) *
            count;
        currentStamina = (currentStamina + amount).clamp(0, maxStamina);
        message = '${item.name} x$count: +$amount Energía';
      }
    }

    // Consumir las unidades usadas (a menos que el objeto esté marcado como
    // reutilizable / no se agote, es decir isSingleUse == false).
    if (item.isSingleUse) {
      item.quantity -= count;
      if (item.quantity <= 0) inventory.remove(item);
    }

    return message;
  }


  bool unlockAbility(Ability ability) {
    if (ability.unlocked) return false;
    if (availableAbilityPoints < ability.pointCost) return false;
    if (ability.prerequisiteId != null) {
      final prereq = abilities.where((a) => a.id == ability.prerequisiteId);
      if (prereq.isEmpty || !prereq.first.unlocked) return false;
    }
    availableAbilityPoints -= ability.pointCost;
    ability.unlocked = true;
    return true;
  }

  // Usa un objeto del inventario que otorga una habilidad: la añade al árbol
  // ya desbloqueada (sin gastar puntos de habilidad) y consume 1 unidad del objeto.
  // Si ya existe una habilidad con el mismo nombre, no la duplica (solo
  // consume el objeto). Devuelve true si se pudo aplicar.
  bool useAbilityGrantingItem(GameItem item) {
    if (item.grantsAbility == null) return false;
    final alreadyHas = abilities.any((a) => a.name.toLowerCase() == item.grantsAbility!.name.toLowerCase());
    if (!alreadyHas) {
      final granted = item.grantsAbility!.copyWith(
        id: '${item.id}_${DateTime.now().microsecondsSinceEpoch}',
        unlocked: true,
      );
      abilities.add(granted);
    }
    item.quantity -= 1;
    if (item.quantity <= 0) inventory.remove(item);
    return !alreadyHas;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'className': className,
        'secondaryClassName': secondaryClassName,
        'secondaryStatPointsPerLevel': secondaryStatPointsPerLevel,
        'statPointsPerLevel': statPointsPerLevel,
        'level': level,
        'xp': xp,
        'xpToNextLevel': xpToNextLevel,
        'baseHp': baseHp,
        'currentHp': currentHp,
        'baseMana': baseMana,
        'currentMana': currentMana,
        'baseStamina': baseStamina,
        'currentStamina': currentStamina,
        'stats': stats.toJson(),
        'abilities': abilities.map((a) => a.toJson()).toList(),
        'inventory': inventory.map((i) => i.toJson()).toList(),
        'critStreak': critStreak,
        'availableStatPoints': availableStatPoints,
        'availableAbilityPoints': availableAbilityPoints,
        'statPointsSpent': statPointsSpent,
        'journal': journal.map((j) => j.toJson()).toList(),
        'bodyStatus': bodyStatus.toJson(),
        'copperCoins': copperCoins,
      };

  factory Character.fromJson(Map<String, dynamic> json) => Character(
        id: json['id'],
        name: json['name'],
        imagePath: json['imagePath'],
        className: json['className'],
        secondaryClassName: json['secondaryClassName'],
        secondaryStatPointsPerLevel: json['secondaryStatPointsPerLevel'] ?? 0,
        statPointsPerLevel: json['statPointsPerLevel'] ?? 3,
        level: json['level'] ?? 1,
        xp: json['xp'] ?? 0,
        xpToNextLevel: json['xpToNextLevel'] ?? 100,
        // Compatibilidad con guardados de versiones anteriores (maxHp/maxMana).
        baseHp: json['baseHp'] ?? json['maxHp'] ?? 20,
        currentHp: json['currentHp'],
        baseMana: json['baseMana'] ?? json['maxMana'] ?? 10,
        currentMana: json['currentMana'],
        baseStamina: json['baseStamina'] ?? 15,
        currentStamina: json['currentStamina'],
        stats: Stats.fromJson(json['stats'] ?? {}),
        abilities: (json['abilities'] as List? ?? [])
            .map((a) => Ability.fromJson(a))
            .toList(),
        inventory: (json['inventory'] as List? ?? [])
            .map((i) => GameItem.fromJson(i))
            .toList(),
        critStreak: json['critStreak'] ?? 0,
        availableStatPoints: json['availableStatPoints'] ?? 0,
        availableAbilityPoints: json['availableAbilityPoints'] ?? 0,
        statPointsSpent: (json['statPointsSpent'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
        journal: (json['journal'] as List? ?? [])
            .map((j) => JournalEntry.fromJson(j))
            .toList(),
        bodyStatus: BodyStatus.fromJson(json['bodyStatus']),
        copperCoins: json['copperCoins'] ?? 0,
      );
}
