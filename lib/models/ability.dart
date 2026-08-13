class Ability {
  String id;
  String name;
  String description;
  int baseDamage; // daño base si es una habilidad ofensiva (0 si es pasiva)
  int manaCost;

  // --- Árbol de habilidades ---
  int tier; // 1, 2, 3... nivel dentro del árbol
  String? prerequisiteId; // id de la habilidad que debe estar desbloqueada antes (null = raíz del árbol)
  bool unlocked; // si ya fue desbloqueada por el jugador
  int pointCost; // cuántos puntos de habilidad cuesta desbloquearla
  bool isTalent; // true = vive en la zona de Talentos del árbol, no en Habilidades
  String elementType; // tipo elemental para la tabla de efectividad (ver item.dart)
  String animationStyle; // qué animación procedural usar en combate (ver combat_effects.dart)

  Ability({
    required this.id,
    required this.name,
    required this.description,
    this.baseDamage = 0,
    this.manaCost = 0,
    this.tier = 1,
    this.prerequisiteId,
    this.unlocked = false,
    this.pointCost = 1,
    this.isTalent = false,
    this.elementType = 'Neutral',
    this.animationStyle = 'slash',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'baseDamage': baseDamage,
        'manaCost': manaCost,
        'tier': tier,
        'prerequisiteId': prerequisiteId,
        'unlocked': unlocked,
        'pointCost': pointCost,
        'isTalent': isTalent,
        'elementType': elementType,
        'animationStyle': animationStyle,
      };

  factory Ability.fromJson(Map<String, dynamic> json) => Ability(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        baseDamage: json['baseDamage'] ?? 0,
        manaCost: json['manaCost'] ?? 0,
        tier: json['tier'] ?? 1,
        prerequisiteId: json['prerequisiteId'],
        unlocked: json['unlocked'] ?? false,
        pointCost: json['pointCost'] ?? 1,
        isTalent: json['isTalent'] ?? false,
        elementType: json['elementType'] ?? 'Neutral',
        animationStyle: json['animationStyle'] ?? 'slash',
      );

  Ability copyWith({String? id, bool? unlocked}) => Ability(
        id: id ?? this.id,
        name: name,
        description: description,
        baseDamage: baseDamage,
        manaCost: manaCost,
        tier: tier,
        prerequisiteId: prerequisiteId,
        unlocked: unlocked ?? this.unlocked,
        pointCost: pointCost,
        isTalent: isTalent,
        elementType: elementType,
        animationStyle: animationStyle,
      );
}
