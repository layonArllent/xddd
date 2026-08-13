import 'character.dart';

// --- Sistema de Sinergias personalizadas ---
// Distinto de las sinergias de atributos fijas (hasMartialSynergy, etc. en
// character.dart): aquí el USUARIO define sus propias reglas de sinergia,
// combinando dos disparadores (dos tipos elementales entre habilidades
// desbloqueadas, o dos clases entre la principal/secundaria del personaje) que
// al cumplirse a la vez otorgan un bono configurable. Se guardan en disco con
// SynergyService igual que las clases personalizadas.

// Qué debe combinarse para activar la sinergia.
enum SynergyTriggerType { elemental, clase }

// Qué tipo de bono otorga la sinergia una vez activa.
enum SynergyEffectType { danioPorcentaje, atributo, hpMaximo, manaMaximo }

String synergyTriggerTypeLabel(SynergyTriggerType t) =>
    t == SynergyTriggerType.elemental ? 'Elemental (habilidades)' : 'Clases (principal + secundaria)';

String synergyEffectTypeLabel(SynergyEffectType t) {
  switch (t) {
    case SynergyEffectType.danioPorcentaje:
      return 'Daño elemental +%';
    case SynergyEffectType.atributo:
      return 'Bono a un atributo';
    case SynergyEffectType.hpMaximo:
      return 'HP máximo +';
    case SynergyEffectType.manaMaximo:
      return 'Maná máximo +';
  }
}

// Claves de atributo válidas para SynergyEffectType.atributo (mismas que Stats).
const List<String> kSynergyStatKeys = [
  'strength', 'dexterity', 'constitution', 'intelligence', 'wisdom', 'charisma', 'speed'
];

const Map<String, String> kSynergyStatLabels = {
  'strength': 'Fuerza',
  'dexterity': 'Destreza',
  'constitution': 'Constitución',
  'intelligence': 'Inteligencia',
  'wisdom': 'Sabiduría',
  'charisma': 'Carisma',
  'speed': 'Velocidad',
};

class Synergy {
  String id;
  String name;
  String description;
  SynergyTriggerType triggerType;
  // Los dos valores que deben cumplirse simultáneamente para activarla.
  // Si triggerType es elemental: dos nombres de kElementTypes (ver item.dart).
  // Si es clase: dos nombres de clase (no importa el orden entre principal/secundaria).
  String triggerA;
  String triggerB;
  SynergyEffectType effectType;
  // Solo aplica si effectType == atributo: cuál de kSynergyStatKeys recibe el bono.
  String? effectStat;
  // Magnitud del bono: puntos de atributo/HP/Maná, o porcentaje si es danioPorcentaje.
  int value;
  bool isCustom; // false = viene de ejemplo con la app, true = creada por el usuario

