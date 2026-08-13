import 'dart:math';

class DiceRoll {
  final String label; // ej. "2d6+1"
  final List<int> individualRolls;
  final int modifier;
  final int total;
  final DateTime timestamp;

  DiceRoll({
    required this.label,
    required this.individualRolls,
    required this.modifier,
    required this.total,
    required this.timestamp,
  });
}

class DiceRoller {
  static final Random _rand = Random();

  /// Tira `count` dados de `sides` caras y suma `modifier`.
  static DiceRoll roll({
    required int sides,
    int count = 1,
    int modifier = 0,
  }) {
    final rolls = List.generate(count, (_) => _rand.nextInt(sides) + 1);
    final total = rolls.fold<int>(0, (a, b) => a + b) + modifier;
    final modStr = modifier == 0
        ? ''
        : (modifier > 0 ? '+$modifier' : '$modifier');
    return DiceRoll(
      label: '${count}d$sides$modStr',
      individualRolls: rolls,
      modifier: modifier,
      total: total,
      timestamp: DateTime.now(),
    );
  }

  /// Tirada estándar d20 usada para acierto, obtención de objetos, etc.
  static DiceRoll rollD20({int modifier = 0}) =>
      roll(sides: 20, count: 1, modifier: modifier);
}
