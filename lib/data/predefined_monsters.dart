import '../models/ability.dart';
import '../models/character.dart';
import '../models/monster.dart';

// Bestiario "Mazmorra 1 — Monstruos de Pisos Superiores" del compendio
// principal. Cada especie se guarda como 3 (o 2, cuando el original solo
// define esos niveles) instancias de Monster, una por nivel, ya que el
// modelo Monster representa una foto de un solo nivel a la vez — igual que
// el resto de monstruos creados a mano en la app.
//
// Mapeo de estadísticas del documento original -> Stats del motor:
//   Fue -> strength · Res -> constitution · Des -> dexterity · Vel -> speed
//   Int -> intelligence · Sab -> wisdom · Vida -> maxHp · Ref -> customStats['reflejos']
//   D. (daño final calculado) -> Monster.damage
//
// Las bonificaciones pasivas/de rasgo y la Defensa se guardan como texto en
// `description` (no hay un campo numérico dedicado para no romper el motor
// de combate actual); el ataque especial de cada bestia se agrega como una
// Ability con el daño base de ese nivel.

Ability _monsterAbility(String id, String name, String desc, int dmg, {String element = 'Neutral', String anim = 'slash'}) => Ability(
      id: id,
      name: name,
      description: desc,
      baseDamage: dmg,
      tier: 1,
      unlocked: true,
      pointCost: 0,
      elementType: element,
      animationStyle: anim,
    );

const String _jabaliDesc =
    'Daño Base = Fue + Vel. Defensa: -10% daño físico recibido. Pasivas: +15% Daño, +10% Velocidad. '
    'Condición: al entrar en su territorio. Atk: 25% prob. de derribar.';

const String _loboDesc =
    'Daño Base = Fue + Vel + Int. Defensa: +15% prob. esquivar cuerpo a cuerpo, -10% daño físico recibido en movimiento. '
    'Rasgo: +10% Daño, +10% Velocidad, +10% crítico. Condición: otro Lobo de Llanura a <15m. '
    'Pasivas: +20% detección de enemigos en movimiento, +15% precisión contra objetivos en movimiento, +10 Des, +10 Sab. '
    'Atk: 25% prob. de Sangrado (5s).';

const String _conejoDesc =
    'Daño Base = Des + Int + Sab. Defensa: +40% prob. esquivar, +20% Velocidad sin efectos negativos. '
    'Pasivas: +15 Des, +10 Ref. Atk: 20% prob. de Quemadura (4s).';

const String _cuervoDesc =
    'Daño Base = Fue + Des. Defensa: -15% prob. de fallar atk a distancia, -20% daño oculto recibido. '
    'Pasivas: +20% Ref, +10 Des, +10 Vel. Condición: N/A. Atk: 15% prob. de Sangrado.';

const String _gnollDesc =
    'Daño Base = Fue + Des. Defensa: +15% detección de emboscadas, +20% precisión a puntos débiles. '
    'Rasgo: +10% Daño (+3), +10% Reflejos (+2). Condición: estar cerca de otro Gnoll.';

List<Monster> _buildSpecies({
  required String idPrefix,
  required String name,
  required MonsterCategory category,
  required String description,
  required List<Map<String, int>> levels, // fue,res,des,vel,int,sab,vida,ref,d
  required String abilityId,
  required String abilityName,
  required List<int> abilityDamage,
  String abilityElement = 'Neutral',
  String abilityAnim = 'slash',
}) {
  final result = <Monster>[];
  for (var i = 0; i < levels.length; i++) {
    final lv = levels[i];
    final level = i + 1;
    result.add(Monster(
      id: '${idPrefix}_lv$level',
      name: '$name (Nv. $level)',
      category: category,
      level: level,
      maxHp: lv['vida']!,
      damage: lv['d']!,
      description: description,
      rank: 'F',
      stats: Stats(
        strength: lv['fue']!,
        constitution: lv['res']!,
        dexterity: lv['des']!,
        speed: lv['vel']!,
        intelligence: lv['int']!,
        wisdom: lv['sab']!,
        customStats: {'reflejos': lv['ref']!},
      ),
      abilities: [
        _monsterAbility('${idPrefix}_${abilityId}_lv$level', abilityName, abilityName,
            abilityDamage[i], element: abilityElement, anim: abilityAnim),
      ],
    ));
  }
  return result;
}

