import '../models/item.dart';
import '../models/monster.dart';
import 'rpg_knowledge_base.dart';

enum AssistantContentType { item, ability, monster, unknown }

// Resultado de analizar la descripción del jugador: un borrador editable,
// nunca se aplica directamente sin que el jugador lo revise y confirme.
class ParsedContent {
  AssistantContentType type = AssistantContentType.unknown;
  String name = '';
  String description = '';

  // --- Objeto ---
  ItemCategory category = ItemCategory.misc;
  int damage = 0;
  int defense = 0;
  int levelRequirement = 0;
  int maxDurability = 0;
  String? bonusStat;
  int bonusAmount = 0;
  RecoveryStat recoveryStat = RecoveryStat.none;
  int recoveryPercent = 0;
  int recoveryFixedAmount = 0;
  bool isSingleUse = true;
  String quality = 'Común';
  String elementType = 'Neutral';

  // --- Habilidad ---
  int abilityDamage = 0;
  int manaCost = 0;
  bool isTalent = false;
  String animationStyle = 'slash';

  // --- Monstruo ---
  MonsterCategory monsterCategory = MonsterCategory.beast;
  int level = 1;
  int maxHp = 10;
  int monsterDamage = 5;
  int monsterDefense = 0;

  // Qué tan segura está la interpretación (0-1), solo para mostrarle al
  // jugador qué tanto debería revisar el borrador antes de confirmar.
  double confidence = 0.4;
}

// Intérprete 100% local: solo coincidencia de palabras clave y expresiones
// regulares sobre el texto que escribe el jugador. No usa internet ni
// modelos de lenguaje — es una heurística que arma un borrador razonable
// para que el jugador lo corrija y confirme, no una IA generativa real.
class ContentAssistant {
  static const _elementKeywords = {
    'fuego': 'Fuego', 'llama': 'Fuego', 'ardiente': 'Fuego', 'incendio': 'Fuego',
    'agua': 'Agua', 'hielo': 'Agua', 'helado': 'Agua', 'gélido': 'Agua',
    'planta': 'Planta', 'veneno': 'Planta', 'tóxico': 'Planta', 'naturaleza': 'Planta',
    'tierra': 'Tierra', 'piedra': 'Tierra', 'roca': 'Tierra',
    'aire': 'Aire', 'viento': 'Aire', 'rayo': 'Aire', 'trueno': 'Aire',
    'luz': 'Luz', 'sagrado': 'Luz', 'sagrada': 'Luz', 'divino': 'Luz',
    'oscuridad': 'Oscuridad', 'sombra': 'Oscuridad', 'sombrío': 'Oscuridad', 'oscuro': 'Oscuridad', 'oscura': 'Oscuridad',
  };

  static const _weaponWords = ['espada', 'hacha', 'daga', 'lanza', 'arco', 'martillo', 'katana', 'maza', 'arma', 'garra', 'puño'];
  static const _armorWords = ['armadura', 'escudo', 'casco', 'peto', 'botas', 'guantes', 'túnica', 'coraza'];
  static const _potionWords = ['poción', 'pocion', 'elixir', 'brebaje', 'tónico'];
  static const _scrollWords = ['pergamino', 'tomo', 'grimorio', 'libro de hechizos'];
  static const _foodWords = ['comida', 'pan', 'fruta', 'carne', 'guiso', 'estofado'];
  static const _questWords = ['misión', 'quest', 'objeto de misión'];
  static const _keyWords = ['llave', 'objeto clave'];
  static const _materialWords = ['material', 'mineral', 'madera', 'cuero', 'tela', 'gema'];

  static const _abilityWords = ['habilidad', 'hechizo', 'conjuro', 'técnica', 'ataque especial', 'magia'];

  // Palabras que indican qué animación (real, procedural) debería reproducirse.
  static const _animationWords = {
    'explosión': 'burst', 'explosion': 'burst', 'estalla': 'burst', 'estallido': 'burst',
    'rayo': 'beam', 'haz': 'beam', 'láser': 'beam', 'laser': 'beam',
    'cura': 'heal', 'curación': 'heal', 'curacion': 'heal', 'sana': 'heal',
    'escudo': 'shield', 'protege': 'shield', 'barrera': 'shield',
    'proyectil': 'projectile', 'dispara': 'projectile', 'flecha': 'projectile', 'bola de': 'projectile',
    'corte': 'slash', 'corta': 'slash', 'tajo': 'slash', 'golpe': 'slash',
    'fortalece': 'buff', 'mejora': 'buff', 'potencia': 'buff',
    'debilita': 'debuff', 'maldice': 'debuff', 'reduce': 'debuff',
  };

