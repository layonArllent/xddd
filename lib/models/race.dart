import 'ability.dart';

class Race {
  String id;
  String name;
  String description;
  Map<String, int> statBonuses; // ej. {"strength": 2, "dexterity": 1}
  int startingLevel; // nivel con el que arranca un personaje de esta raza
  int hpBonus; // se suma al HP base
  int manaBonus; // se suma al Maná base
  List<Ability> grantedAbilities; // habilidades/talentos que la raza otorga ya desbloqueadas automáticamente
  bool isCustom;

  // --- Sistema Racial principal (15 puntos raciales) ---
  // 12 puntos van directo a statBonuses (ya distribuidos automáticamente por
  // raza) y 3 quedan reservados para que el jugador elija UN Rasgo de esta
  // lista al crear el personaje. Si el Rasgo elegido cuesta menos que
  // `traitPointBudget`, el resto se convierte en puntos libres de atributo
  // (Character.availableStatPoints), tal cual describe el sistema original.
  // Queda vacío ([]) por defecto para no romper razas personalizadas ya
  // guardadas: en ese caso la UI no muestra selector de rasgo.
  List<Ability> traits;
  int traitPointBudget;

  Race({
    required this.id,
    required this.name,
    this.description = '',
    Map<String, int>? statBonuses,
    this.startingLevel = 1,
    this.hpBonus = 0,
    this.manaBonus = 0,
    List<Ability>? grantedAbilities,
    this.isCustom = true,
    List<Ability>? traits,
    this.traitPointBudget = 3,
  })  : statBonuses = statBonuses ?? {},
        grantedAbilities = grantedAbilities ?? [],
        traits = traits ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'statBonuses': statBonuses,
        'startingLevel': startingLevel,
        'hpBonus': hpBonus,
        'manaBonus': manaBonus,
        'grantedAbilities': grantedAbilities.map((a) => a.toJson()).toList(),
        'isCustom': isCustom,
        'traits': traits.map((a) => a.toJson()).toList(),
        'traitPointBudget': traitPointBudget,
      };

  factory Race.fromJson(Map<String, dynamic> json) => Race(
        id: json['id'],
        name: json['name'],
        description: json['description'] ?? '',
        statBonuses: (json['statBonuses'] as Map?)?.map((k, v) => MapEntry(k as String, v as int)) ?? {},
        startingLevel: json['startingLevel'] ?? 1,
        hpBonus: json['hpBonus'] ?? 0,
        manaBonus: json['manaBonus'] ?? 0,
        grantedAbilities: (json['grantedAbilities'] as List? ?? []).map((a) => Ability.fromJson(a)).toList(),
        isCustom: json['isCustom'] ?? true,
        traits: (json['traits'] as List? ?? []).map((a) => Ability.fromJson(a)).toList(),
        traitPointBudget: json['traitPointBudget'] ?? 3,
      );
}

// Construye un Rasgo racial seleccionable (no desbloqueado por defecto: el
// jugador lo elige de a uno en la creación del personaje). El `pointCost`
// refleja el costo en Puntos Raciales (1, 2 o 3) del sistema original.
Ability _trait(String id, String name, String description, int cost) => Ability(
      id: id,
      name: name,
      description: description,
      tier: 0,
      unlocked: false,
      isTalent: true,
      pointCost: cost,
      elementType: 'Neutral',
      animationStyle: 'buff',
    );

