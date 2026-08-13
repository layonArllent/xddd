// Estados posibles de una región del cuerpo, de menor a mayor gravedad.
enum BodyDamage { healthy, wounded, broken, missing }

extension BodyDamageLabel on BodyDamage {
  String get label {
    switch (this) {
      case BodyDamage.healthy:
        return 'Sano';
      case BodyDamage.wounded:
        return 'Herido';
      case BodyDamage.broken:
        return 'Hueso roto';
      case BodyDamage.missing:
        return 'Parte perdida';
    }
  }
}

// Esqueleto completo: cabeza, torso y extremidades divididas en dos
// segmentos cada una (brazo/antebrazo, muslo/pantorrilla) para poder marcar
// con más precisión dónde recibió el daño el personaje.
enum BodyRegion {
  head,
  torso,
  leftUpperArm,
  leftForearm,
  rightUpperArm,
  rightForearm,
  leftThigh,
  leftShin,
  rightThigh,
  rightShin,
}

extension BodyRegionLabel on BodyRegion {
  String get label {
    switch (this) {
      case BodyRegion.head:
        return 'Cabeza / cráneo';
      case BodyRegion.torso:
        return 'Torso / caja torácica';
      case BodyRegion.leftUpperArm:
        return 'Brazo izq. (húmero)';
      case BodyRegion.leftForearm:
        return 'Antebrazo izq.';
      case BodyRegion.rightUpperArm:
        return 'Brazo der. (húmero)';
      case BodyRegion.rightForearm:
        return 'Antebrazo der.';
      case BodyRegion.leftThigh:
        return 'Muslo izq. (fémur)';
      case BodyRegion.leftShin:
        return 'Pantorrilla izq.';
      case BodyRegion.rightThigh:
        return 'Muslo der. (fémur)';
      case BodyRegion.rightShin:
        return 'Pantorrilla der.';
    }
  }
}

// Un efecto de estado activo sobre el personaje (veneno, aturdido, sangrado...).
class StatusEffect {
  String id;
  String name;
  String description;
  int remainingTurns; // 0 = indefinido / hasta que se quite manualmente

  StatusEffect({
    required this.id,
    required this.name,
    this.description = '',
    this.remainingTurns = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'remainingTurns': remainingTurns,
      };

  factory StatusEffect.fromJson(Map<String, dynamic> json) => StatusEffect(
        id: json['id'],
        name: json['name'] ?? '',
        description: json['description'] ?? '',
        remainingTurns: json['remainingTurns'] ?? 0,
      );
}

class BodyStatus {
  Map<BodyRegion, BodyDamage> regions;
  List<StatusEffect> effects;

  BodyStatus({Map<BodyRegion, BodyDamage>? regions, List<StatusEffect>? effects})
      : regions = regions ??
            {for (final r in BodyRegion.values) r: BodyDamage.healthy},
        effects = effects ?? [];

  Map<String, dynamic> toJson() => {
        'regions': regions.map((k, v) => MapEntry(k.name, v.name)),
        'effects': effects.map((e) => e.toJson()).toList(),
      };

  factory BodyStatus.fromJson(Map<String, dynamic>? json) {
    if (json == null) return BodyStatus();
    final regionsJson = json['regions'] as Map<String, dynamic>? ?? {};
    final regions = <BodyRegion, BodyDamage>{};
    for (final r in BodyRegion.values) {
      final stored = regionsJson[r.name];
      regions[r] = BodyDamage.values.firstWhere(
        (d) => d.name == stored,
        orElse: () => BodyDamage.healthy,
      );
    }
    final effects = (json['effects'] as List? ?? [])
        .map((e) => StatusEffect.fromJson(e))
        .toList();
    return BodyStatus(regions: regions, effects: effects);
  }
}