  static const _monsterCatWords = {
    MonsterCategory.beast: ['bestia', 'lobo', 'oso', 'araña', 'animal'],
    MonsterCategory.undead: ['no-muerto', 'no muerto', 'zombi', 'esqueleto', 'espectro', 'fantasma'],
    MonsterCategory.humanoid: ['humanoide', 'bandido', 'goblin', 'orco', 'soldado'],
    MonsterCategory.dragon: ['dragón', 'dragon', 'wyvern'],
    MonsterCategory.elemental: ['elemental'],
    MonsterCategory.demon: ['demonio', 'diablo', 'íncubo'],
    MonsterCategory.construct: ['constructo', 'golem', 'autómata', 'robot'],
  };

  static const _rarityWords = {
    'legendario': 'Legendario', 'legendaria': 'Legendario',
    'épico': 'Épico', 'épica': 'Épico',
    'raro': 'Raro', 'rara': 'Raro',
    'poco común': 'Poco Común', 'infrecuente': 'Poco Común',
    'común': 'Común', 'comun': 'Común',
  };

  static const _statWords = {
    'fuerza': 'strength', 'destreza': 'dexterity', 'constitución': 'constitution',
    'constitucion': 'constitution', 'inteligencia': 'intelligence', 'sabiduría': 'wisdom',
    'sabiduria': 'wisdom', 'carisma': 'charisma',
  };

  // Busca un número asociado a una palabra clave dentro de una ventana corta
  // de texto alrededor de ella (funciona con "20 de daño" y "daño de 20").
  static int? _numberNear(String text, List<String> keywords) {
    for (final kw in keywords) {
      final idx = text.indexOf(kw);
      if (idx == -1) continue;
      final start = (idx - 15).clamp(0, text.length);
      final end = (idx + kw.length + 15).clamp(0, text.length);
      final window = text.substring(start, end);
      final match = RegExp(r'\d+').firstMatch(window);
      if (match != null) return int.tryParse(match.group(0)!);
    }
    return null;
  }

  static bool _containsAny(String text, List<String> words) => words.any((w) => text.contains(w));

  static String _guessName(String rawText) {
    // Si el jugador puso el nombre entre comillas, usarlo tal cual.
    final quoted = RegExp(r'"([^"]+)"|“([^”]+)”').firstMatch(rawText);
    if (quoted != null) return (quoted.group(1) ?? quoted.group(2) ?? '').trim();
    // Si no, usar las primeras 2-4 palabras con mayúscula inicial como nombre tentativo.
    final words = rawText.trim().split(RegExp(r'\s+')).take(4).toList();
    if (words.isEmpty) return '';
    return words.map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');
  }

  // Si el texto suena a pregunta ("¿qué hace...", "cómo funciona...") en vez
  // de una descripción de contenido, se responde con la base de conocimiento
  // en lugar de intentar armar un borrador. Así el intérprete no es solo un
  // "traductor" de texto a objetos del juego: también explica mecánicas.
  static String? tryAnswerQuestion(String rawText) {
    final q = rawText.toLowerCase();
    final looksLikeQuestion = q.contains('?') ||
        q.startsWith('qué') || q.startsWith('que ') ||
        q.startsWith('cómo') || q.startsWith('como ') ||
        q.startsWith('cuál') || q.startsWith('cual') ||
        q.contains('explica') || q.contains('para qué sirve') || q.contains('para que sirve');
    if (!looksLikeQuestion) return null;
    return RpgKnowledgeBase.answer(q);
  }

  static String _guessAnimationStyle(String text, AssistantContentType type) {
    for (final entry in _animationWords.entries) {
      if (text.contains(entry.key)) return entry.value;
    }
    // Sin pista explícita: usar un estilo razonable según el tipo de contenido.
    if (type == AssistantContentType.ability) return 'burst';
    return 'slash';
  }

