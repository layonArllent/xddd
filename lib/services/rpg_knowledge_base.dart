// Base de conocimiento 100% local (no requiere internet) sobre cómo
// funcionan los RPG en general: qué hace cada estadística, qué arquetipos de
// clase existen y sus tendencias típicas, qué son los efectos de estado más
// comunes, y cómo se relacionan los tipos elementales. El intérprete de
// lenguaje (ContentAssistant) la usa para:
//   1) Dar valores por defecto más inteligentes al crear contenido.
//   2) Responder preguntas del jugador sobre mecánicas ("¿qué hace la
//      sabiduría?", "¿qué es un tanque?"), no solo para "traducir" texto a
//      objetos del juego.
// Al vivir en un archivo Dart normal, es fácil de ampliar: alguien puede
// editar este archivo (o importar un paquete de contenido, ver
// content_pack.dart) para sumar más arquetipos, efectos o lore sin tocar el
// resto de la app.
class RpgKnowledgeBase {
  // --- Qué hace cada atributo principal, en términos de juego ---
  static const Map<String, String> statRoles = {
    'strength': 'Fuerza: sube el daño cuerpo a cuerpo y la capacidad de carga. Clave para guerreros y bárbaros.',
    'dexterity': 'Destreza: sube la probabilidad de acierto/esquiva (movilidad) y la iniciativa. Clave para pícaros y arqueros.',
    'constitution': 'Constitución: sube el HP máximo y la Energía máxima. Clave para tanques y cualquier build de resistencia.',
    'intelligence': 'Inteligencia: sube el Maná máximo y el daño mágico. Clave para magos y builds de hechizos.',
    'wisdom': 'Sabiduría: sube la regeneración de maná y la percepción. Clave para clérigos y sanadores.',
    'charisma': 'Carisma: sube la persuasión y precios de comercio. Clave para bardos y builds sociales.',
  };

  // --- Arquetipos de clase típicos de un RPG y qué atributos priorizan ---
  static const Map<String, List<String>> archetypeStatPriority = {
    'tanque': ['constitution', 'strength'],
    'guerrero': ['strength', 'constitution'],
    'berserker': ['strength', 'dexterity'],
    'mago': ['intelligence', 'wisdom'],
    'hechicero': ['intelligence', 'charisma'],
    'sanador': ['wisdom', 'constitution'],
    'clerigo': ['wisdom', 'constitution'],
    'clérigo': ['wisdom', 'constitution'],
    'picaro': ['dexterity', 'charisma'],
    'pícaro': ['dexterity', 'charisma'],
    'asesino': ['dexterity', 'strength'],
    'arquero': ['dexterity', 'wisdom'],
    'bardo': ['charisma', 'dexterity'],
    'dps': ['strength', 'dexterity'],
    'soporte': ['wisdom', 'charisma'],
  };

  // --- Efectos de estado comunes en RPG y qué representan mecánicamente ---
  static const Map<String, String> statusEffects = {
    'envenenado': 'Pierde HP gradualmente cada turno hasta curarse.',
    'quemado': 'Similar al veneno pero de origen ígneo; suele hacer más daño en menos turnos.',
    'congelado': 'No puede actuar durante uno o más turnos.',
    'aturdido': 'Pierde su próximo turno.',
    'paralizado': 'Puede fallar su acción al azar mientras dure.',
    'ciego': 'Baja mucho su probabilidad de acierto.',
    'silenciado': 'No puede usar habilidades que cuesten Maná.',
    'debilitado': 'Baja su daño infligido mientras dure.',
    'sangrado': 'Pierde HP gradualmente, empeora con movimiento físico.',
    'maldito': 'Baja una o más estadísticas mientras dure.',
    'bendecido': 'Sube una o más estadísticas mientras dure.',
    'invisible': 'Sube mucho la probabilidad de esquivar ataques.',
  };

  // --- Lore breve de cada tipo elemental (para respuestas del asistente) ---
  static const Map<String, String> elementLore = {
    'Fuego': 'Fuerte contra Planta, débil contra Agua. Suele asociarse a daño directo alto y quemaduras.',
    'Agua': 'Fuerte contra Fuego, débil contra Planta. Suele asociarse a control y enfriamiento (congelar).',
    'Planta': 'Fuerte contra Agua, débil contra Fuego. Suele asociarse a veneno y regeneración.',
    'Tierra': 'Fuerte contra Aire, débil contra Oscuridad. Suele asociarse a defensa y daño físico pesado.',
    'Aire': 'Fuerte contra Luz, débil contra Tierra. Suele asociarse a velocidad y aturdimiento.',
    'Luz': 'Fuerte contra Oscuridad, débil contra Aire. Suele asociarse a curación y buffs.',
    'Oscuridad': 'Fuerte contra Tierra, débil contra Luz. Suele asociarse a debuffs y daño sobre el tiempo.',
    'Neutral': 'No tiene ventajas ni desventajas elementales; siempre hace daño x1.',
  };

  // --- Convenciones típicas por categoría de objeto ---
  static const Map<String, String> itemCategoryConventions = {
    'weapon': 'Las armas definen el daño físico base y pueden tener requisito de nivel y durabilidad (usos antes de romperse).',
    'armor': 'Las armaduras otorgan defensa (reducen daño recibido) y también pueden tener durabilidad.',
    'potion': 'Los consumibles pueden curar un % del máximo o una cantidad fija; los de cantidad fija son más predecibles a niveles bajos.',
    'scroll': 'Los pergaminos suelen otorgar una habilidad nueva al leerlos, en vez de un efecto inmediato.',
    'food': 'La comida suele dar recuperaciones menores pero más baratas/comunes que las pociones.',
  };

  // Devuelve una respuesta en texto plano si la pregunta del jugador coincide
  // con algo en la base de conocimiento, o null si no reconoce el tema.
  static String? answer(String question) {
    final q = question.toLowerCase();

    for (final entry in statRoles.entries) {
      final label = _statLabelEs(entry.key);
      if (q.contains(label.toLowerCase())) return entry.value;
    }
    for (final entry in statusEffects.entries) {
      if (q.contains(entry.key)) return '${_cap(entry.key)}: ${entry.value}';
    }
    for (final entry in elementLore.entries) {
      if (q.contains(entry.key.toLowerCase())) return '${entry.key}: ${entry.value}';
    }
    for (final entry in archetypeStatPriority.entries) {
      if (q.contains(entry.key)) {
        final stats = entry.value.map(_statLabelEs).join(' y ');
        return 'Un "${entry.key}" típico prioriza $stats.';
      }
    }
    if (q.contains('rareza') || q.contains('calidad')) {
      return 'Las rarezas van de Común a Legendario. A mayor rareza, más "slots" de estadística potenciable tiene un objeto o monstruo (Común=1, Poco Común=2, Raro=3, Épico=4, Legendario=5).';
    }
    if (q.contains('crítico') || q.contains('critico')) {
      return 'La probabilidad de crítico empieza necesitando un 20 natural y baja hasta 15 natural con cada golpe consecutivo sin crítico.';
    }
    return null;
  }

  static String _statLabelEs(String key) {
    const labels = {
      'strength': 'fuerza', 'dexterity': 'destreza', 'constitution': 'constitución',
      'intelligence': 'inteligencia', 'wisdom': 'sabiduría', 'charisma': 'carisma',
    };
    return labels[key] ?? key;
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
