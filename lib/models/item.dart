import 'package:flutter/material.dart';
import 'ability.dart';

// Categorías estándar usadas en la mayoría de juegos de rol, cada una con su
// icono por defecto y su función típica:
// - weapon: inflige daño, puede tener requisito de nivel y durabilidad.
// - armor: aumenta la defensa / reduce el daño recibido.
// - potion: consumible que recupera HP o Maná (apilable).
// - scroll: consumible de un solo uso que otorga o activa una habilidad.
// - food: consumible menor, recuperación pequeña (apilable).
// - material: recurso de crafteo, no tiene acción de "usar".
// - questItem: objeto de misión/trama, no se consume.
// - keyItem: llave u objeto único que desbloquea algo.
// - misc: cualquier otra cosa sin efecto mecánico definido.
enum ItemCategory { weapon, armor, potion, scroll, food, material, questItem, keyItem, misc }

extension ItemCategoryMeta on ItemCategory {
  String get label {
    switch (this) {
      case ItemCategory.weapon: return 'Arma';
      case ItemCategory.armor: return 'Armadura';
      case ItemCategory.potion: return 'Poción';
      case ItemCategory.scroll: return 'Pergamino';
      case ItemCategory.food: return 'Comida';
      case ItemCategory.material: return 'Material';
      case ItemCategory.questItem: return 'Objeto de misión';
      case ItemCategory.keyItem: return 'Objeto clave';
      case ItemCategory.misc: return 'Misceláneo';
    }
  }

  IconData get icon {
    switch (this) {
      case ItemCategory.weapon: return Icons.gavel;
      case ItemCategory.armor: return Icons.shield;
      case ItemCategory.potion: return Icons.local_drink;
      case ItemCategory.scroll: return Icons.description;
      case ItemCategory.food: return Icons.restaurant;
      case ItemCategory.material: return Icons.diamond;
      case ItemCategory.questItem: return Icons.flag;
      case ItemCategory.keyItem: return Icons.key;
      case ItemCategory.misc: return Icons.inventory_2;
    }
  }

  // Si la categoría normalmente se puede "usar" (consumir / activar).
  bool get isUsable =>
      this == ItemCategory.potion || this == ItemCategory.scroll || this == ItemCategory.food;

  // Si la categoría se apila por defecto (varias unidades en un mismo slot).
  bool get stacksByDefault =>
      this == ItemCategory.potion || this == ItemCategory.food || this == ItemCategory.material;
}

// Qué estadística recupera un consumible al usarse.
enum RecoveryStat { hp, mana, stamina, none }

class GameItem {
  String id;
  String name;
  String description;
  ItemCategory category;
  String quality; // Común, Poco Común, Raro, Épico, Legendario
  int quantity;

  // --- Consumibles (pociones, comida, pergaminos) ---
  RecoveryStat recoveryStat;
  int recoveryPercent; // % de la estadística máxima que recupera al usarse (0 si usa cantidad fija)
  int recoveryFixedAmount; // cantidad fija que recupera (ej. "cura 20 HP"), tiene prioridad sobre el %
  bool isSingleUse; // si es true, siempre se gasta 1 unidad al usarlo
  String? statusImmunity; // nombre del efecto de estado al que este consumible da inmunidad/cura (ej. "Envenenado")

  // --- Armas ---
  int levelRequirement; // nivel mínimo del personaje para poder usarla
  int durability; // durabilidad actual = usos restantes antes de romperse
  int maxDurability; // durabilidad máxima (0 = indestructible / no aplica)
  int damage; // daño que inflige (arma)
  int defense; // defensa que otorga (armadura)
  String elementType; // tipo elemental del arma para la tabla de efectividad (ver kElementTypes)
  Map<String, int> statBonuses; // ej. {"strength": 2} atributos que aumenta al equiparla
  bool equipped; // solo aplica a armas y armaduras; sus bonos solo cuentan si está equipado

  // --- Sistema de Rango / Mercado (compendio principal, ver lib/data/) ---
  // Rango del objeto/material: F, E, D, C, B, A, S... (F = más básico). Se usa
  // sobre todo en materiales de crafteo y armas del compendio predefinido.
  String rank;
  // Sub-tipo de arma o herramienta (ej. "Filo", "Penetrante", "Contundente",
  // "Disparo", "Defensa", "Mejora"). Puramente descriptivo/informativo, no
  // rompe nada si queda vacío.
  String? weaponType;
  // Precio de venta al mercado / costo de mercado, en Coronas de Hierro (CI).
  // Ver lib/data/currency.dart para las equivalencias entre denominaciones.
  int marketPriceCI;
  // % de daño base adicional que otorga un arma (formato "daño porcentual" del
  // compendio principal), independiente del `damage` plano ya existente para
  // no romper el cálculo de combate actual.
  int damagePercentBonus;

  // Si no es null, al "usar" este objeto se añade esta habilidad directamente
  // al árbol del personaje ya desbloqueada, sin gastar puntos de habilidad,
  // y el objeto se consume (baja su cantidad en 1). Típico de pergaminos.
  Ability? grantsAbility;