final List<Monster> kPredefinedMonstersMazmorra1 = [
  // --- Jabalí Gris (Bestia, Normal/Común) ---
  ..._buildSpecies(
    idPrefix: 'jabali_gris',
    name: 'Jabalí Gris',
    category: MonsterCategory.beast,
    description: _jabaliDesc,
    levels: [
      {'fue': 6, 'res': 6, 'des': 3, 'vel': 3, 'int': 1, 'sab': 1, 'vida': 12, 'ref': 7, 'd': 11},
      {'fue': 8, 'res': 8, 'des': 4, 'vel': 4, 'int': 1, 'sab': 1, 'vida': 32, 'ref': 9, 'd': 14},
      {'fue': 10, 'res': 10, 'des': 5, 'vel': 5, 'int': 1, 'sab': 1, 'vida': 60, 'ref': 11, 'd': 18},
    ],
    abilityId: 'embestida',
    abilityName: 'Embestida Salvaje [130%]',
    abilityDamage: [45, 48, 52],
  ),

  // --- Lobo Ceniza (Bestia, Normal/Común) ---
  ..._buildSpecies(
    idPrefix: 'lobo_ceniza',
    name: 'Lobo Ceniza',
    category: MonsterCategory.beast,
    description: _loboDesc,
    levels: [
      {'fue': 5, 'res': 4, 'des': 16, 'vel': 6, 'int': 1, 'sab': 12, 'vida': 9, 'ref': 22, 'd': 12},
      {'fue': 7, 'res': 5, 'des': 18, 'vel': 8, 'int': 1, 'sab': 12, 'vida': 24, 'ref': 26, 'd': 16},
      {'fue': 9, 'res': 6, 'des': 20, 'vel': 10, 'int': 1, 'sab': 12, 'vida': 45, 'ref': 30, 'd': 20},
    ],
    abilityId: 'mordida',
    abilityName: 'Mordida Desgarradora [135%]',
    abilityDamage: [43, 49, 54],
  ),

  // --- Conejo Astado (Bestia, Normal/Común) — el compendio solo define Nv. 1-2 ---
  ..._buildSpecies(
    idPrefix: 'conejo_astado',
    name: 'Conejo Astado',
    category: MonsterCategory.beast,
    description: _conejoDesc,
    levels: [
      {'fue': 2, 'res': 2, 'des': 8, 'vel': 10, 'int': 5, 'sab': 6, 'vida': 8, 'ref': 16, 'd': 19},
      {'fue': 3, 'res': 3, 'des': 10, 'vel': 12, 'int': 7, 'sab': 8, 'vida': 18, 'ref': 20, 'd': 25},
    ],
    abilityId: 'bola_ignea',
    abilityName: 'Bola Ígnea [145%]',
    abilityDamage: [17, 22],
    abilityElement: 'Fuego',
    abilityAnim: 'burst',
  ),

  // --- Cuervo Sombrío (Bestia, Normal/Común) ---
  ..._buildSpecies(
    idPrefix: 'cuervo_sombrio',
    name: 'Cuervo Sombrío',
    category: MonsterCategory.beast,
    description: _cuervoDesc,
    levels: [
      {'fue': 2, 'res': 2, 'des': 6, 'vel': 7, 'int': 2, 'sab': 2, 'vida': 4, 'ref': 33, 'd': 18},
      {'fue': 3, 'res': 3, 'des': 8, 'vel': 9, 'int': 2, 'sab': 2, 'vida': 12, 'ref': 37, 'd': 21},
      {'fue': 4, 'res': 4, 'des': 10, 'vel': 11, 'int': 2, 'sab': 2, 'vida': 24, 'ref': 41, 'd': 23},
    ],
    abilityId: 'picotazo',
    abilityName: 'Picotazo Perforante [120%]',
    abilityDamage: [30, 33, 36],
  ),

  // --- Gnoll (Humanoide, Normal/Común) ---
  // Nota: el nivel 3 de "Golpe Brutal" venía cortado en el documento
  // original (solo listaba Nv. 1-2: 51, 55); se extrapoló el Nv. 3 (59)
  // siguiendo el mismo incremento (+4) que los otros dos niveles.
  ..._buildSpecies(
    idPrefix: 'gnoll',
    name: 'Gnoll',
    category: MonsterCategory.humanoid,
    description: _gnollDesc,
    levels: [
      {'fue': 5, 'res': 4, 'des': 14, 'vel': 4, 'int': 2, 'sab': 7, 'vida': 9, 'ref': 18, 'd': 19},
      {'fue': 7, 'res': 6, 'des': 15, 'vel': 5, 'int': 2, 'sab': 8, 'vida': 26, 'ref': 20, 'd': 22},
      {'fue': 9, 'res': 8, 'des': 16, 'vel': 6, 'int': 3, 'sab': 9, 'vida': 51, 'ref': 22, 'd': 25},
    ],
    abilityId: 'golpe_brutal',
    abilityName: 'Golpe Brutal',
    abilityDamage: [51, 55, 59],
  ),
];