// Razas predefinidas — Sistema Racial principal.
// Cada raza reparte 12 puntos raciales entre FUE/RES/DES/VEL/INT/SAB
// (mapeados a strength/constitution/dexterity/speed/intelligence/wisdom) y
// deja 3 puntos reservados para elegir UN Rasgo entre los 3 listados
// (costos 1/2/3). Si el Rasgo elegido cuesta menos de 3, el resto se
// convierte en puntos libres de atributo — ver create_character_screen.dart.
final List<Race> kPredefinedRaces = [
  Race(
    id: 'humanos',
    name: 'Humanos',
    description: 'Versátiles y ambiciosos, reparten sus puntos raciales de forma pareja.',
    statBonuses: {'strength': 2, 'constitution': 2, 'dexterity': 2, 'speed': 2, 'intelligence': 2, 'wisdom': 2},
    isCustom: false,
    traits: [
      _trait('humano_aprendiz_rapido', 'Aprendiz Rápido', '10% más experiencia.', 1),
      _trait('humano_adaptacion', 'Adaptación Humana', 'Una vez por día: +2 a cualquier estadística durante 10 minutos.', 2),
      _trait('humano_ambicion', 'Ambición Infinita', 'Cada 5 niveles, la habilidad fijada en ese nivel obtiene +1 nivel.', 3),
    ],
  ),
  Race(
    id: 'elfos',
    name: 'Elfos',
    description: 'Ágiles y sabios, con fuerte afinidad arcana.',
    statBonuses: {'strength': 1, 'constitution': 1, 'dexterity': 2, 'speed': 2, 'intelligence': 3, 'wisdom': 3},
    manaBonus: 3,
    isCustom: false,
    traits: [
      _trait('elfo_ojos_bosque', 'Ojos del Bosque', 'Visión nocturna mejorada.', 1),
      _trait('elfo_afinidad_arcana', 'Afinidad Arcana', '-10% consumo de recursos mágicos.', 2),
      _trait('elfo_sangre_ancestral', 'Sangre Ancestral', 'Detecta energía mágica y Esencias cercanas.', 3),
    ],
  ),
  Race(
    id: 'enanos',
    name: 'Enanos',
    description: 'Resistentes y fuertes, forjados para la batalla y la forja.',
    statBonuses: {'strength': 3, 'constitution': 3, 'dexterity': 1, 'speed': 1, 'intelligence': 2, 'wisdom': 2},
    hpBonus: 4,
    isCustom: false,
    traits: [
      _trait('enano_huesos_hierro', 'Huesos de Hierro', '5% de reducción de daño físico.', 1),
      _trait('enano_maestro_artesano', 'Maestro Artesano', 'Mayor rendimiento al fabricar/reparar Artefactos.', 2),
      _trait('enano_corazon_montana', 'Corazón de Montaña', 'Ignora el primer estado negativo recibido cada día.', 3),
    ],
  ),
  Race(
    id: 'orcos',
    name: 'Orcos',
    description: 'Poderosos físicamente, criados para el combate.',
    statBonuses: {'strength': 4, 'constitution': 3, 'dexterity': 1, 'speed': 1, 'intelligence': 1, 'wisdom': 2},
    hpBonus: 2,
    isCustom: false,
    traits: [
      _trait('orco_sed_batalla', 'Sed de Batalla', '+1 Fuerza durante el combate.', 1),
      _trait('orco_frenesi', 'Frenesí', 'Bajo el 50% de Vitalidad: +30% de daño.', 2),
      _trait('orco_senor_guerra', 'Señor de Guerra', 'Por cada enemigo visible: +2% de daño × nivel del enemigo.', 3),
    ],
  ),
  Race(
    id: 'astianos',
    name: 'Astianos',
    description: 'Depredadores ágiles de sentidos agudos e instinto salvaje.',
    statBonuses: {'strength': 2, 'constitution': 2, 'dexterity': 3, 'speed': 3, 'intelligence': 1, 'wisdom': 1},
    isCustom: false,
    traits: [
      _trait('astiano_sentidos_agudos', 'Sentidos Agudos', 'Mayor detección de enemigos.', 1),
      _trait('astiano_instinto_salvaje', 'Instinto Salvaje', 'Aumento temporal de reflejos.', 2),
      _trait('astiano_depredador_supremo', 'Depredador Supremo', 'Rastreo mediante olor y energía.', 3),
    ],
  ),
  Race(
    id: 'cronianos',
    name: 'Cronianos',
    description: 'Manipulan el tiempo como recurso, a costa de su propia vitalidad.',
    statBonuses: {'strength': 1, 'constitution': 2, 'dexterity': 2, 'speed': 2, 'intelligence': 3, 'wisdom': 2},
    isCustom: false,
    traits: [
      _trait('croniano_bolsa_temporal', 'Bolsa Temporal', 'Capacidad de almacenamiento temporal: 3 días.', 1),
      _trait('croniano_intercambio_vital', 'Intercambio Vital', '2 días de vida = 1 punto de estadística.', 2),
      _trait('croniano_mercader_destino', 'Mercader del Destino', 'Intercambia tiempo por objetos, materiales, servicios, información y marcas.', 3),
    ],
  ),
  Race(
    id: 'dephos',
    name: 'Déphos',
    description: 'Maestros de la percepción temporal y el pensamiento paralelo.',
    statBonuses: {'strength': 1, 'constitution': 2, 'dexterity': 2, 'speed': 2, 'intelligence': 3, 'wisdom': 2},
    isCustom: false,
    traits: [
      _trait('dephos_pensamiento_congelado', 'Pensamiento Congelado', 'Detiene su percepción temporal durante 5 segundos.', 1),
      _trait('dephos_mente_paralela', 'Mente Paralela', 'Puede sostener dos procesos mentales simultáneos.', 2),
      _trait('dephos_pausa_temporal', 'Pausa Temporal', 'Detiene completamente su tiempo personal: puede pensar indefinidamente sin consumir tiempo vital, no puede moverse pero puede recibir daño.', 3),
    ],
  ),
  Race(
    id: 'dracos',
    name: 'Dracos',
    description: 'Descendientes dracónicos de escamas resistentes y sangre ígnea.',
    statBonuses: {'strength': 3, 'constitution': 3, 'dexterity': 1, 'speed': 1, 'intelligence': 2, 'wisdom': 2},
    hpBonus: 3,
    isCustom: false,
    traits: [
      _trait('draco_escamas_latentes', 'Escamas Latentes', '10% de reducción de daño físico.', 1),
      _trait('draco_sangre_draconica', 'Sangre Dracónica', '25% de resistencia a estados negativos.', 2),
      _trait('draco_aliento_primigenio', 'Aliento Primigenio', 'Ataque elemental innato.', 3),
    ],
  ),
  Race(
    id: 'fantasmas',
    name: 'Fantasmas',
    description: 'Seres etéreos difíciles de golpear, capaces de atravesar obstáculos.',
    statBonuses: {'strength': 1, 'constitution': 1, 'dexterity': 2, 'speed': 2, 'intelligence': 3, 'wisdom': 3},
    isCustom: false,
    traits: [
      _trait('fantasma_toque_espectral', 'Toque Espectral', 'Puede interactuar con objetos etéreos.', 1),
      _trait('fantasma_atravesar', 'Atravesar', 'Puede cruzar obstáculos delgados.', 2),
      _trait('fantasma_existencia_difusa', 'Existencia Difusa', 'Los ataques físicos tienen mayor dificultad para impactarlo.', 3),
    ],
  ),
];