  GameItem({
    required this.id,
    required this.name,
    this.description = '',
    required this.category,
    this.quality = 'Común',
    this.quantity = 1,
    this.recoveryStat = RecoveryStat.none,
    this.recoveryPercent = 0,
    this.recoveryFixedAmount = 0,
    this.statusImmunity,
    this.isSingleUse = true,
    this.levelRequirement = 0,
    this.durability = 0,
    this.maxDurability = 0,
    this.damage = 0,
    this.defense = 0,
    this.elementType = 'Neutral',
    Map<String, int>? statBonuses,
    this.equipped = false,
    this.grantsAbility,
    this.rank = '',
    this.weaponType,
    this.marketPriceCI = 0,
    this.damagePercentBonus = 0,
  }) : statBonuses = statBonuses ?? {};

  // Solo armas y armaduras se pueden equipar.
  bool get isEquipable => category == ItemCategory.weapon || category == ItemCategory.armor;
  // Si aún tiene usos/durabilidad disponibles (0 durabilidad máxima = indestructible).
  bool get isBroken => maxDurability > 0 && durability <= 0;

  // Si este objeto tiene alguna acción de "usar" disponible (consumir o activar).
  bool get isUsable =>
      grantsAbility != null ||
      (category.isUsable &&
          (recoveryPercent > 0 || recoveryFixedAmount > 0 || (recoveryStat != RecoveryStat.none && recoveryPercent > 0) || statusImmunity != null));
  // Armas/armaduras con durabilidad: cada uso gasta 1 punto de durabilidad en vez de una unidad.
  bool get isDurabilityUsable => isEquipable && maxDurability > 0 && !isBroken;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'category': category.name,
        'quality': quality,
        'quantity': quantity,
        'recoveryStat': recoveryStat.name,
        'recoveryPercent': recoveryPercent,
        'recoveryFixedAmount': recoveryFixedAmount,
        'statusImmunity': statusImmunity,
        'isSingleUse': isSingleUse,
        'levelRequirement': levelRequirement,
        'durability': durability,
        'maxDurability': maxDurability,
        'damage': damage,
        'defense': defense,
        'elementType': elementType,
        'statBonuses': statBonuses,
        'equipped': equipped,
        'grantsAbility': grantsAbility?.toJson(),
        'rank': rank,
        'weaponType': weaponType,
        'marketPriceCI': marketPriceCI,
        'damagePercentBonus': damagePercentBonus,
      };

  factory GameItem.fromJson(Map<String, dynamic> json) => GameItem(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        category: ItemCategory.values.firstWhere(
          (e) => e.name == (json['category'] ?? json['type']),
          orElse: () => ItemCategory.misc,
        ),
        quality: json['quality'] ?? 'Común',
        quantity: json['quantity'] ?? 1,
        recoveryStat: RecoveryStat.values.firstWhere(
          (e) => e.name == json['recoveryStat'],
          orElse: () => RecoveryStat.none,
        ),
        recoveryPercent: json['recoveryPercent'] ?? 0,
        recoveryFixedAmount: json['recoveryFixedAmount'] ?? 0,
        statusImmunity: json['statusImmunity'],
        isSingleUse: json['isSingleUse'] ?? true,
        levelRequirement: json['levelRequirement'] ?? 0,
        durability: json['durability'] ?? 0,
        maxDurability: json['maxDurability'] ?? 0,
        damage: json['damage'] ?? json['damageBonus'] ?? 0,
        defense: json['defense'] ?? 0,
        elementType: json['elementType'] ?? 'Neutral',
        statBonuses: (json['statBonuses'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
        equipped: json['equipped'] ?? false,
        grantsAbility: json['grantsAbility'] != null ? Ability.fromJson(json['grantsAbility']) : null,
        rank: json['rank'] ?? '',
        weaponType: json['weaponType'],
        marketPriceCI: json['marketPriceCI'] ?? 0,
        damagePercentBonus: json['damagePercentBonus'] ?? 0,
      );
}

// Tabla de calidad usada por el sistema de dados al obtener objetos (fase de combate).
class QualityTable {
  static const List<String> tiers = ['Común', 'Poco Común', 'Raro', 'Épico', 'Legendario'];

  static String qualityFromRoll(int roll) {
    if (roll >= 20) return 'Legendario';
    if (roll >= 16) return 'Épico';
    if (roll >= 11) return 'Raro';
    if (roll >= 6) return 'Poco Común';
    return 'Común';
  }
}

// Tabla básica de efectividad de tipos elementales, al estilo de los RPG
// modernos: cada tipo es fuerte contra uno y débil contra otro, formando dos
// triángulos + el tipo Neutral (siempre 1x, sin ventajas ni desventajas).
// Afecta el daño (x2 / x0.5), y da un pequeño extra de probabilidad de
// acierto/crítico cuando el ataque es "súper efectivo".
const List<String> kElementTypes = ['Fuego', 'Agua', 'Planta', 'Tierra', 'Aire', 'Luz', 'Oscuridad', 'Neutral'];

const Map<String, String> kElementStrongAgainst = {
  'Fuego': 'Planta',
  'Planta': 'Agua',
  'Agua': 'Fuego',
  'Tierra': 'Aire',
  'Aire': 'Luz',
  'Luz': 'Oscuridad',
  'Oscuridad': 'Tierra',
};

// Devuelve el multiplicador de daño de `attackerType` contra `defenderType`.
double elementEffectiveness(String attackerType, String defenderType) {
  if (attackerType == 'Neutral' || defenderType == 'Neutral') return 1.0;
  if (kElementStrongAgainst[attackerType] == defenderType) return 2.0;
  if (kElementStrongAgainst[defenderType] == attackerType) return 0.5;
  return 1.0;
}