  static ParsedContent analyze(String rawText) {
    final result = ParsedContent();
    if (rawText.trim().isEmpty) return result;
    final text = rawText.toLowerCase();
    result.description = rawText.trim();

    // --- 1. ¿Qué tipo de contenido es? ---
    if (_containsAny(text, _monsterCatWords.values.expand((v) => v).toList()) || text.contains('monstruo')) {
      result.type = AssistantContentType.monster;
    } else if (_containsAny(text, _abilityWords)) {
      result.type = AssistantContentType.ability;
    } else if (_containsAny(text, [..._weaponWords, ..._armorWords, ..._potionWords, ..._scrollWords, ..._foodWords, ..._questWords, ..._keyWords, ..._materialWords])) {
      result.type = AssistantContentType.item;
    } else {
      // Sin pistas claras: si hay números de daño asumimos habilidad, si no, objeto misceláneo.
      result.type = text.contains('daño') ? AssistantContentType.ability : AssistantContentType.item;
    }

    result.name = _guessName(rawText);

    // --- 2. Tipo elemental (aplica a objeto, habilidad y monstruo) ---
    for (final entry in _elementKeywords.entries) {
      if (text.contains(entry.key)) {
        result.elementType = entry.value;
        break;
      }
    }

    // --- 3. Rareza ---
    for (final entry in _rarityWords.entries) {
      if (text.contains(entry.key)) {
        result.quality = entry.value;
        break;
      }
    }

    // --- 4. Bono de atributo mencionado (ej. "+2 de fuerza") ---
    for (final entry in _statWords.entries) {
      if (text.contains(entry.key)) {
        result.bonusStat = entry.value;
        result.bonusAmount = _numberNear(text, [entry.key]) ?? 1;
        break;
      }
    }

    if (result.type == AssistantContentType.item) {
      if (_containsAny(text, _weaponWords)) {
        result.category = ItemCategory.weapon;
        result.damage = _numberNear(text, ['daño', 'dmg']) ?? 5;
        result.levelRequirement = _numberNear(text, ['nivel']) ?? 0;
        result.maxDurability = _numberNear(text, ['durabilidad', 'usos']) ?? 0;
      } else if (_containsAny(text, _armorWords)) {
        result.category = ItemCategory.armor;
        result.defense = _numberNear(text, ['defensa', 'armadura']) ?? 3;
        result.levelRequirement = _numberNear(text, ['nivel']) ?? 0;
        result.maxDurability = _numberNear(text, ['durabilidad', 'usos']) ?? 0;
      } else if (_containsAny(text, _potionWords) || _containsAny(text, _foodWords)) {
        result.category = _containsAny(text, _foodWords) ? ItemCategory.food : ItemCategory.potion;
        if (text.contains('maná') || text.contains('mana')) {
          result.recoveryStat = RecoveryStat.mana;
        } else if (text.contains('energía') || text.contains('energia') || text.contains('estamina')) {
          result.recoveryStat = RecoveryStat.stamina;
        } else {
          result.recoveryStat = RecoveryStat.hp;
        }
        final pct = _numberNear(text, ['%', 'por ciento']);
        if (pct != null) {
          result.recoveryPercent = pct;
        } else {
          result.recoveryFixedAmount = _numberNear(text, ['cura', 'recupera', 'restaura']) ?? 20;
        }
        result.isSingleUse = !text.contains('reutilizable') && !text.contains('multi uso') && !text.contains('multiuso');
      } else if (_containsAny(text, _scrollWords)) {
        result.category = ItemCategory.scroll;
      } else if (_containsAny(text, _questWords)) {
        result.category = ItemCategory.questItem;
      } else if (_containsAny(text, _keyWords)) {
        result.category = ItemCategory.keyItem;
      } else if (_containsAny(text, _materialWords)) {
        result.category = ItemCategory.material;
      }
    }

    if (result.type == AssistantContentType.ability) {
      result.abilityDamage = _numberNear(text, ['daño', 'dmg']) ?? 0;
      result.manaCost = _numberNear(text, ['maná', 'mana']) ?? 0;
      result.isTalent = text.contains('talento') || text.contains('pasiv');
      result.animationStyle = _guessAnimationStyle(text, result.type);
    }

    if (result.type == AssistantContentType.item) {
      result.animationStyle = _guessAnimationStyle(text, result.type);
    }

    if (result.type == AssistantContentType.monster) {
      for (final entry in _monsterCatWords.entries) {
        if (_containsAny(text, entry.value)) {
          result.monsterCategory = entry.key;
          break;
        }
      }
      result.level = _numberNear(text, ['nivel']) ?? 1;
      result.maxHp = _numberNear(text, ['hp', 'vida', 'salud']) ?? 10;
      result.monsterDamage = _numberNear(text, ['daño', 'dmg', 'ataque']) ?? 5;
      result.monsterDefense = _numberNear(text, ['defensa']) ?? 0;

      // Si el jugador menciona un arquetipo conocido (ej. "tanque"), usar la
      // base de conocimiento para ajustar HP/defensa de forma más coherente.
      for (final entry in RpgKnowledgeBase.archetypeStatPriority.entries) {
        if (text.contains(entry.key)) {
          if (entry.value.contains('constitution')) {
            result.maxHp = (result.maxHp * 1.4).round();
            result.monsterDefense += 2;
          }
          if (entry.value.contains('strength')) {
            result.monsterDamage += 2;
          }
          break;
        }
      }
    }

    // --- Confianza aproximada: sube si detectamos categoría clara y al menos un número. ---
    final hasNumbers = RegExp(r'\d').hasMatch(text);
    result.confidence = (result.type != AssistantContentType.unknown ? 0.5 : 0.2) + (hasNumbers ? 0.3 : 0.0);
    result.confidence = result.confidence.clamp(0.1, 0.9);

    return result;
  }
}
