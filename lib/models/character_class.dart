class CharacterClass {
  String id;
  String name;
  String description;
  // Bonos de atributo al elegir esta clase (se suman a los 10 base, o al valor
  // inicial configurado en initialStats si se definió uno).
  Map<String, int> statModifiers;
  // Valores iniciales explícitos por atributo (ej. {"strength": 14}), en vez
  // de partir siempre de 10. Si un atributo no está aquí, usa 10 + su bono.
  Map<String, int> initialStats;
  // Puntos de atributo libres que el jugador puede repartir a mano justo al
  // crear el personaje, además de los bonos/valores iniciales de la clase.
  int freeStatPoints;
  // Cuántos puntos de atributo otorga esta clase cada vez que se sube de
  // nivel (por defecto 3, pero cada clase puede definir el suyo).
  int statPointsPerLevel;
  bool isCustom; // false = viene predefinida con la app, true = creada por el usuario

  CharacterClass({
    required this.id,
    required this.name,
    this.description = '',
    Map<String, int>? statModifiers,
    Map<String, int>? initialStats,
    this.freeStatPoints = 0,
    this.statPointsPerLevel = 3,
    this.isCustom = true,
  })  : statModifiers = statModifiers ?? {},
        initialStats = initialStats ?? {};

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'statModifiers': statModifiers,
        'initialStats': initialStats,
        'freeStatPoints': freeStatPoints,
        'statPointsPerLevel': statPointsPerLevel,
        'isCustom': isCustom,
      };

  factory CharacterClass.fromJson(Map<String, dynamic> json) => CharacterClass(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        statModifiers: (json['statModifiers'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
        initialStats: (json['initialStats'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
        freeStatPoints: json['freeStatPoints'] ?? 0,
        statPointsPerLevel: json['statPointsPerLevel'] ?? 3,
        isCustom: json['isCustom'] ?? true,
      );
}

// Clases predefinidas típicas de juegos de rol, cada una con un pequeño
// enfoque de atributos para que se note la diferencia al elegirlas.
final List<CharacterClass> kPredefinedClasses = [
  CharacterClass(
    id: 'guerrero',
    name: 'Guerrero',
    description: 'Combatiente cuerpo a cuerpo resistente, fuerte en Fuerza y Constitución.',
    statModifiers: {'strength': 2, 'constitution': 2},
    isCustom: false,
  ),
  CharacterClass(
    id: 'mago',
    name: 'Mago',
    description: 'Lanzador de hechizos arcanos, depende de la Inteligencia.',
    statModifiers: {'intelligence': 3, 'constitution': -1},
    isCustom: false,
  ),
  CharacterClass(
    id: 'picaro',
    name: 'Pícaro',
    description: 'Ágil y sigiloso, se apoya en la Destreza y el Carisma.',
    statModifiers: {'dexterity': 2, 'charisma': 1},
    isCustom: false,
  ),
  CharacterClass(
    id: 'clerigo',
    name: 'Clérigo',
    description: 'Sanador y apoyo espiritual, fuerte en Sabiduría.',
    statModifiers: {'wisdom': 3},
    isCustom: false,
  ),
  CharacterClass(
    id: 'barbaro',
    name: 'Bárbaro',
    description: 'Furia y fuerza bruta por encima de todo.',
    statModifiers: {'strength': 3, 'intelligence': -1},
    isCustom: false,
  ),
  CharacterClass(
    id: 'bardo',
    name: 'Bardo',
    description: 'Encantador versátil que se apoya en el Carisma.',
    statModifiers: {'charisma': 3},
    isCustom: false,
  ),
];
