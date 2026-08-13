// Sistema de Moneda del compendio principal: Corona de Hierro (CI).
//
// Equivalencias:
//   100 Monedas de Cobre = 1 CI (Corona de Hierro)
//   100 CI                = 1 CP (Corona de Plata)
//   100 CP                = 1 CO (Corona de Oro)
//
// Character.copperCoins guarda SIEMPRE el total en Monedas de Cobre (la
// unidad más chica) para no arrastrar errores de redondeo; esta clase solo
// se encarga de convertir esa cifra a las distintas denominaciones y de
// formatearla como texto legible para la UI.
class Currency {
  static const int copperPerCI = 100;
  static const int ciPerCP = 100;
  static const int cpPerCO = 100;

  static const int copperPerCP = copperPerCI * ciPerCP; // 10.000
  static const int copperPerCO = copperPerCP * cpPerCO; // 1.000.000

  /// Convierte un precio expresado en CI (Corona de Hierro), la unidad que
  /// usa el compendio principal para materiales y armas, a Monedas de Cobre.
  static int ciToCopper(int ci) => ci * copperPerCI;

  /// Descompone un total en Monedas de Cobre en sus 4 denominaciones.
  static ({int oro, int plata, int hierro, int cobre}) breakdown(int totalCopper) {
    var remaining = totalCopper;
    final oro = remaining ~/ copperPerCO;
    remaining -= oro * copperPerCO;
    final plata = remaining ~/ copperPerCP;
    remaining -= plata * copperPerCP;
    final hierro = remaining ~/ copperPerCI;
    remaining -= hierro * copperPerCI;
    final cobre = remaining;
    return (oro: oro, plata: plata, hierro: hierro, cobre: cobre);
  }

  /// Texto corto y legible, ej. "2 CO 14 CP 6 CI" (omite denominaciones en 0,
  /// salvo que el total sea 0, donde devuelve "0 CI").
  static String format(int totalCopper) {
    final b = breakdown(totalCopper);
    final parts = <String>[];
    if (b.oro > 0) parts.add('${b.oro} CO');
    if (b.plata > 0) parts.add('${b.plata} CP');
    if (b.hierro > 0) parts.add('${b.hierro} CI');
    if (b.cobre > 0 || parts.isEmpty) parts.add('${b.cobre} MC');
    return parts.join(' ');
  }
}