  Synergy({
    required this.id,
    required this.name,
    this.description = '',
    required this.triggerType,
    required this.triggerA,
    required this.triggerB,
    required this.effectType,
    this.effectStat,
    this.value = 1,
    this.isCustom = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'triggerType': triggerType.name,
        'triggerA': triggerA,
        'triggerB': triggerB,
        'effectType': effectType.name,
        'effectStat': effectStat,
        'value': value,
        'isCustom': isCustom,
      };

  factory Synergy.fromJson(Map<String, dynamic> json) => Synergy(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        triggerType: SynergyTriggerType.values.firstWhere(
          (t) => t.name == json['triggerType'],
          orElse: () => SynergyTriggerType.elemental,
        ),
        triggerA: json['triggerA'] ?? '',
        triggerB: json['triggerB'] ?? '',
        effectType: SynergyEffectType.values.firstWhere(
          (t) => t.name == json['effectType'],
          orElse: () => SynergyEffectType.atributo,
        ),
        effectStat: json['effectStat'],
        value: json['value'] ?? 1,
        isCustom: json['isCustom'] ?? true,
      );

  Synergy copyWith() => Synergy(
        id: id,
        name: name,
        description: description,
        triggerType: triggerType,
        triggerA: triggerA,
        triggerB: triggerB,
        effectType: effectType,
        effectStat: effectStat,
        value: value,
        isCustom: isCustom,
      );

  // Resumen corto legible del efecto, para listas y tarjetas.
  String get effectSummary {
    switch (effectType) {
      case SynergyEffectType.danioPorcentaje:
        return '+$value% de daño ($triggerA / $triggerB)';
      case SynergyEffectType.atributo:
        return '+$value ${kSynergyStatLabels[effectStat] ?? effectStat ?? ""}';
      case SynergyEffectType.hpMaximo:
        return '+$value HP máximo';
      case SynergyEffectType.manaMaximo:
        return '+$value Maná máximo';
    }
  }
}

// Un puñado de sinergias de ejemplo para que la pantalla no empiece vacía.
// No son especiales en el código: el usuario puede crear las suyas con la
// misma estructura exacta desde la pantalla de Sinergias.
final List<Synergy> kExampleSynergies = [
  Synergy(
    id: 'ej_fuego_aire',
    name: 'Tormenta de Fuego',
    description: 'Combinar habilidades de Fuego y Aire potencia el daño elemental.',
    triggerType: SynergyTriggerType.elemental,
    triggerA: 'Fuego',
    triggerB: 'Aire',
    effectType: SynergyEffectType.danioPorcentaje,
    value: 25,
    isCustom: false,
  ),
  Synergy(
    id: 'ej_guerrero_clerigo',
    name: 'Paladín',
    description: 'Multiclase Guerrero + Clérigo: la fe sostiene al cuerpo en combate.',
    triggerType: SynergyTriggerType.clase,
    triggerA: 'Guerrero',
    triggerB: 'Clérigo',
    effectType: SynergyEffectType.hpMaximo,
    value: 8,
    isCustom: false,
  ),
  Synergy(
    id: 'ej_mago_picaro',
    name: 'Trickster Arcano',
    description: 'Multiclase Mago + Pícaro: reflejos afinados por la magia.',
    triggerType: SynergyTriggerType.clase,
    triggerA: 'Mago',
    triggerB: 'Pícaro',
    effectType: SynergyEffectType.atributo,
    effectStat: 'dexterity',
    value: 2,
    isCustom: false,
  ),
];

// --- Evaluación sobre un personaje concreto ---

// True si ambos disparadores de la sinergia se cumplen a la vez en `c`.
bool isSynergyActive(Synergy s, Character c) {
  if (s.triggerA.isEmpty || s.triggerB.isEmpty || s.triggerA == s.triggerB) return false;
  if (s.triggerType == SynergyTriggerType.clase) {
    final classes = <String>{
      if (c.className != null) c.className!,
      if (c.secondaryClassName != null) c.secondaryClassName!,
    };
    return classes.contains(s.triggerA) && classes.contains(s.triggerB);
  } else {
    final unlockedElements = c.abilities.where((a) => a.unlocked).map((a) => a.elementType).toSet();
    return unlockedElements.contains(s.triggerA) && unlockedElements.contains(s.triggerB);
  }
}

// Todas las sinergias (predefinidas + personalizadas) actualmente activas para `c`.
List<Synergy> activeSynergiesFor(Character c, List<Synergy> all) =>
    all.where((s) => isSynergyActive(s, c)).toList();

// Suma de bonos de atributo otorgados por sinergias activas para un atributo dado.
int synergyStatBonus(Character c, List<Synergy> all, String statKey) {
  var total = 0;
  for (final s in activeSynergiesFor(c, all)) {
    if (s.effectType == SynergyEffectType.atributo && s.effectStat == statKey) {
      total += s.value;
    }
  }
  return total;
}

int synergyMaxHpBonus(Character c, List<Synergy> all) => activeSynergiesFor(c, all)
    .where((s) => s.effectType == SynergyEffectType.hpMaximo)
    .fold(0, (sum, s) => sum + s.value);

int synergyMaxManaBonus(Character c, List<Synergy> all) => activeSynergiesFor(c, all)
    .where((s) => s.effectType == SynergyEffectType.manaMaximo)
    .fold(0, (sum, s) => sum + s.value);

// Multiplicador de daño (1.0 = sin cambio) aplicable a un ataque de un tipo
// elemental dado, acumulando todas las sinergias de daño activas que lo incluyan.
double synergyDamageMultiplier(Character c, List<Synergy> all, String elementType) {
  var mult = 1.0;
  for (final s in activeSynergiesFor(c, all)) {
    if (s.effectType == SynergyEffectType.danioPorcentaje &&
        (s.triggerA == elementType || s.triggerB == elementType)) {
      mult += s.value / 100.0;
    }
  }
  return mult;
}
