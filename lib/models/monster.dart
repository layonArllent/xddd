import 'package:flutter/material.dart';
import 'ability.dart';
import 'character.dart'; // reutiliza Stats y attributeModifier
import 'item.dart';

// Categorías típicas de bestiario en juegos de rol, cada una con su icono.
enum MonsterCategory { beast, undead, humanoid, dragon, elemental, demon, construct, other }

extension MonsterCategoryMeta on MonsterCategory {
  String get label {
    switch (this) {
      case MonsterCategory.beast: return 'Bestia';
      case MonsterCategory.undead: return 'No-muerto';
      case MonsterCategory.humanoid: return 'Humanoide';
      case MonsterCategory.dragon: return 'Dragón';
      case MonsterCategory.elemental: return 'Elemental';
      case MonsterCategory.demon: return 'Demonio';
      case MonsterCategory.construct: return 'Constructo';
      case MonsterCategory.other: return 'Otro';
    }
  }

  IconData get icon {
    switch (this) {
      case MonsterCategory.beast: return Icons.pets;
      case MonsterCategory.undead: return Icons.dark_mode;
      case MonsterCategory.humanoid: return Icons.person;
      case MonsterCategory.dragon: return Icons.local_fire_department;
      case MonsterCategory.elemental: return Icons.bolt;
      case MonsterCategory.demon: return Icons.whatshot;
      case MonsterCategory.construct: return Icons.smart_toy;
      case MonsterCategory.other: return Icons.help_outline;
    }
  }
}

class Monster {
  String id;
  String name;
  String? imagePath;
  MonsterCategory category;
  int level;
  int maxHp;
  int currentHp;
  int maxMana;
  int currentMana;
  int damage;
  int defense;
  String elementType; // tipo elemental para la tabla de efectividad (ver item.dart)
  String description;
  Stats stats;
  List<Ability> abilities;

  // --- Rareza y slots de estadística ---
  // Común solo permite potenciar 1 atributo por encima del valor base (10);
  // a mayor rareza, más atributos se pueden potenciar libremente.
  String rarity; // usa las mismas categorías que QualityTable en item.dart
  Set<String> boostedStats; // qué claves de atributo ('strength', etc.) están "desbloqueadas" para subir de 10

  // --- Objetos que puede soltar al ser derrotado ---
  List<GameItem> drops;

  // Rango del monstruo dentro del compendio principal (ej. "F"). Informativo,
  // no afecta cálculos existentes si queda vacío.
  String rank;
  // Condición de aparición/activación de sus bonificaciones de rasgo (texto
  // libre, ej. "Al entrar en su territorio").
  String spawnCondition;

  static const Map<String, int> rarityStatSlots = {
    'Común': 1,
    'Poco Común': 2,
    'Raro': 3,
    'Épico': 4,
    'Legendario': 5,
  };

  int get statSlots => rarityStatSlots[rarity] ?? 1;

  // Intenta subir un atributo por encima de 10: si esa estadística ya está
  // "desbloqueada" (boosted) lo permite libremente; si no, solo lo permite
  // si aún quedan slots disponibles según la rareza (y consume uno).
  bool trySetStat(String key, int newValue, void Function(int) apply) {
    if (newValue <= 10) {
      apply(newValue);
      boostedStats.remove(key); // vuelve a la base, libera el slot
      return true;
    }
    if (boostedStats.contains(key) || boostedStats.length < statSlots) {
      boostedStats.add(key);
      apply(newValue);
      return true;
    }
    return false; // sin slots disponibles para potenciar un nuevo atributo
  }

  Monster({
    required this.id,
    required this.name,
    this.imagePath,
    this.category = MonsterCategory.beast,
    this.level = 1,
    this.maxHp = 10,
    int? currentHp,
    this.maxMana = 10,
    int? currentMana,
    this.damage = 5,
    this.defense = 0,
    this.elementType = 'Neutral',
    this.description = '',
    Stats? stats,
    List<Ability>? abilities,
    this.rarity = 'Común',
    Set<String>? boostedStats,
    List<GameItem>? drops,
    this.rank = '',
    this.spawnCondition = '',
  })  : stats = stats ?? Stats(),
        abilities = abilities ?? [],
        boostedStats = boostedStats ?? {},
        drops = drops ?? [],
        currentHp = currentHp ?? maxHp,
        currentMana = currentMana ?? maxMana;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imagePath': imagePath,
        'category': category.name,
        'level': level,
        'maxHp': maxHp,
        'currentHp': currentHp,
        'maxMana': maxMana,
        'currentMana': currentMana,
        'damage': damage,
        'defense': defense,
        'elementType': elementType,
        'description': description,
        'stats': stats.toJson(),
        'abilities': abilities.map((a) => a.toJson()).toList(),
        'rarity': rarity,
        'boostedStats': boostedStats.toList(),
        'drops': drops.map((d) => d.toJson()).toList(),
        'rank': rank,
        'spawnCondition': spawnCondition,
      };

  factory Monster.fromJson(Map<String, dynamic> json) => Monster(
        id: json['id'],
        name: json['name'],
        imagePath: json['imagePath'],
        category: MonsterCategory.values.firstWhere(
          (e) => e.name == json['category'],
          orElse: () => MonsterCategory.other,
        ),
        level: json['level'] ?? 1,
        maxHp: json['maxHp'] ?? 10,
        currentHp: json['currentHp'],
        maxMana: json['maxMana'] ?? 10,
        currentMana: json['currentMana'],
        damage: json['damage'] ?? 5,
        defense: json['defense'] ?? 0,
        elementType: json['elementType'] ?? 'Neutral',
        description: json['description'] ?? '',
        stats: Stats.fromJson(json['stats'] ?? {}),
        abilities: (json['abilities'] as List? ?? []).map((a) => Ability.fromJson(a)).toList(),
        rarity: json['rarity'] ?? 'Común',
        boostedStats: (json['boostedStats'] as List? ?? []).map((e) => e as String).toSet(),
        drops: (json['drops'] as List? ?? []).map((d) => GameItem.fromJson(d)).toList(),
        rank: json['rank'] ?? '',
        spawnCondition: json['spawnCondition'] ?? '',
      );
}
