import 'dart:math';
import 'package:flutter/material.dart';
import '../services/settings_service.dart';

class RouletteSegment {
  String label;
  Color color;
  RouletteSegment({required this.label, required this.color});

  Map<String, dynamic> toJson() => {'label': label, 'color': color.toARGB32()};
  factory RouletteSegment.fromJson(Map<String, dynamic> j) =>
      RouletteSegment(label: j['label'] ?? '?', color: Color(j['color'] ?? 0xFFC9A24B));
}

const List<Color> kRoulettePalette = [
  Color(0xFFC9A24B), Color(0xFF4D7F8C), Color(0xFF8A6FD1), Color(0xFFA4394A),
  Color(0xFF5C8A5C), Color(0xFFD98A3D), Color(0xFF3D6FD9), Color(0xFFD93D8A),
];

class RouletteWheel extends StatefulWidget {
  const RouletteWheel({super.key});

  @override
  State<RouletteWheel> createState() => _RouletteWheelState();
}

class _RouletteWheelState extends State<RouletteWheel> with SingleTickerProviderStateMixin {
  final _settings = SettingsService();
  List<RouletteSegment> _segments = [
    RouletteSegment(label: 'Crítico', color: kRoulettePalette[3]),
    RouletteSegment(label: 'Acierto', color: kRoulettePalette[4]),
    RouletteSegment(label: 'Fallo', color: kRoulettePalette[1]),
    RouletteSegment(label: 'Objeto raro', color: kRoulettePalette[2]),
  ];
  late final AnimationController _controller;
  double _finalAngle = 0;
  int? _winnerIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 4));
    _load();
  }

  Future<void> _load() async {
    final s = await _settings.loadSettings();
    final raw = s['roulette'] as List?;
    if (raw != null && raw.isNotEmpty) {
      setState(() => _segments = raw.map((e) => RouletteSegment.fromJson(Map<String, dynamic>.from(e))).toList());
    }
  }

  Future<void> _persist() async {
    final s = await _settings.loadSettings();
    s['roulette'] = _segments.map((e) => e.toJson()).toList();
    await _settings.saveSettings(s);
  }

  void _spin() {
    if (_segments.isEmpty) return;
    final rand = Random();
    final winner = rand.nextInt(_segments.length);
    final sweep = 2 * pi / _segments.length;
    // Ángulo final para que el puntero (arriba) caiga en el centro del segmento ganador.
    final targetAngle = -(winner * sweep) - sweep / 2;
    final fullSpins = 6 * 2 * pi;
    setState(() {
      _winnerIndex = null;
      _finalAngle = fullSpins + targetAngle;
    });
    _controller.forward(from: 0).whenComplete(() {
      setState(() => _winnerIndex = winner);
    });
  }

  Future<void> _editSegments() async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 16, right: 16, top: 16,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: SizedBox(
            height: 480,
            child: Column(
              children: [
                Text('Personalizar ruleta', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemCount: _segments.length,
                    itemBuilder: (ctx, i) {
                      final seg = _segments[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () async {
                                final chosen = await showDialog<Color>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                    title: const Text('Color del segmento'),
                                    content: Wrap(
                                      spacing: 10,
                                      runSpacing: 10,
                                      children: kRoulettePalette
                                          .map((c) => GestureDetector(
                                                onTap: () => Navigator.pop(ctx, c),
                                                child: CircleAvatar(backgroundColor: c, radius: 18),
                                              ))
                                          .toList(),
                                    ),
                                  ),
                                );
                                if (chosen != null) setSheetState(() => seg.color = chosen);
                              },
                              child: CircleAvatar(backgroundColor: seg.color, radius: 16),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                initialValue: seg.label,
                                decoration: const InputDecoration(isDense: true),
                                onChanged: (v) => seg.label = v,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => setSheetState(() => _segments.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () => setSheetState(() => _segments.add(
                        RouletteSegment(label: 'Nuevo', color: kRoulettePalette[_segments.length % kRoulettePalette.length]),
                      )),
                  icon: const Icon(Icons.add),
                  label: const Text('Añadir segmento'),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Guardar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (result == true) {
      // Si el usuario borró/reordenó segmentos, el índice del último ganador
      // puede quedar fuera de rango de la nueva lista y provocar un error al
      // intentar mostrarlo — se limpia por seguridad.
      setState(() => _winnerIndex = null);
      _persist();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Ruleta', style: Theme.of(context).textTheme.titleLarge),
            TextButton.icon(onPressed: _editSegments, icon: const Icon(Icons.palette), label: const Text('Personalizar')),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: 240,
          height: 240,
          child: Stack(
            alignment: Alignment.center,
            children: [
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final curved = Curves.easeOutCubic.transform(_controller.value);
                  final angle = curved * _finalAngle;
                  return Transform.rotate(angle: angle, child: child);
                },
                child: CustomPaint(
                  size: const Size(240, 240),
                  painter: _WheelPainter(_segments),
                ),
              ),
              Positioned(
                top: -6,
                child: Icon(Icons.arrow_drop_down, size: 42, color: Theme.of(context).colorScheme.primary),
              ),
              GestureDetector(
                onTap: _spin,
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: const Icon(Icons.casino, color: Colors.black87),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_winnerIndex != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Resultado: ${_segments[_winnerIndex!].label}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          )
        else
          const Text('Toca el centro de la ruleta para girar'),
      ],
    );
  }
}

class _WheelPainter extends CustomPainter {
  final List<RouletteSegment> segments;
  _WheelPainter(this.segments);

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final sweep = 2 * pi / segments.length;

    for (int i = 0; i < segments.length; i++) {
      final paint = Paint()..color = segments[i].color;
      final start = -pi / 2 + i * sweep;
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius), start, sweep, true, paint);

      final mid = start + sweep / 2;
      final textPainter = TextPainter(
        text: TextSpan(
          text: segments[i].label,
          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: radius * 0.7);
      final textOffset = center + Offset(cos(mid), sin(mid)) * (radius * 0.6) - Offset(textPainter.width / 2, textPainter.height / 2);
      textPainter.paint(canvas, textOffset);
    }

    canvas.drawCircle(center, radius, Paint()
      ..color = Colors.black26
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter oldDelegate) => oldDelegate.segments != segments;
}
